# BizOps Intelligence Platform - Demo Warm-up Runner
# Starts from an already-running Kestra stack, imports flows, and runs the main
# demo executions so the UI has clean history before recording.

$ErrorActionPreference = "Stop"

$kestraUrl = "http://localhost:8080"
$healthUrl = "http://localhost:8081/health"
$username = "admin@kestra.io"
$password = "KestraDemo123!"

$basic = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("${username}:${password}"))
$headers = @{ Authorization = "Basic $basic" }

function Wait-Kestra {
    Write-Host ""
    Write-Host "Waiting for Kestra to be ready..." -ForegroundColor Yellow

    for ($i = 1; $i -le 60; $i++) {
        try {
            Invoke-RestMethod -Uri $healthUrl -TimeoutSec 3 -ErrorAction Stop | Out-Null
            Write-Host "Kestra is ready." -ForegroundColor Green
            return
        } catch {
            Write-Host "  Attempt $i/60..." -ForegroundColor DarkGray
            Start-Sleep -Seconds 3
        }
    }

    throw "Kestra did not become ready at $healthUrl"
}

function Start-KestraFlow {
    param(
        [Parameter(Mandatory = $true)][string]$Namespace,
        [Parameter(Mandatory = $true)][string]$FlowId
    )

    $name = "$Namespace/$FlowId"
    Write-Host ""
    Write-Host "Running $name..." -ForegroundColor Cyan

    $json = & curl.exe -s -X POST -u "${username}:${password}" "$kestraUrl/api/v1/main/executions/$Namespace/$FlowId"
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($json)) {
        throw "Failed to start $name. curl exit code: $LASTEXITCODE"
    }

    $execution = $json | ConvertFrom-Json
    if (-not $execution.id) {
        throw "Kestra did not return an execution id for $name. Response: $json"
    }

    $executionId = $execution.id
    Write-Host "  Execution: $executionId" -ForegroundColor DarkGray

    $terminalStates = @("SUCCESS", "FAILED", "WARNING", "KILLED", "CANCELLED")
    do {
        Start-Sleep -Seconds 3
        $current = Invoke-RestMethod -Uri "$kestraUrl/api/v1/main/executions/$executionId" -Headers $headers -TimeoutSec 10
        $state = $current.state.current
        Write-Host "  State: $state" -ForegroundColor DarkGray
    } while ($terminalStates -notcontains $state)

    if ($state -ne "SUCCESS") {
        throw "$name ended with state $state. Open $kestraUrl/ui/executions/main/$executionId for details."
    }

    Write-Host "  Success: $name" -ForegroundColor Green
    return $executionId
}

Wait-Kestra

Write-Host ""
Write-Host "Importing latest flow YAML..." -ForegroundColor Cyan
& "$PSScriptRoot\import_flows.ps1"

$executions = [ordered]@{}
$executions.health_monitor = Start-KestraFlow -Namespace "bizops.monitoring" -FlowId "health_monitor"
$executions.market_data_ingestion = Start-KestraFlow -Namespace "bizops.ingestion" -FlowId "market_data_ingestion"
$executions.data_analytics = Start-KestraFlow -Namespace "bizops.analytics" -FlowId "data_analytics"
$executions.daily_report = Start-KestraFlow -Namespace "bizops.reporting" -FlowId "daily_report"
$executions.master_orchestrator = Start-KestraFlow -Namespace "bizops" -FlowId "master_orchestrator"

Write-Host ""
Write-Host "Demo warm-up complete." -ForegroundColor Green
Write-Host "Open Kestra: $kestraUrl" -ForegroundColor Cyan
Write-Host "Login: $username / $password" -ForegroundColor Cyan
Write-Host ""
Write-Host "Executions created:" -ForegroundColor Cyan
$executions.GetEnumerator() | ForEach-Object {
    Write-Host "  $($_.Key): $($_.Value)" -ForegroundColor DarkGray
}
Write-Host ""
