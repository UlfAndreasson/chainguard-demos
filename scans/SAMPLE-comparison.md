# Scan comparison (captured from a real `grype` run)

> Numbers below are from an actual `./scripts/scan.sh` run (grype 0.122.x).
> They drift as the vulnerability DB updates, so run the script live for your
> audience — results will be in the same ballpark.

## `login-demo:vulnerable` — openjdk:8u181-jdk-alpine + Log4j 2.14.1

```
Scanned for vulnerabilities  [408 vulnerability matches]
  by severity: 20 critical, 83 high, 182 medium, 125 low, 0 negligible

NAME         INSTALLED  FIXED IN  TYPE          VULNERABILITY   SEVERITY
log4j-core   2.14.1     2.15.0    java-archive  CVE-2021-44228  Critical   <-- Log4Shell
log4j-core   2.14.1     2.16.0    java-archive  CVE-2021-45046  Critical
log4j-core   2.14.1     2.17.0    java-archive  CVE-2021-45105  High
log4j-core   2.14.1     2.17.1    java-archive  CVE-2021-44832  Medium
freetype     2.9.1-r1             apk           CVE-2020-15999  Critical
sqlite-libs  3.24.0-r0            apk           CVE-2019-8457   Critical
openjdk8     8.181.13-r0          apk           CVE-2019-2698   High
... (65 packages from the years-EOL Alpine 3.8 base add the bulk) ...
```

> Note: by default grype shows the **GHSA alias** for Java archives
> (`GHSA-jfh8-c2jp-5v3q`). `scan.sh` passes **`--by-cve`** so the familiar
> **CVE-2021-44228** appears in plaintext — that's the ID customers recognise.

## `login-demo:hardened` — cgr.dev/chainguard/jre:latest + Log4j 2.17.1

```
Scanned for vulnerabilities  [8 vulnerability matches]
  by severity: 0 critical, 0 high, (a few low/medium in transitive OS libs)
```

Log4j is fully patched and there are **zero critical/high** findings. (The base
image is minimal; any residual low/medium findings are OS-library noise, not an
exploitable path, and Chainguard publishes fixes continuously.)

## The four-variant slide

Variants 1 and 4 below are real captures. Variants 2 and 3 were added later —
**run `./scripts/scan.sh` live to fill in their numbers**; the direction is
marked so you know what to expect.

| # | Image | Base | Log4j | Crit+High | Total | Log4Shell in scan |
|---|-------|------|-------|----------:|------:|-------------------|
| 1 | `login-demo:vulnerable` | `openjdk:8u181` (EOL) | 2.14.1 | **103** | **~408** | **Yes → live RCE** |
| 2 | `login-demo:upstream` | `eclipse-temurin:8-jre` | 2.17.1 | _run live_ (OS only) | _run live_ | No |
| 3 | `login-demo:cgbase-oldlog4j` | `cgr.dev/chainguard/jre` | 2.14.1 | _run live_ (≈ log4j only) | _run live_ | **Yes (lib still vuln)** |
| 4 | `login-demo:hardened` | `cgr.dev/chainguard/jre` | 2.17.1 | **0** | **~8** | No |

Same application code throughout. Read it as a story, not a single before/after:

- **1 → 2** is what removes the Log4Shell **RCE** — a current base + patched
  library, no Chainguard involved yet. Be honest about this.
- **3** shows a hardened **base image** does **not** fix a vulnerable
  **dependency**: the scanner still flags Log4Shell and the JNDI callout still
  fires. This is the bridge to Chainguard Libraries + dependency policy.
- **4** is Chainguard done right: minimal, nonroot, ~0 CVEs **and** patched —
  less remediation and a smaller standing attack surface, not a one-CVE fix.
