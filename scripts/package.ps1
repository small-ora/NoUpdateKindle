param(
    [string]$OutputPath = "dist/no-ota-extension.zip"
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression.FileSystem

$repoRoot = Split-Path -Parent $PSScriptRoot
$extensionDir = Join-Path $repoRoot "no-ota"
$supportDir = Join-Path $repoRoot "support"
$outputFile = Join-Path $repoRoot $OutputPath
$outputDir = Split-Path -Parent $outputFile
$stageDir = Join-Path $outputDir "package-stage"

if (-not (Test-Path $extensionDir)) {
    throw "Missing extension directory: $extensionDir"
}

New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
if (Test-Path $outputFile) {
    Remove-Item -Force $outputFile
}
if (Test-Path $stageDir) {
    Remove-Item -Recurse -Force $stageDir
}

New-Item -ItemType Directory -Force -Path $stageDir | Out-Null
Copy-Item -Recurse -Force $extensionDir -Destination (Join-Path $stageDir "no-ota")
Copy-Item -Recurse -Force $supportDir -Destination (Join-Path $stageDir "support")

[System.IO.Compression.ZipFile]::CreateFromDirectory($stageDir, $outputFile)
Remove-Item -Recurse -Force $stageDir

Write-Host "Created $outputFile"
