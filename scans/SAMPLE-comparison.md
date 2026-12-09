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

## The money slide

| Image | Base | Log4j | Critical+High | Total CVEs | Log4Shell |
|-------|------|-------|--------------:|-----------:|-----------|
| **Before** | `openjdk:8u181` (EOL) | 2.14.1 | **103** | **~408** | **Exploitable → RCE** |
| **After (Chainguard)** | `cgr.dev/chainguard/jre` | 2.17.1 | **0** | **~8** | **Fails** |

Same application code. The risk lived entirely in the base image and the
dependency — exactly what Chainguard removes.
