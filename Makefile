# ─────────────────────────────────────────────────────────────
# ISDS Compliance Validator — Makefile
# Verwendung: make <target>
# ─────────────────────────────────────────────────────────────

.PHONY: help up down dev build push logs clean \
        oc-login oc-deploy oc-build oc-status oc-logs oc-clean oc-port-forward

NAMESPACE    ?= isds-validator
OC_CLUSTER   ?= https://api.your-cluster.example.com:6443
REGISTRY     ?= registry.apps.your-cluster.example.com
IMAGE_BACK   := $(REGISTRY)/$(NAMESPACE)/backend:latest
IMAGE_FRONT  := $(REGISTRY)/$(NAMESPACE)/frontend:latest

# ── Hilfe ──────────────────────────────────────────────────────
help:
	@echo ""
	@echo "  ISDS Compliance Validator — Build & Deploy"
	@echo "  ──────────────────────────────────────────"
	@echo "  Docker (lokal):"
	@echo "    make up           Produktionsumgebung starten"
	@echo "    make dev          Entwicklungsumgebung mit Hot-Reload"
	@echo "    make down         Container stoppen"
	@echo "    make build        Images neu bauen"
	@echo "    make logs         Logs aller Container"
	@echo "    make clean        Container + Volumes löschen"
	@echo ""
	@echo "  OpenShift / RHOS:"
	@echo "    make oc-login     oc login ausführen"
	@echo "    make oc-deploy    Alles deployen (apply)"
	@echo "    make oc-build     Builds triggern"
	@echo "    make oc-status    Status anzeigen"
	@echo "    make oc-logs      Backend-Logs folgen"
	@echo "    make oc-clean     Alle Ressourcen löschen"
	@echo "    make push         Images in Registry pushen (extern)"
	@echo ""

# ── Docker lokal ───────────────────────────────────────────────
up: .env
	docker compose up -d
	@echo "✅  Frontend: http://localhost:$${FRONTEND_PORT:-8080}"
	@echo "✅  Backend:  http://localhost:$${BACKEND_PORT:-5001}/api/health"

dev: .env
	docker compose -f docker-compose.yml -f docker-compose.dev.yml up

down:
	docker compose down

build:
	docker compose build --no-cache

logs:
	docker compose logs -f

clean:
	docker compose down -v --remove-orphans
	docker image rm isds-validator-backend isds-validator-frontend 2>/dev/null || true

.env:
	@echo "⚠️  .env fehlt — erstelle aus .env.example"
	cp .env.example .env
	@echo "👉  Bitte ANTHROPIC_API_KEY in .env setzen, dann erneut ausführen."
	@exit 1

# ── OpenShift / RHOS ───────────────────────────────────────────
oc-login:
	oc login $(OC_CLUSTER)
	oc project $(NAMESPACE) 2>/dev/null || oc new-project $(NAMESPACE)

oc-secret:
	@test -n "$(ANTHROPIC_API_KEY)" || (echo "❌  ANTHROPIC_API_KEY nicht gesetzt"; exit 1)
	oc create secret generic isds-validator-secrets \
	    --from-literal=ANTHROPIC_API_KEY=$(ANTHROPIC_API_KEY) \
	    -n $(NAMESPACE) --dry-run=client -o yaml | oc apply -f -
	@echo "✅  Secret gesetzt"

oc-deploy: oc-secret
	oc apply -f openshift-deployment.yaml
	@echo "✅  Deployment angewendet"
	@echo "🔨  Builds werden gestartet…"
	oc start-build isds-validator-backend-build -n $(NAMESPACE) --follow
	oc start-build isds-validator-frontend-build -n $(NAMESPACE) --follow
	@echo "✅  Fertig — Route:"
	@oc get route isds-validator -n $(NAMESPACE) -o jsonpath='{.spec.host}' 2>/dev/null && echo ""

oc-build:
	oc start-build isds-validator-backend-build  -n $(NAMESPACE) --follow
	oc start-build isds-validator-frontend-build -n $(NAMESPACE) --follow

oc-status:
	@echo "\n── Pods ──"
	oc get pods -n $(NAMESPACE) -o wide
	@echo "\n── Services ──"
	oc get svc -n $(NAMESPACE)
	@echo "\n── Route ──"
	oc get route -n $(NAMESPACE)
	@echo "\n── HPA ──"
	oc get hpa -n $(NAMESPACE)

oc-logs:
	oc logs -f deployment/isds-validator-backend -n $(NAMESPACE)

oc-port-forward:
	@echo "Backend erreichbar unter http://localhost:5001"
	oc port-forward svc/isds-validator-backend 5001:5001 -n $(NAMESPACE)

oc-clean:
	oc delete all -l app.kubernetes.io/name=isds-validator -n $(NAMESPACE)
	oc delete pvc isds-validator-uploads -n $(NAMESPACE) 2>/dev/null || true
	oc delete secret isds-validator-secrets -n $(NAMESPACE) 2>/dev/null || true
	oc delete networkpolicy isds-validator-netpol -n $(NAMESPACE) 2>/dev/null || true
	@echo "✅  Alle Ressourcen gelöscht"

# ── Externes Registry (optional) ───────────────────────────────
push: build
	docker tag compliance-validator-isds-validator-backend $(IMAGE_BACK)
	docker tag compliance-validator-isds-validator-frontend $(IMAGE_FRONT)
	docker push $(IMAGE_BACK)
	docker push $(IMAGE_FRONT)
	@echo "✅  Images gepusht: $(IMAGE_BACK)"
