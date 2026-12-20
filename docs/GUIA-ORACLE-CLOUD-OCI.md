# Guía paso a paso — Despliegue de n8n abierto en Oracle Cloud (OCI Always Free)

Esta guía explica cómo levantar un **servidor real de automatizaciones abierto 24/7 con coste 0 €** en Oracle Cloud Infrastructure (OCI), accesible públicamente por **HTTPS** con **Caddy + Let's Encrypt** y protegido con **dos capas de firewall** y **PostgreSQL 16 aislado**.

---

## 1. Por qué Oracle Cloud Always Free

Oracle Cloud ofrece de forma permanente (*Always Free*, no solo prueba de 30 días) los recursos más generosos para autoalojar un servidor de automatizaciones como **n8n**:

| Proveedor | Nivel gratuito permanente | CPU / RAM | Disco | Coste mensual |
| :--- | :--- | :--- | :--- | :--- |
| **Oracle Cloud (OCI)** | **Ampere A1.Flex Always Free** | Hasta **4 OCPU ARM64 / 24 GB RAM** | Hasta **200 GB** | **0 €** |
| AWS Free Tier | `t2.micro` / `t3.micro` *(12 meses)* | 1–2 vCPU / 1 GB RAM | 30 GB | De pago al año 2 |
| Google Cloud Free | `e2-micro` *(EE. UU.)* | 2 vCPU compartidas / 1 GB RAM | 30 GB | 0 € (muy limitado) |
| Hetzner / VPS típico | No tiene free tier | 2 vCPU / 4 GB RAM | 40 GB | ~4–6 €/mes |

---

## 2. Crear la máquina virtual en Oracle Cloud (Ubuntu 24.04 ARM64)

1. Inicia sesión en https://cloud.oracle.com → **Compute** → **Instances** → **Create instance**.
2. **Name:** `oci-n8n-server`.
3. **Image:** **Canonical Ubuntu 24.04** *(también compatible con Minimal)*.
4. **Shape:** **Ampere** → `VM.Standard.A1.Flex` → asigna **2 OCPUs y 12 GB RAM** (o hasta 4 / 24 GB si hay disponibilidad en tu región).
5. **Networking:** crea o selecciona una VCN con **Public Subnet** y marca **Assign a public IPv4 address**.
6. **Add SSH keys:** genera o sube tu clave pública SSH (`ssh-ed25519`). Descarga la privada y protégela.
7. **Boot volume:** 50–100 GB (dentro del cupo gratuito de 200 GB).
8. Pulsa **Create** y anota la **IP pública IPv4** asignada (ej. `129.151.XX.YY`).

> **Consejo:** si aparece *"Out of capacity"* en Ampere A1, prueba con 1–2 OCPUs en otro *Availability Domain* o usa el script en una región secundaria. También funciona igual en `VM.Standard.E2.1.Micro` (AMD64, 1 GB RAM) para flujos ligeros.

---

## 3. Las **2 capas de firewall** en Oracle Cloud (el error más común)

Para abrir tu servidor de automatizaciones de forma **segura** (exponiendo **solo** HTTP/HTTPS hacia Caddy, nunca `5678` ni `5432` directamente):

### Capa 1 — VCN Security List (panel web de OCI)
1. En la página de tu instancia → pulsa en la **Subnet** → pulsa en **Default Security List**.
2. En **Ingress Rules** → **Add Ingress Rules**:
   - **Regla HTTP (certificado Let's Encrypt):** Source `0.0.0.0/0`, Protocol `TCP`, Destination Port `80`.
   - **Regla HTTPS (acceso seguro + Webhooks):** Source `0.0.0.0/0`, Protocol `TCP`, Destination Port `443`.
   - **Regla HTTP/3 opcional:** Source `0.0.0.0/0`, Protocol `UDP`, Destination Port `443`.
3. **Regla SSH:** restringe el puerto `22` idealmente a tu propia IP (`/32`) en lugar de `0.0.0.0/0`.
4. **NO abras** los puertos `5678` (n8n) ni `5432` (PostgreSQL). Todo el tráfico externo entra únicamente por **Caddy (443)** dentro de la red interna Docker.

### Capa 2 — Firewall interno de Ubuntu OCI (`iptables`)
Las imágenes Ubuntu oficiales de Oracle traen una regla `REJECT` en `iptables` que bloquea los puertos `80` y `443` **aunque los hayas abierto en el panel web de OCI**.

El script [setup-oracle-oci.sh](file:///C:/Users/nyanj/.gemini/antigravity/scratch/oracle-n8n-automatizaciones/scripts/setup-oracle-oci.sh) configura automáticamente esta capa y la guarda de forma persistente:

```bash
sudo iptables -I INPUT 6 -m state --state NEW -p tcp --dport 80 -j ACCEPT
sudo iptables -I INPUT 6 -m state --state NEW -p tcp --dport 443 -j ACCEPT
sudo iptables -I INPUT 6 -m state --state NEW -p udp --dport 443 -j ACCEPT
sudo netfilter-persistent save
```

---

## 4. Despliegue automático con 1 comando

Conéctate por SSH a tu VM de Oracle Cloud:

```bash
ssh ubuntu@<TU-IP-PUBLICA>
git clone https://github.com/dverdaguersebastian/oracle-n8n-automatizaciones.git
cd oracle-n8n-automatizaciones
chmod +x scripts/setup-oracle-oci.sh

# Opción A: HTTPS automático sin comprar dominio (usa sslip.io con tu IP)
./scripts/setup-oracle-oci.sh

# Opción B: Con tu propio dominio apuntando por registro A a la IP pública
./scripts/setup-oracle-oci.sh n8n.tudominio.es
```

El script realiza 5 pasos idempotentes:
1. Instala **Docker Engine** y **Docker Compose plugin**.
2. Abre `TCP 80`, `TCP 443` y `UDP 443` en `iptables` de forma persistente.
3. Detecta la IP pública (si no se pasó dominio propio) y genera `.env` con permisos `600`, `N8N_ENCRYPTION_KEY` (`openssl rand -hex 32`) y `POSTGRES_PASSWORD` (`openssl rand -hex 24`).
4. Arranca **PostgreSQL 16 + n8n + Caddy** con `docker compose up -d`.
5. Muestra tu URL pública **`https://n8n.<TU-IP>.sslip.io`** con certificado TLS válido de Let's Encrypt.

---

## 5. Importar workflows y operar en producción

1. Abre `https://n8n.<TU-IP>.sslip.io` y crea tu cuenta de **Owner** (administrador único).
2. Importa los 2 workflows incluidos:
   ```bash
   sudo docker exec oci-automation-n8n n8n import:workflow --input=/workflows/01-megistus-order-automation.json
   sudo docker exec oci-automation-n8n n8n import:workflow --input=/workflows/02-healthcheck-monitor-alert.json
   ```
3. Actívalos desde la UI (o mediante `n8n publish:workflow --id=<id>`) y prueba tus webhooks públicos con:
   ```powershell
   .\scripts\test-demo-webhook.ps1 -BaseUrl "https://n8n.<TU-IP>.sslip.io"
   ```

### Mantenimiento y copias de seguridad
- **Backup de PostgreSQL:**
  ```bash
  docker exec oci-automation-postgres pg_dump -U n8n n8n > backup-n8n-$(date +%F).sql
  ```
- **Actualización segura de n8n:**
  ```bash
  docker compose pull && docker compose up -d
  ```
- **Protección extra recomendada:** guardar una copia segura de `N8N_ENCRYPTION_KEY` fuera del servidor (sin esa clave no podrás descifrar las credenciales guardadas en la base de datos).
