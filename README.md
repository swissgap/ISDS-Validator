# ISDS Compliance Validator

Automatische Prüfung von ISDS-Konzepten, Schutzbedarfsanalysen und IT-Grundschutz-Dokumenten gegen die Vorgaben der Schweizer Bundesverwaltung (ISG/ISV, P041, P042, Si001, DSG).

---

## Architektur

```
Browser
  └─► Frontend (nginx :8080)
        └─► /api/* Proxy
              └─► Backend (Flask/Gunicorn :5001)
                    └─► Anthropic API (claude-sonnet)
```

**Stack:** Python 3.11 · Flask · Gunicorn · PyMuPDF · python-docx · openpyxl · ReportLab · nginx

---

## Schnellstart (Docker)

```bash
# 1. Repository klonen
git clone https://github.com/ihre-org/isds-compliance-validator.git
cd isds-compliance-validator

# 2. Umgebungsvariablen setzen
cp .env.example .env
# ANTHROPIC_API_KEY in .env eintragen

# 3. Starten
make up

# → http://localhost:8080
```

### Entwicklungsmodus (Hot-Reload)

```bash
make dev
```

---

## Deployment auf OpenShift / RHOS

### Voraussetzungen

- `oc` CLI installiert und eingeloggt
- Namespace `isds-validator` (oder anpassen in `Makefile`)
- Git-Repository erreichbar vom Cluster

### Anpassungen vor dem Deployment

1. **`openshift-deployment.yaml`** — folgende Platzhalter ersetzen:
   - `REPLACE_WITH_YOUR_CLUSTER_DOMAIN` → z.B. `ocp.bund.admin.ch`
   - `https://github.com/ihre-org/...` → Ihr Git-Repository

2. **Externes Registry** (falls kein internes Build):
   - `REGISTRY` in `Makefile` anpassen
   - Image-Tags in `openshift-deployment.yaml` anpassen

### Deployment

```bash
# Login
make oc-login

# Secret setzen (Key wird nicht in YAML gespeichert)
ANTHROPIC_API_KEY=sk-ant-... make oc-secret

# Alles deployen (inkl. Builds)
make oc-deploy

# Status prüfen
make oc-status
```

### Ressourcen-Übersicht (OpenShift)

| Ressource | Beschreibung |
|---|---|
| `Namespace` | `isds-validator` |
| `ServiceAccount` | Minimale Rechte (least privilege) |
| `Secret` | Anthropic API Key (nie in YAML committen) |
| `ConfigMap` | Anwendungsparameter |
| `ImageStream` (2×) | Backend + Frontend Images |
| `BuildConfig` (2×) | Docker-Build aus Git |
| `PVC` | 1 Gi für temporäre Uploads |
| `Deployment` Backend | 2–6 Pods (HPA), `runAsUser: 1000` |
| `Deployment` Frontend | 2 Pods, nginx port 8080 |
| `Service` (2×) | ClusterIP intern |
| `Route` | TLS Edge, HAProxy timeout 300s |
| `HPA` | CPU 60% / Memory 75%, max 6 Pods |
| `NetworkPolicy` | Frontend nur via Router; Backend nur via Frontend |

---

## Unterstützte Dokumente & Prüfregeln

| Standard | Checks | Dokument-Typen |
|---|---|---|
| P041 Schutzbedarfsanalyse | 10 | PDF, XLSX |
| P042 ISDS-Konzept | 14 | PDF, DOCX, XLSX |
| Si001 IT-Grundschutz | 17 | PDF, XLSX |
| DSG Datenschutz | automatisch | alle |

---

## API-Endpunkte

| Methode | Pfad | Beschreibung |
|---|---|---|
| `GET` | `/api/health` | Health-Check |
| `POST` | `/api/compliance/check` | Einzeldokument prüfen |
| `POST` | `/api/compliance/batch` | Mehrere Dokumente (JSON) |
| `POST` | `/api/export/pdf` | PDF-Bericht generieren |
| `POST` | `/api/export/excel` | Excel-Bericht generieren |

---

## Sicherheitshinweise

- Dokumente werden **nur temporär** in `/tmp/compliance_uploads` gespeichert und nach der Analyse sofort gelöscht
- Kein persistentes Logging von Dokumentinhalten
- Alle Container laufen als **non-root** (UID 1000 / 101)
- `NetworkPolicy` beschränkt eingehenden Traffic auf Router → Frontend → Backend
- Der ANTHROPIC_API_KEY wird ausschliesslich als Kubernetes Secret übergeben
