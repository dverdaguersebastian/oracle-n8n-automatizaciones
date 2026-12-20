# Oracle Cloud — Servidor de Automatizaciones Abierto con n8n

Entrega técnica y demostración real de un **servidor de automatizaciones open-source (`n8n` + `PostgreSQL 16` + `Caddy HTTPS`)** preparado para **Oracle Cloud Infrastructure (OCI Always Free)** y reproducible al instante en local con Docker Compose.

- **Repositorio GitHub:** https://github.com/dverdaguersebastian/oracle-n8n-automatizaciones
- **Memoria unificada en PDF:** [ENTREGA-ORACLE-N8N.pdf](ENTREGA-ORACLE-N8N.pdf)

---

## Arquitectura

```text
Internet (Webhooks / Navegador)
        │  HTTPS :443 / HTTP :80 (ACME)
        ▼
[ OCI VCN Security List ]   ← Solo 80/443 (+ SSH 22 restringido)
        │
        ▼
[ Ubuntu iptables persistente ]  ← Desbloquea 80/443 (bloquea 5678 y 5432)
        │
        ▼
[ Caddy 2 Reverse Proxy ]   ← TLS automático Let's Encrypt + cabeceras seguridad
        │  red interna Docker (automation_net)
        ├──► [ n8n ]              (:5678 privado, workflows + webhooks + schedule)
        └──► [ PostgreSQL 16 ]    (:5432 privado, persistencia + healthcheck)
```

---

## 1. Arrancar la demo local

**Opción A — Con Docker Desktop (n8n + PostgreSQL 16):**
```powershell
docker compose -f docker-compose.local.yml up -d
```

**Opción B — Directo con Node.js 24 (sin Docker Desktop, SQLite local):**
```powershell
.\scripts\run-local-n8n.ps1
```

- **Panel visual de n8n:** http://127.0.0.1:5678 (o http://localhost:5678)
- **Probar webhooks en vivo:**
  ```powershell
  .\scripts\test-demo-webhook.ps1
  ```

---

## 2. Desplegar en Oracle Cloud (Ubuntu 24.04 ARM64 Always Free)

```bash
ssh ubuntu@<TU-IP-PUBLICA>
git clone https://github.com/dverdaguersebastian/oracle-n8n-automatizaciones.git
cd oracle-n8n-automatizaciones
chmod +x scripts/setup-oracle-oci.sh
./scripts/setup-oracle-oci.sh
```

> Consulta todos los pasos de creación de la VM, apertura de las 2 capas de firewall y backups en [docs/GUIA-ORACLE-CLOUD-OCI.md](docs/GUIA-ORACLE-CLOUD-OCI.md).

---

## Workflows reales incluidos

1. **[01-megistus-order-automation.json](workflows/01-megistus-order-automation.json):** recibe pedidos por `POST /webhook/megistus-lead`, normaliza el JSON, clasifica automáticamente en **`VIP_B2B`** (`>= 200 €` o `>= 2 ud.`, SLA `2h`) o **`ESTANDAR`** (SLA `24h`) y responde con el ticket enriquecido.
2. **[02-healthcheck-monitor-alert.json](workflows/02-healthcheck-monitor-alert.json):** se ejecuta cada 15 minutos (`Schedule Trigger`) y también bajo demanda vía `GET /webhook/health-check`. Comprueba en directo la tienda en producción **`https://megistus-kappa.vercel.app`**, validando código HTTP `200` y presencia de cabeceras de seguridad (`CSP`, `HSTS`, `X-Frame-Options`).

---

## Documentación e índice de archivos

- [ENTREGA-ORACLE-N8N.pdf](ENTREGA-ORACLE-N8N.pdf) — Memoria ejecutiva con diagrama de arquitectura, guía OCI, captura real y resultados de pruebas.
- [docs/GUIA-ORACLE-CLOUD-OCI.md](docs/GUIA-ORACLE-CLOUD-OCI.md) — Guía completa paso a paso para Oracle Cloud Always Free.
- [docs/ARQUITECTURA-Y-DEMO.md](docs/ARQUITECTURA-Y-DEMO.md) — Detalle de red, workflows y salidas reales verificadas.
- [docker-compose.yml](docker-compose.yml) / [Caddyfile](Caddyfile) / [.env.example](.env.example) — Stack de producción para OCI.
- [docker-compose.local.yml](docker-compose.local.yml) — Stack de laboratorio local.
- [scripts/setup-oracle-oci.sh](scripts/setup-oracle-oci.sh) — Aprovisionamiento automático en Ubuntu OCI.
- [scripts/test-demo-webhook.ps1](scripts/test-demo-webhook.ps1) — Pruebas end-to-end contra webhooks reales.
