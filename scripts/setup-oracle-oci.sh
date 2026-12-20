#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# setup-oracle-oci.sh — Despliegue idempotente de n8n + Caddy + PostgreSQL 16
# en una VM Ubuntu 24.04 ARM64 (Ampere A1.Flex Always Free) de Oracle Cloud.
#
# Uso:
#   chmod +x scripts/setup-oracle-oci.sh
#   ./scripts/setup-oracle-oci.sh                   # usa sslip.io automático
#   ./scripts/setup-oracle-oci.sh n8n.tudominio.es  # usa dominio propio
# ==============================================================================

CUSTOM_DOMAIN="${1:-}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

echo "==> [1/5] Comprobando Docker y Docker Compose..."
if ! command -v docker >/dev/null 2>&1; then
  sudo apt-get update -y
  sudo apt-get install -y ca-certificates curl gnupg openssl
  sudo install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  sudo chmod a+r /etc/apt/keyrings/docker.gpg
  echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
    $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
    sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
  sudo apt-get update -y
  sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  sudo systemctl enable --now docker
  sudo usermod -aG docker "$USER" || true
fi

echo "==> [2/5] Configurando firewall interno de Ubuntu OCI (solo TCP 80 y 443)..."
# Las imágenes Ubuntu de Oracle Cloud incluyen una regla REJECT en iptables por defecto.
# Abrimos únicamente 80 y 443 (HTTP/HTTPS) para Caddy; 5678 y 5432 quedan aislados.
if ! sudo iptables -C INPUT -p tcp --dport 80 -j ACCEPT 2>/dev/null; then
  sudo iptables -I INPUT 6 -m state --state NEW -p tcp --dport 80 -j ACCEPT
fi
if ! sudo iptables -C INPUT -p tcp --dport 443 -j ACCEPT 2>/dev/null; then
  sudo iptables -I INPUT 6 -m state --state NEW -p tcp --dport 443 -j ACCEPT
fi
if ! sudo iptables -C INPUT -p udp --dport 443 -j ACCEPT 2>/dev/null; then
  sudo iptables -I INPUT 6 -m state --state NEW -p udp --dport 443 -j ACCEPT
fi

if ! command -v netfilter-persistent >/dev/null 2>&1; then
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y iptables-persistent
fi
sudo netfilter-persistent save

echo "==> [3/5] Detectando dominio HTTPS y generando .env seguro..."
cd "$PROJECT_DIR"
if [ ! -f .env ]; then
  if [ -n "$CUSTOM_DOMAIN" ]; then
    N8N_HOST="$CUSTOM_DOMAIN"
  else
    PUBLIC_IP="$(curl -fsSL https://api.ipify.org || curl -fsSL https://ifconfig.me)"
    DASH_IP="${PUBLIC_IP//./-}"
    N8N_HOST="n8n.${DASH_IP}.sslip.io"
  fi

  ENC_KEY="$(openssl rand -hex 32)"
  PG_PASS="$(openssl rand -hex 24)"

  cat > .env <<EOF
N8N_HOST=${N8N_HOST}
N8N_ENCRYPTION_KEY=${ENC_KEY}
GENERIC_TIMEZONE=Europe/Madrid
TZ=Europe/Madrid
POSTGRES_DB=n8n
POSTGRES_USER=n8n
POSTGRES_PASSWORD=${PG_PASS}
EOF
  chmod 600 .env
  echo "    Archivo .env creado con dominio: ${N8N_HOST}"
else
  N8N_HOST="$(grep -E '^N8N_HOST=' .env | cut -d'=' -f2-)"
  echo "    Conservando .env existente (dominio: ${N8N_HOST})"
fi

echo "==> [4/5] Levantando stack PostgreSQL 16 + n8n + Caddy..."
sudo docker compose pull
sudo docker compose up -d

echo "==> [5/5] Verificando estado de los contenedores..."
sudo docker compose ps

cat <<EOF

==============================================================================
Servidor de automatizaciones n8n desplegado en Oracle Cloud.
URL pública HTTPS: https://${N8N_HOST}

Recuerda abrir TCP 80 y TCP 443 en la Security List de tu VCN en Oracle Cloud
(puertos 5678 y 5432 NO deben exponerse al exterior).

Comandos útiles para importar y publicar los workflows de ejemplo:
  sudo docker exec oci-automation-n8n n8n import:workflow --input=/workflows/01-megistus-order-automation.json
  sudo docker exec oci-automation-n8n n8n import:workflow --input=/workflows/02-healthcheck-monitor-alert.json
  sudo docker exec oci-automation-n8n n8n publish:workflow --id=megistusOrderAuto01
  sudo docker exec oci-automation-n8n n8n publish:workflow --id=megistusHealthMon02
  sudo docker compose restart n8n
==============================================================================
EOF
