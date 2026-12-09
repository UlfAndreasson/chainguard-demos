# Log4Shell → Chainguard — presenter's runbook

The most effectful way to run this demo. Structure: **impact first, then peel back**
(Great Demo). The climax is a **two-step live rebuild** that keeps the attribution
honest — the library patch kills the exploit, Chainguard collapses the CVE surface.

- **Spoken lines to the panel are in English** (in quotes). Everything else is your cue.
- **Terminal A** = attacker shell catcher. **Terminal B** = everything else.
- Total run time ~10 min. Each act stands alone if you run low on time.

---

## Pre-flight (before the room — do NOT do this live)

```bash
cd ~/chainguard-lab/DEMO/chainguard-log4shell-demo

# Warm everything so nothing pulls/compiles in front of the panel:
docker compose build                       # builds all images incl. marshalsec
docker compose up -d                        # start, confirm healthy, then:
docker compose down
grype login-demo:vulnerable --by-cve >/dev/null   # warms grype's CVE DB

git switch -c demo-run                       # scratch branch so live edits are throwaway
```

- Terminal font **18–20pt**, dark theme. Two terminals side by side, A left, B right.
- Browser tab ready on <http://localhost:8080> (don't show your bookmarks bar).
- Have `vulnerable/Dockerfile` open in your editor, ready to edit.
- Kill Slack/mail notifications.

---

## Act 0 — The claim (30 sec, before you touch a terminal)

Say, with the one table on screen (or just say it):

> "Same Java app, same login form. I'm going to attack it and get a shell on the
> server. Then I'll change nothing in the app — only how it's built — and the same
> attack does nothing, and the known-CVE count drops from about 400 to 8. Let me
> show you live, not on slides."

---

## Act 1 — Own it (2 min)

```bash
# B — start everything (already warm, so this is fast)
docker compose up -d
docker compose ps                 # all Up
```
```bash
# A — open the catcher (blocks, waiting)
docker compose exec attacker nc -lvnp 4444
```
```bash
# B — fire the exploit at the VULNERABLE app (8080)
./scripts/exploit.sh
```

Terminal **A** springs to life with a shell **inside the victim**. Type slowly:

```sh
id
hostname
cat /etc/os-release
exit
```

> "That's remote code execution from a single login field. I'm root on your
> container. No stolen password, no phishing — just a string in a form."

Backup proof if the shell doesn't catch (always works):
```bash
# B
docker compose exec vulnerable-app cat /tmp/pwned
```

---

## Act 2 — Show why (1 min)

```bash
# B — the evidence
grype login-demo:vulnerable --by-cve
```

Point at the screen:

> "About 400 known CVEs. There's the one everyone knows — **CVE-2021-44228,
> Critical, Log4Shell** — in log4j-core 2.14.1. This is what you ship when you
> build on whatever base image was lying around."

(Keep the scan output on screen for the reveal in Act 3.)

---

## Act 3 — The fix, in two HONEST moves (the climax, ~4 min)

This is the part most demos get wrong by changing two things at once and crediting
the wrong one. Do it in two separate edits so each effect is unambiguous.

### Move 1 — patch ONLY the library (keep the old base)

Edit **one line** in `vulnerable/Dockerfile`:

```
-Dlog4j.version=2.14.1   →   -Dlog4j.version=2.17.1
```
(or non-interactively:)
```bash
# B
sed -i.step1 's/-Dlog4j.version=2.14.1/-Dlog4j.version=2.17.1/' vulnerable/Dockerfile
```
Rebuild the **same service**, keep the same base image:
```bash
# B
docker compose build vulnerable-app && docker compose up -d vulnerable-app
```
Same attack, same URL:
```bash
# B
./scripts/exploit.sh
docker compose exec vulnerable-app cat /tmp/pwned   # -> "No such file" (no RCE)
```
Terminal **A**: nothing lands.

> "The exploit is dead. And notice — I have **not** touched the base image. It was
> the **library patch** that killed Log4Shell, nothing else. Be clear about that."

Now scan — the honest gut-punch:
```bash
# B
grype login-demo:vulnerable --by-cve
```
> "The exploit's gone — but look, still **hundreds of CVEs**. The 2018 base image
> is still under there. The attack is fixed; the standing risk isn't."

### Move 2 — now swap the base to Chainguard

Two more edits in `vulnerable/Dockerfile`:
```
FROM openjdk:8u181-jdk-alpine   →   FROM cgr.dev/chainguard/jre:latest
```
and replace the whole `ENTRYPOINT [ ... ]` block with just:
```
CMD ["-Dapp.log4j=2.17.1", "-jar", "/app/app.jar"]
```
(or non-interactively, swap base + drop the trust-flag ENTRYPOINT:)
```bash
# B
sed -i.step2 \
  -e 's#FROM openjdk:8u181-jdk-alpine#FROM cgr.dev/chainguard/jre:latest#' \
  vulnerable/Dockerfile
# then hand-remove the ENTRYPOINT block and add the CMD line above
```
Rebuild the same service:
```bash
# B
docker compose build vulnerable-app && docker compose up -d vulnerable-app
```
Prove the attack still does nothing (note: the CG image has **no shell**, so use
the attacker log, not `cat`/`ls`):
```bash
# B
./scripts/exploit.sh
docker compose logs attacker | tail      # no new LDAP callout (library is patched)
```
The reveal:
```bash
# B
grype login-demo:vulnerable --by-cve
```
> "Same app, same attack, same URL. **~400 CVEs down to about 8, zero critical,
> zero high.** That's what Chainguard does — not a magic Log4Shell fix, the patch
> did that — it removes everything else you were carrying: the EOL OS packages, the
> shell, root. Minimal, nonroot, continuously rebuilt."

---

## Act 4 — The nuance that lands with an SE panel (30 sec)

Use the pre-built variant 3 — don't edit anything:

```bash
# B — Chainguard BASE image, but the OLD vulnerable library still bundled
./scripts/exploit.sh http://localhost:8083
docker compose logs attacker | tail         # the JNDI callout DOES fire
grype login-demo:cgbase-oldlog4j --by-cve    # scanner STILL flags Log4Shell
```

> "If I'd only swapped the base image but kept the vulnerable library, the scanner
> **still** flags Log4Shell and the callout still fires. A hardened base image does
> not fix a vulnerable dependency. That's exactly why Chainguard has **Libraries**
> and dependency policy, not just container images."

(That one line is the difference between "nice demo" and "this person gets our product.")

---

## Act 5 — Teardown & reset

```bash
# B
docker compose down
git checkout vulnerable/Dockerfile        # discard the live edits
# or, if you used a scratch branch:  git switch - && git branch -D demo-run
rm -f vulnerable/Dockerfile.step1 vulnerable/Dockerfile.step2
```

---

## One-screen cheat sheet (if you only get 5 minutes)

```bash
docker compose up -d
docker compose exec attacker nc -lvnp 4444          # Terminal A
./scripts/exploit.sh                                 # B: shell lands in A
grype login-demo:vulnerable --by-cve                 # B: ~400 CVEs, CVE-2021-44228
# live edit: log4j 2.14.1 -> 2.17.1, base -> cgr.dev/chainguard/jre, ENTRYPOINT -> CMD
docker compose build vulnerable-app && docker compose up -d vulnerable-app
./scripts/exploit.sh                                 # B: nothing; A stays silent
grype login-demo:vulnerable --by-cve                 # B: ~8 CVEs, 0 crit/high
docker compose down && git checkout vulnerable/Dockerfile
```

## If it breaks live

- **Shell didn't catch in A** → use `docker compose exec vulnerable-app cat /tmp/pwned`.
- **A build hangs / pull stalls** → you pre-warmed in pre-flight; fall back to the
  pre-built `hardened-app` (8081) and scan `login-demo:hardened` instead of editing.
- **grype slow** → you warmed the DB in pre-flight; if offline, add `--db-auto-update=false`.
- **Lost the plot** → the whole point fits in one sentence: *"Same app, same attack.
  The patch killed the exploit; Chainguard killed the 400 CVEs around it."*
```
