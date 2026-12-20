param(
  [string]$BaseUrl = "http://127.0.0.1:5678"
)

Write-Host "=== 1. HEALTHCHECK SERVIDOR n8n ===" -ForegroundColor Cyan
$health = Invoke-RestMethod -Uri "$BaseUrl/healthz" -Method GET -TimeoutSec 10
$health | ConvertTo-Json -Compress

Write-Host "`n=== 2. WORKFLOW 01 — PEDIDO VIP (>= 200 EUR) ===" -ForegroundColor Cyan
$vipPayload = @{
  customerName = "Lucía Navarro"
  email        = "lucia@estudio-ejemplo.es"
  model        = "Megistus Aero-01"
  sizeEu       = 40
  quantity     = 1
  totalEur     = 245
} | ConvertTo-Json
$vipBytes = [System.Text.Encoding]::UTF8.GetBytes($vipPayload)
$vipResp = Invoke-RestMethod -Uri "$BaseUrl/webhook/megistus-lead" -Method POST -Body $vipBytes -ContentType "application/json; charset=utf-8" -TimeoutSec 15
$vipResp | ConvertTo-Json -Depth 4

Write-Host "`n=== 3. WORKFLOW 01 — PEDIDO ESTANDAR (< 200 EUR) ===" -ForegroundColor Cyan
$stdPayload = @{
  customerName = "Carlos Ruiz"
  email        = "carlos@correo.es"
  model        = "Megistus Apex Knit"
  sizeEu       = 43
  quantity     = 1
  totalEur     = 175
} | ConvertTo-Json
$stdBytes = [System.Text.Encoding]::UTF8.GetBytes($stdPayload)
$stdResp = Invoke-RestMethod -Uri "$BaseUrl/webhook/megistus-lead" -Method POST -Body $stdBytes -ContentType "application/json; charset=utf-8" -TimeoutSec 15
$stdResp | ConvertTo-Json -Depth 4

Write-Host "`n=== 4. WORKFLOW 02 — MONITORIZACION REAL DE MEGISTUS EN VERCEL ===" -ForegroundColor Cyan
$monResp = Invoke-RestMethod -Uri "$BaseUrl/webhook/health-check" -Method GET -TimeoutSec 20
$monResp | ConvertTo-Json -Depth 4
