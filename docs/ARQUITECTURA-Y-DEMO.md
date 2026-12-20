# Arquitectura técnica y resultados reales de la demo (`n8n v2.50.16`)

## 1. Arquitectura objetivo en Oracle Cloud (OCI)

El objetivo es exponer un servidor de automatizaciones abierto **24/7 en Internet** (para recibir webhooks de tiendas, formularios, bots o IAs) sin abrir innecesariamente la base de datos ni el puerto interno de `n8n`:

- **Capa 1 (VCN Security List en OCI):** permite únicamente `TCP 80` (reto ACME Let's Encrypt), `TCP 443` / `UDP 443` (HTTPS/HTTP3) y `TCP 22` (SSH restringido). Bloquea `5678` y `5432`.
- **Capa 2 (Firewall `iptables` en Ubuntu OCI):** desbloquea de forma persistente (`netfilter-persistent save`) solo `80` y `443`.
- **Reverse Proxy (Caddy 2):** termina TLS 1.3 automático (vía `sslip.io` o dominio propio), comprime con `zstd`/`gzip` y añade cabeceras de seguridad (`HSTS`, `X-Content-Type-Options: nosniff`, `X-Frame-Options: SAMEORIGIN`, `Referrer-Policy`, `-Server`).
- **Red interna Docker (`automation_net`):**
  - `n8n` (`n8nio/n8n:latest`, puerto interno `5678`) ejecuta webhooks, triggers programados y lógica de automatización.
  - `postgres` (`postgres:16-alpine`, puerto interno `5432`) persiste workflows, credenciales cifradas con `N8N_ENCRYPTION_KEY` y ejecuciones.

---

## 2. Workflows reales incluidos

### Workflow 01 — `01-megistus-order-automation.json` (`id: megistusOrderAuto01`)
- **Trigger:** `POST /webhook/megistus-lead`
- **Nodos:** `Webhook` → `Normalizar y clasificar` (`Code`) → `¿Pedido VIP / B2B?` (`IF`: `totalEur >= 200 || quantity >= 2`) → `Preparar alerta VIP` (`SLA 2h`, `#alertas-vip-megistus`) / `Preparar flujo Estándar` (`SLA 24h`, `#pedidos-web-estandar`) → `Responder al Webhook` (`200 OK` JSON).

### Workflow 02 — `02-healthcheck-monitor-alert.json` (`id: megistusHealthMon02`)
- **Triggers:** `Schedule Trigger` (cada 15 min) + `GET /webhook/health-check` (ejecución manual).
- **Nodos:** `Comprobar Megistus en Vercel` (`HTTP Request` a `https://megistus-kappa.vercel.app/`) → `Evaluar estado y cabeceras` (`Code`: comprueba `HTTP 200`, `CSP`, `HSTS` y `X-Frame-Options`) → `Responder informe`.

---

## 3. Ejecución real verificada (`n8n@2.50.16` sobre Node.js `v24.21.0`)

> *Nota de entorno:* en la máquina de desarrollo no estaba activo el demonio de Docker Desktop, por lo que la demo real se ejecutó con `n8n@2.50.16` nativo sobre Node.js 24 con SQLite local (`scripts/run-local-n8n.ps1`), mientras que `docker-compose.yml`, `docker-compose.local.yml`, `Caddyfile` y `scripts/setup-oracle-oci.sh` quedan listos para producción en Oracle Cloud.

### Importación y publicación CLI (`n8n v2`)
```text
Successfully imported 1 workflow. (megistusOrderAuto01)
Successfully imported 1 workflow. (megistusHealthMon02)
Publishing workflow with ID: megistusOrderAuto01 (current version) -> EXIT 0
Publishing workflow with ID: megistusHealthMon02 (current version) -> EXIT 0
Finished building workflow dependency index. Processed 0 draft workflows, 2 published workflows, 0 unpublished workflows.
```

### Salida real de `scripts/test-demo-webhook.ps1`
```text
=== 1. HEALTHCHECK SERVIDOR n8n ===
{"status":"ok"}

=== 2. WORKFLOW 01 — PEDIDO VIP (>= 200 EUR) ===
{
  "status": "processed",
  "workflow": "01-megistus-order-automation",
  "ticketId": "AUTO-2026-269705",
  "tier": "VIP_B2B",
  "sla": "2h",
  "assignedChannel": "#alertas-vip-megistus",
  "nextAction": "Asignar gestor de cuenta, preparar envío prioritario 24h y enviar confirmación personalizada.",
  "order": {
    "customer": "Lucía Navarro",
    "email": "lucia@estudio-ejemplo.es",
    "model": "Megistus Aero-01",
    "sizeEu": 40,
    "quantity": 1,
    "totalEur": 245
  },
  "processedAt": "2026-12-20T12:30:29.878Z"
}

=== 3. WORKFLOW 01 — PEDIDO ESTANDAR (< 200 EUR) ===
{
  "status": "processed",
  "workflow": "01-megistus-order-automation",
  "ticketId": "AUTO-2026-470080",
  "tier": "ESTANDAR",
  "sla": "24h",
  "assignedChannel": "#pedidos-web-estandar",
  "nextAction": "Registrar pedido en almacén Madrid y enviar correo automático de seguimiento.",
  "order": {
    "customer": "Carlos Ruiz",
    "email": "carlos@correo.es",
    "model": "Megistus Apex Knit",
    "sizeEu": 43,
    "quantity": 1,
    "totalEur": 175
  },
  "processedAt": "2026-12-20T12:30:30.061Z"
}

=== 4. WORKFLOW 02 — MONITORIZACION REAL DE MEGISTUS EN VERCEL ===
{
  "target": "https://megistus-kappa.vercel.app/",
  "status": "ONLINE",
  "httpStatus": 200,
  "securityHeaders": {
    "contentSecurityPolicy": true,
    "strictTransportSecurity": true,
    "xFrameOptions": true
  },
  "checkedAt": "2026-12-20T12:30:30.364Z",
  "workflow": "02-healthcheck-monitor-alert"
}
```
