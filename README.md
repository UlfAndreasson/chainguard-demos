# Chainguard Demos

A small library of hands-on demos showing where Chainguard images add value — built as
presales/SE artifacts, each self-contained with its own runbook.

| Demo | What it proves | When to run |
|---|---|---|
| [`remediation-gate/`](./remediation-gate/) | Eliminated CVE-remediation toil + a CI policy gate that blocks the standard image and ships the hardened one | **Headline** — workflow & ROI story |
| [`log4shell-rce/`](./log4shell-rce/) | Live RCE on an EOL base → patch kills the RCE → Chainguard base collapses the CVE surface (4 honest variants) | **Icebreaker** (60 s) — "everyone knows this one" |

## How to use this repo

- **Lead with `remediation-gate`.** It sells the recurring value — the patch treadmill that
  disappears, maintenance done for you, and enforcement in the pipeline. Workflow, not fear.
- **Keep `log4shell-rce` as a short icebreaker**, never the main act. It's dramatic, but it's a
  2021 bug everyone has patched, and the honest conclusion is "the patch fixed it, not the image."
- **Discovery first (Great Demo):** find the customer's Critical Business Issue and swap the demo
  image for one they actually run. A targeted illustration beats a generic one every time.

Each demo's folder has a `README.md` (quick start) and a presenter runbook with talk tracks,
objection handling, and fallbacks.

> **Note:** demos are built and statically reviewed but should be run once end-to-end before
> presenting — read off your own live CVE counts rather than any numbers written in the docs.
