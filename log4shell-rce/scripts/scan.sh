#!/usr/bin/env bash
# Scan every built demo image for known CVEs and print a side-by-side summary.
# Uses grype if available, otherwise trivy. Install one of:
#   grype:  brew install grype   (or) curl -sSfL https://raw.githubusercontent.com/anchore/grype/main/install.sh | sh -s -- -b /usr/local/bin
#   trivy:  brew install trivy    (or) https://aquasecurity.github.io/trivy/latest/getting-started/installation/
#
# Variants (same app source; only base image + Log4j version differ):
#   login-demo:vulnerable        legacy base (openjdk:8u181)  + Log4j 2.14.1
#   login-demo:upstream          current temurin:8-jre        + Log4j 2.17.1
#   login-demo:cgbase-oldlog4j   Chainguard JRE               + Log4j 2.14.1
#   login-demo:hardened          Chainguard JRE               + Log4j 2.17.1
#
# Images that are not built yet are skipped with a note, so this still works if
# you only started a subset (e.g. just vulnerable-app + hardened-app).
set -u

# image | short label (order = presentation order)
VARIANTS="
login-demo:vulnerable|1 legacy base + old log4j
login-demo:upstream|2 upstream base + patched log4j
login-demo:cgbase-oldlog4j|3 CG base + old log4j
login-demo:hardened|4 CG full (base + patched log4j)
"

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

image_exists() { docker image inspect "$1" >/dev/null 2>&1; }

# ---- helpers ---------------------------------------------------------------
# num_before FILE "pattern"  -> the N in "N pattern"
num_before() {
    grep -oiE "[0-9]+ $2" "$1" 2>/dev/null | head -1 | grep -oE '^[0-9]+'
}
# num_after FILE "CRITICAL"  -> the N in "CRITICAL: N"
num_after() {
    grep -oiE "$2:? *[0-9]+" "$1" 2>/dev/null | head -1 | grep -oE '[0-9]+$'
}
zero_if_empty() { [ -n "$1" ] && echo "$1" || echo 0; }

# Globals filled by scan()
TOTAL=0; CRIT=0; HIGH=0; LOG4SHELL="no"

scan() {  # $1 = image, $2 = output prefix
    img="$1"; prefix="$2"
    table="${OUT_DIR}/${prefix}.${SCANNER}.txt"
    meta="${OUT_DIR}/${prefix}.${SCANNER}.meta.txt"
    TOTAL=0; CRIT=0; HIGH=0; LOG4SHELL="no"
    echo "[*] Scanning ${img} ..."

    if [ "$SCANNER" = "grype" ]; then
        # --by-cve makes real CVE IDs (e.g. CVE-2021-44228) show instead of GHSA aliases.
        grype "${img}" --by-cve -o table >"$table" 2>"$meta"
        grype "${img}" --by-cve -o json  >"${OUT_DIR}/${prefix}.grype.json" 2>/dev/null || true
        cat "$table"
        combo="${OUT_DIR}/.${prefix}.combo"
        cat "$meta" "$table" >"$combo"
        TOTAL=$(zero_if_empty "$(num_before "$combo" 'vulnerability matches')")
        CRIT=$(zero_if_empty "$(num_before "$combo" 'critical')")
        HIGH=$(zero_if_empty "$(num_before "$combo" 'high')")
        if [ "$TOTAL" = "0" ]; then
            TOTAL=$(zero_if_empty "$(grep -cE 'Critical|High|Medium|Low|Negligible|Unknown' "$table" 2>/dev/null)")
        fi
        rm -f "$combo"
    else
        trivy image --scanners vuln --quiet "${img}" >"$table" 2>"$meta"
        cat "$table"
        TOTAL=$(zero_if_empty "$(grep -oE 'Total: [0-9]+' "$table" | head -1 | grep -oE '[0-9]+$')")
        CRIT=$(zero_if_empty "$(num_after "$table" 'CRITICAL')")
        HIGH=$(zero_if_empty "$(num_after "$table" 'HIGH')")
    fi
    # Does Log4Shell itself still show up for this image?
    if grep -q 'CVE-2021-44228' "$table" 2>/dev/null; then LOG4SHELL="YES"; fi
    echo
}

# ---- run over every built variant -----------------------------------------
rm -f "${OUT_DIR}/.summary"
printf '%s\n' "$VARIANTS" | while IFS='|' read -r img label; do
    [ -z "$img" ] && continue
    prefix="$(printf '%s' "$img" | sed 's#[:/]#_#g')"
    if ! image_exists "$img"; then
        printf '  %-28s  (not built - skipped)\n' "$img" >>"${OUT_DIR}/.summary"
        echo "[!] ${img} not built - skipped. Build it with: docker compose up -d --build"
        echo
        continue
    fi
    scan "$img" "$prefix"
    ch=$((CRIT + HIGH))
    printf '  %-26s %-34s %5s total  %3s crit+high  Log4Shell:%s\n' \
        "$img" "$label" "$TOTAL" "$ch" "$LOG4SHELL" >>"${OUT_DIR}/.summary"
done

echo   "====================================================================="
echo   "  SUMMARY  (scanner: ${SCANNER})"
echo   "---------------------------------------------------------------------"
[ -f "${OUT_DIR}/.summary" ] && cat "${OUT_DIR}/.summary"
rm -f "${OUT_DIR}/.summary"
echo   "====================================================================="
echo   "  Full reports saved under: ${OUT_DIR}/"
echo   "  Read the 'Log4Shell:' column together with the base image:"
echo   "   - variant 3 (CG base + old log4j) should STILL show Log4Shell:"
echo   "     a hardened base image does not fix a vulnerable dependency."
echo   "   - variants 2 and 4 (patched log4j) should NOT show it at all."
