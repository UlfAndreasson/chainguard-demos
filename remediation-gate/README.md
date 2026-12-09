# Remediation Toil + CI Policy Gate

**What this proves:** the recurring value of Chainguard — not a one-time hack.

Take an image a team actually runs, show the CVE backlog it ships with, swap in the Chainguard
equivalent with **zero code changes**, then put a **policy gate** in the pipeline that blocks the
standard image and ships the hardened one.

> The point isn't a number on a screen — it's the triage ticket you don't open, the release you
> don't block, and the audit you pass, every week, without your team doing the work.

This is the **headline demo**. Log4Shell (`../log4shell-rce/`) is the 60-second icebreaker.

## Files
| File | Purpose |
|---|---|
| `app.py`, `requirements.txt` | Tiny Flask app — identical in both images |
| `Dockerfile.standard` | `python:3.12-slim` — the CVE mountain |
| `Dockerfile.chainguard` | `cgr.dev/chainguard/python` — drop-in, hardened (venv pattern) |
| `scripts/ci-gate.sh` | Policy gate: fails on Critical/High (red for standard, green for CG) |
| `REMEDIATION-GATE-RUNBOOK.md` | Full presenter script — Acts, talk tracks, objection handling |

## Quick start
Run each environment end-to-end, one at a time — the customer's first, then Chainguard.

```bash
cd remediation-gate

# ── Environment A: the customer's today (python:3.12-slim) ──
docker build -f Dockerfile.standard -t demo-app:standard .
grype demo-app:standard                                  # CVE mountain
./scripts/ci-gate.sh demo-app:standard   ; echo "exit=$?"  # BLOCKED (exit 1)

# ── Environment B: Chainguard (cgr.dev/chainguard/python) ──
docker build -f Dockerfile.chainguard -t demo-app:chainguard .
grype demo-app:chainguard                                # near zero
./scripts/ci-gate.sh demo-app:chainguard ; echo "exit=$?"  # SHIPS (exit 0)
```

## Requirements
- Docker
- [grype](https://github.com/anchore/grype) (`brew install grype`)
- Optional: [syft](https://github.com/anchore/syft) for the SBOM beat

## Before you present
Built and statically reviewed, **not run** (no Docker in the build environment). Run it once and
confirm both images build, the Chainguard one starts, and read off your **own** CVE counts — the
numbers shift with the grype DB date. Full checklist in the runbook.

> **Discovery first:** swap `python:3.12-slim` for an image the customer actually runs. A targeted
> demo on their stack beats a generic one every time.
