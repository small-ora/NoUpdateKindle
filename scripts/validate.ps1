param()

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$menuPath = Join-Path $repoRoot "no-ota/menu.json"
$configPath = Join-Path $repoRoot "no-ota/config.xml"
$scriptPath = Join-Path $repoRoot "no-ota/bin/no-ota.sh"

Get-Content -Raw -Encoding utf8 $menuPath | ConvertFrom-Json | Out-Null
[xml](Get-Content -Raw -Encoding utf8 $configPath) | Out-Null

$bash = Get-Command bash -ErrorAction SilentlyContinue
if ($bash) {
    & $bash.Source -n $scriptPath
    if ($LASTEXITCODE -ne 0) {
        throw "Shell syntax check failed for $scriptPath"
    }
    Write-Host "Validated JSON, XML, and shell syntax."
}
else {
    Write-Host "Validated JSON and XML. Skipped shell syntax because bash is unavailable."
}
