# BizOps Intelligence Platform — Flow Importer
# Run this after Kestra is up at http://localhost:8080
#
# Demo login:
#   URL      : http://localhost:8080
#   username : admin@kestra.io
#   password : KestraDemo123!

$kestraUrl = "http://localhost:8080"
$flowsDir  = Join-Path $PSScriptRoot "flows"
$username  = "admin@kestra.io"
$password  = "KestraDemo123!"

Write-Host ""
Write-Host "  BizOps Intelligence Platform — Importing Flows" -ForegroundColor Cyan
Write-Host "  Target: $kestraUrl" -ForegroundColor DarkGray
Write-Host ""

# Wait for Kestra management health to be ready. The /api/v1/flows endpoint is
# protected by Basic Auth, so use the public management health endpoint here.
Write-Host "  Waiting for Kestra to be ready..." -ForegroundColor Yellow
$attempts = 0
do {
    Start-Sleep -Seconds 3
    $attempts++
    try {
        $health = Invoke-RestMethod -Uri "http://localhost:8081/health" -TimeoutSec 3 -ErrorAction Stop
        break
    } catch {
        Write-Host "  Attempt $attempts — not ready yet..." -ForegroundColor DarkGray
    }
} while ($attempts -lt 20)

if ($attempts -ge 20) {
    Write-Host "  Kestra did not become ready. Check Docker Desktop and run:" -ForegroundColor Red
    Write-Host "  docker compose ps" -ForegroundColor DarkGray
    exit 1
}

Write-Host "  Kestra is ready!" -ForegroundColor Green
Write-Host ""

$authPair = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("$username`:$password"))
$headers = @{ Authorization = "Basic $authPair" }

$flows = Get-ChildItem $flowsDir -Filter "*.yml" | Sort-Object Name
$success = 0
$failed = 0

foreach ($file in $flows) {
    $yaml = Get-Content $file.FullName -Raw
    $idMatch = [regex]::Match($yaml, "(?m)^id:\s*([^\s]+)")
    $nsMatch = [regex]::Match($yaml, "(?m)^namespace:\s*([^\s]+)")

    if (-not $idMatch.Success -or -not $nsMatch.Success) {
        Write-Host "  [FAILED] $($file.Name) — Missing top-level id or namespace" -ForegroundColor Red
        $failed++
        continue
    }

    $id = $idMatch.Groups[1].Value.Trim()
    $ns = $nsMatch.Groups[1].Value.Trim()

    try {
        Invoke-RestMethod `
            -Method Post `
            -Uri "$kestraUrl/api/v1/flows" `
            -Body $yaml `
            -ContentType "application/x-yaml" `
            -Headers $headers `
            -ErrorAction Stop | Out-Null
        Write-Host "  [CREATED] $ns/$id" -ForegroundColor Green
        $success++
    } catch {
        try {
            Invoke-RestMethod `
                -Method Put `
                -Uri "$kestraUrl/api/v1/flows/$ns/$id" `
                -Body $yaml `
                -ContentType "application/x-yaml" `
                -Headers $headers `
                -ErrorAction Stop | Out-Null
            Write-Host "  [UPDATED] $ns/$id" -ForegroundColor Yellow
            $success++
        } catch {
            Write-Host "  [FAILED] $ns/$id — $($_.Exception.Message)" -ForegroundColor Red
            if ($_.ErrorDetails.Message) {
                Write-Host "           $($_.ErrorDetails.Message)" -ForegroundColor DarkRed
            }
            $failed++
        }
    }
}

if ($failed -gt 0) {
    Write-Host ""
    Write-Host "  Import finished with failures: $success imported, $failed failed." -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "  Done! $success flows imported or updated." -ForegroundColor Cyan
Write-Host "  Open Kestra: $kestraUrl" -ForegroundColor Cyan
Write-Host "  Login: $username / $password" -ForegroundColor Cyan
Write-Host ""
