# DEMO RUNBOOK — Remediation Toil + CI Policy Gate

**Premiss (det här är huvudnumret):** Ta en image kunden *faktiskt kör* → visa CVE-berget →
byt till Chainguard-motsvarigheten (samma app, drop-in) → nära noll → och sätt en **policygate
i pipelinen** som fäller standard-imagen och släpper igenom den härdade.

> **Kärnbudskap:** "Det här är inte ett hack. Det här är ticketen du inte öppnar, releasen du
> inte blockerar, och auditen du klarar — varje vecka, utan att ditt team gör jobbet."

**Varför detta slår Log4Shell-demot:** Log4Shell bevisar bara att jag kan exploitera något jag
själv gjort sårbart (2021, alla har patchat). Det här bevisar det återkommande värdet: borttagen
remedierings-toil, underhåll åt dig, och enforcement i pipen. Workflow, inte skräckteater.

---

## 0. Förberedelser (gör INNAN mötet)

### Verktyg
```bash
# Du har redan:
docker --version
grype  version        # scanner (brew install grype)

# Rekommenderat extra:
brew install syft     # SBOM (Act 4)
# cosign: valfritt, se Act 4 — verifiera flaggorna mot CG-docs först, kör inte blint live
```

### Val av image = DISCOVERY (viktigast)
Byt ut `python:3.12-slim` nedan mot **en image kunden kör** (node, deras app-base, en intern
Dockerfile). Ett riktat demo på deras stack slår alltid ett generiskt. Fråga i discovery:
chasar de FedRAMP? Drunknar de i CVE-tickets? Oroar de sig för AI-genererad kod? Bygg runt det.

### Lab-filer
Skapa mappen och lägg in fyra filer:

```
remediation-gate/
├── app.py
├── requirements.txt
├── Dockerfile.standard
├── Dockerfile.chainguard
└── scripts/ci-gate.sh
```

**app.py** — samma app i båda imagesen (poängen: koden ändras inte)
```python
from flask import Flask
app = Flask(__name__)

@app.route("/")
def home():
    return "Same app. Hardened base. Nothing in the code changed.\n"

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
```

**requirements.txt**
```
flask==3.0.3
```

**Dockerfile.standard** — det kunden kör idag (CVE-berget)
```dockerfile
FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py .
EXPOSE 8080
CMD ["python", "app.py"]
```

**Dockerfile.chainguard** — drop-in, härdad (CG:s dokumenterade venv-pattern)
```dockerfile
FROM cgr.dev/chainguard/python:latest-dev AS build
WORKDIR /app
RUN python -m venv /venv
ENV PATH="/venv/bin:$PATH"
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

FROM cgr.dev/chainguard/python:latest
WORKDIR /app
COPY --from=build /venv /venv
COPY app.py .
ENV PATH="/venv/bin:$PATH"
EXPOSE 8080
ENTRYPOINT ["python", "/app/app.py"]
```

**scripts/ci-gate.sh** — policygaten (fäller på Critical/High)
```bash
#!/usr/bin/env bash
# CI policy gate: block any image with Critical/High CVEs.
set -euo pipefail
IMG="${1:?usage: ci-gate.sh <image>}"
echo "[gate] Scanning ${IMG} against release policy (no Critical/High)..."
grype "${IMG}" --fail-on high -q
echo "[gate] ✅ PASS — ${IMG} meets release policy."
```
```bash
chmod +x scripts/ci-gate.sh
```
> `grype --fail-on high` returnerar exit-kod ≠ 0 om den hittar något ≥ High. `set -e` gör att
> scriptet dör → **röd gate** för standard-imagen, och PASS-raden skrivs bara för CG-imagen.

### Pre-flight (värm allt — inget ska kompilera/dra live)
```bash
cd remediation-gate
docker build -f Dockerfile.standard   -t demo-app:standard   .
docker build -f Dockerfile.chainguard -t demo-app:chainguard .
grype db update
# Varm-scanna en gång så DB + lager cachas:
grype demo-app:standard   > /dev/null
grype demo-app:chainguard > /dev/null
```

---

## DEMONSTRATIONEN (ca 8 min)

Talrepliker **(EN)** säger du till panelen. Cues **(SV)** är för dig.

### Act 0 — Påståendet (30 s) · *impact först, Great Demo*
> **(EN)** "I'm going to take the base image a team like yours runs in production, show you the
> CVE backlog it ships with, swap in the Chainguard equivalent with zero code changes, and then
> put a policy gate in the pipeline that blocks the old one and ships the new one. The point
> isn't a number on a screen — it's work your team stops doing."

*(SV: säg detta innan du rör en terminal.)*

---

### Act 1 — Smärtan: CVE-berget på en riktig image (1,5 min)
```bash
grype demo-app:standard
```
> **(EN)** "This isn't a toy I broke on purpose — it's a current, patched, slim base image.
> Every Critical and High here is a triage ticket: someone investigates it, patches, rebuilds,
> retests. That's the recurring toil."

*(SV: scrolla, peka på Critical/High-antalet. Notera: detta är senaste `python:3.12-slim`, inte
något EOL. Det är själva poängen — toilen finns även på en "bra" image.)*

Valfritt antal rakt upp:
```bash
grype demo-app:standard -o table | grep -ciE 'critical|high'
```

---

### Act 2 — Bytet: samma app, härdad base (1,5 min)
```bash
diff Dockerfile.standard Dockerfile.chainguard   # samma COPY app.py, bara base + build skiljer
grype demo-app:chainguard
```
> **(EN)** "Same application code — I only changed the base image and how it's built. Look at the
> delta. And it still runs:"
```bash
docker run --rm -d -p 8080:8080 demo-app:chainguard
curl -s localhost:8080            # → svarar: drop-in, inget gick sönder
docker stop $(docker ps -q --filter ancestor=demo-app:chainguard)
```
*(SV: "drop-in, bryter inte bygget" tar bort invändning #1: 'funkar det med min app?')*

---

### Act 3 — Gaten: policyn fäller standard, släpper CG (2 min) · **klimax**
```bash
./scripts/ci-gate.sh demo-app:standard   ; echo "exit=$?"    # → röd, exit=1, release BLOCKED
./scripts/ci-gate.sh demo-app:chainguard ; echo "exit=$?"    # → grön, exit=0, release SHIPS
```
> **(EN)** "Same gate, same policy, in the same pipeline. The standard image fails the build —
> that's a blocked release and a ticket. The Chainguard image passes untouched. This is the
> behavior change: your team stops chasing CVEs to get a green build."

*(SV: det här är money-sliden. Exit 1 vs 0 framför panelen. Säg: "i produktion wire:ar vi det
här mot er admission controller — Kyverno/Gatekeeper — eller ert faktiska CI-steg, inte bara
grype.")*

---

### Act 4 — Underhållet + proveniens (1 min) · *det sticky värdet*
> **(EN)** "Two things the gate doesn't show. First: maintenance. A CVE published today is
> already fixed upstream in the Chainguard image — you don't wait on a maintainer and rebuild
> yourself. Second: provenance — every image ships a signed SBOM."
```bash
syft cgr.dev/chainguard/python:latest        # SBOM: exakt vad som finns i imagen
```
Valfritt (avancerat — **verifiera flaggorna mot aktuella CG-docs först, kör inte blint live**):
```bash
# cosign verify cgr.dev/chainguard/python:latest  --certificate-oidc-issuer=... --certificate-identity=...
```
*(SV: minimal attackyta = non-dev-imagen har ingen shell/pkg-manager. Nämn Libraries + policy
(cooldown/malware) + AI-vinkeln: agenter som drar in beroenden → nästa krig, inte förra.)*

---

### Act 5 — ROI-inramningen (30 s)
> **(EN)** "Put real numbers on it: take your Critical+High count per image, times your image
> count, times the hours to triage-patch-rebuild-retest one. That's the toil line item that
> trends toward zero — plus faster MTTR and a cleaner audit."

**Formel att skriva på tavlan (plugga in deras siffror, hitta inte på):**
`(Critical+High per image) × (antal images) × (timmar per CVE-cykel) = återkommande toil`
→ nära noll med CG. *(SV: säg aldrig en specifik timsiffra du inte fått av dem.)*

---

## Invändningshantering

| Invändning | Ditt svar (EN) |
|---|---|
| "0 CVE ≠ säkert, det är bara en scanner" | "Agreed — zero CVE is table stakes. The value isn't the number, it's that your team didn't do the work to reach it, and it stays low without their effort." |
| "Vi har VEX/allowlisting redan" | "That's you managing the noise. Chainguard removes it at the source, so there's less to triage and VEX in the first place." |
| "Funkar det med vår app?" | "You just saw it — same code, it built and ran. Drop-in is the whole design point." |
| "Vad kostar det vs gratis base?" | "Compare it to the FTE-hours of the remediation treadmill you just watched disappear, not to a free pull." |

---

## Om det pajar live (fallbacks)
- **CG-bygget failar** → visa pre-byggda `demo-app:chainguard` (du byggde den i pre-flight) och
  scanna den; hoppa över live-build.
- **`curl` svarar inte** → poängen är scan + gate, inte appen; gå vidare.
- **grype hänger på DB** → du uppdaterade den i pre-flight; kör med `--offline` om nätet strular.
- **Ingen `syft`** → hoppa Act 4:s SBOM-kommando, säg storyn muntligt.

## Reset
```bash
docker image rm demo-app:standard demo-app:chainguard 2>/dev/null || true
docker ps -q | xargs -r docker stop
```

---

## Ärlighet — verifiera INNAN du presenterar
Byggt och granskat statiskt, men **inte kört** (ingen Docker i min miljö). Kör en gång och
bekräfta:
1. Båda imagesen bygger (särskilt CG venv-stage:n och PATH).
2. `demo-app:chainguard` startar och svarar på `curl`.
3. Faktiska CVE-antal (siffrorna varierar med grype-DB-datum — läs av dina egna, citera inte mina).
4. Ev. `cosign verify` — hämta exakt issuer/identity från aktuella Chainguard-docs.

## Great Demo-påminnelse
Discovery **först**. Hitta deras Critical Business Issue och byt ut `python:3.12-slim` mot en
image som gör ont för *dem*. Att du kan kritisera ditt eget Log4Shell-demo och leda med det här
kundcentrerade alternativet är i sig den starkaste SE-signalen du kan ge panelen.
