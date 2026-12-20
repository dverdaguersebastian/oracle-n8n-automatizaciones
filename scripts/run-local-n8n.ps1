# run-local-n8n.ps1 — Demo local de n8n v2 sobre Node.js >= 24 (sin necesitar Docker Desktop)
$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$dataDir = Join-Path $projectRoot "data\n8n-local"
New-Item -ItemType Directory -Force -Path $dataDir | Out-Null

$env:N8N_USER_FOLDER = $dataDir
$env:N8N_HOST = "127.0.0.1"
$env:N8N_PORT = "5678"
$env:N8N_PROTOCOL = "http"
$env:WEBHOOK_URL = "http://127.0.0.1:5678/"
$env:N8N_SECURE_COOKIE = "false"
$env:GENERIC_TIMEZONE = "Europe/Madrid"
$env:TZ = "Europe/Madrid"
$env:N8N_DIAGNOSTICS_ENABLED = "false"
$env:N8N_PERSONALIZATION_ENABLED = "false"

Write-Host "==> Importando y publicando workflows reales en $dataDir ..." -ForegroundColor Cyan
npx -y n8n import:workflow --input="$projectRoot\workflows\01-megistus-order-automation.json"
npx -y n8n import:workflow --input="$projectRoot\workflows\02-healthcheck-monitor-alert.json"
npx -y n8n publish:workflow --id=megistusOrderAuto01
npx -y n8n publish:workflow --id=megistusHealthMon02

Write-Host "==> Arrancando servidor n8n en http://127.0.0.1:5678 ..." -ForegroundColor Green
npx -y n8n start
