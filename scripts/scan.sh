#!/usr/bin/env bash
# Scan both images for known CVEs and print a side-by-side summary.
# Uses grype if available, otherwise trivy. Install one of:
#   grype:  brew install grype   (or) curl -sSfL https://raw.githubusercontent.com/anchore/grype/main/install.sh | sh -s -- -b /usr/local/bin
#   trivy:  brew install trivy    (or) https://aquasecurity.github.io/trivy/latest/getting-started/installation/
#
# POSIX-sh friendly (works with `sh ./scripts/scan.sh` on macOS/Linux).
set -u

VULN_IMAGE="login-demo:vulnerable"
HARD_IMAGE="login-demo:hardened"
OUT_DIR="$(cd "$(dirname "$0")/.." && pwd)/scans"
mkdir -p "$OUT_DIR"

if command -v grype >/dev/null 2>&1; then
    SCANNER="grype"
elif command -v trivy >/dev/null 2>&1; then
    SCANNER="trivy"
else
    echo "ERROR: neither grype nor trivy is installed. See header of this script." >&2
    exit 1
fi
echo "[*] Using scanner: ${SCANNER}"
echo

# ---- helpers ---------------------------------------------------------------
# num_before FILE "vulnerability matches"  -> the N in "N vulnerability matches"
num_before() {
    grep -oE "[0-9]+ $2" "$1" 2>/dev/null | head -1 | grep -oE '^[0-9]+'
}
# num_after FILE "CRITICAL"  -> the N in "CRITICAL: N"
num_after() {
    grep -oE "$2:? *[0-9]+" "$1" 2>/dev/null | head -1 | grep -oE '[0-9]+$'
}
zero_if_empty() { [ -n "$1" ] && echo "$1" || echo 0; }

# Globals filled by scan()
TOTAL=0; CRIT=0; HIGH=0

scan() {  # $1 = image, $2 = output prefix
    img="$1"; prefix="$2"
    table="${OUT_DIR}/${prefix}.${SCANNER}.txt"
    meta="${OUT_DIR}/${prefix}.${SCANNER}.meta.txt"
    echo "[*] Scanning ${img} ..."

    if [ "$SCANNER" = "grype" ]; then
        # --by-cve makes real CVE IDs (e.g. CVE-2021-44228) show instead of GHSA aliases.
        grype "${img}" --by-cve -o table >"$table" 2>"$meta"
        grype "${img}" --by-cve -o json  >"${OUT_DIR}/${prefix}.grype.json" 2>/dev/null || true
        cat "$table"
        # grype prints its own tallies to stderr (captured in $meta):
        #   "[408 vulnerability matches]" and "by severity: 20 critical, 83 high, ..."
        combo="${OUT_DIR}/.${prefix}.combo"
        cat "$meta" "$table" >"$combo"
        TOTAL=$(zero_if_empty "$(num_before "$combo" 'vulnerability matches')")
        CRIT=$(zero_if_empty "$(num_before "$combo" 'critical')")
        HIGH=$(zero_if_empty "$(num_before "$combo" 'high')")
        # Fallback if the summary line was absent: count data rows in the table.
        if [ "$TOTAL" = "0" ]; then
            TOTAL=$(zero_if_empty "$(grep -cE 'Critical|High|Medium|Low|Negligible|Unknown' "$table" 2>/dev/null)")
        fi
        rm -f "$combo"
    else
        trivy image --scanners vuln --quiet "${img}" >"$table" 2>"$meta"
        cat "$table"
        # trivy prints: "Total: 408 (UNKNOWN: 0, LOW: 125, MEDIUM: 182, HIGH: 83, CRITICAL: 20)"
        TOTAL=$(zero_if_empty "$(grep -oE 'Total: [0-9]+' "$table" | head -1 | grep -oE '[0-9]+$')")
        CRIT=$(zero_if_empty "$(num_after "$table" 'CRITICAL')")
        HIGH=$(zero_if_empty "$(num_after "$table" 'HIGH')")
    fi
    echo
}

scan "$VULN_IMAGE" "vulnerable"
V_TOTAL=$TOTAL; V_CRIT=$CRIT; V_HIGH=$HIGH

scan "$HARD_IMAGE" "hardened"
H_TOTAL=$TOTAL; H_CRIT=$CRIT; H_HIGH=$HIGH

V_CH=$((V_CRIT + V_HIGH))
H_CH=$((H_CRIT + H_HIGH))

echo   "====================================================================="
echo   "  SUMMARY  (scanner: ${SCANNER})"
echo   "---------------------------------------------------------------------"
printf "  %-24s  %4s total   %3s critical + %-3s high\n" "${VULN_IMAGE}" "$V_TOTAL" "$V_CRIT" "$V_HIGH"
printf "  %-24s  %4s total   %3s critical + %-3s high\n" "${HARD_IMAGE}"  "$H_TOTAL" "$H_CRIT" "$H_HIGH"
echo   "---------------------------------------------------------------------"
printf "  >> Critical + High CVEs:   %s  ->  %s\n" "$V_CH" "$H_CH"
printf "  >> Total known CVEs:       %s  ->  %s\n" "$V_TOTAL" "$H_TOTAL"
echo   "====================================================================="
echo   "  Full reports saved under: ${OUT_DIR}/"
echo   "  (CVE-2021-44228 / Log4Shell appears in the ${VULN_IMAGE} table above.)"
