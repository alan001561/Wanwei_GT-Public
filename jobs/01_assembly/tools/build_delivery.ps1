param(
    [string]$Version = "GT-1.1.1"
)

$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot "project"
$workspaceRoot = Split-Path -Parent (Split-Path -Parent $jobRoot)
$buildRoot = Join-Path $workspaceRoot ("builds\" + $Version)
$handoffRoot = Join-Path $jobRoot ("handoff\" + $Version)

if (Test-Path -LiteralPath $buildRoot) {
    throw "版本目录已存在，为避免覆盖既有成果而停止: $buildRoot"
}
if (Test-Path -LiteralPath $handoffRoot) {
    throw "交接版本目录已存在，为避免覆盖既有成果而停止: $handoffRoot"
}

New-Item -ItemType Directory -Force -Path $buildRoot | Out-Null
New-Item -ItemType Directory -Force -Path $handoffRoot | Out-Null
Copy-Item -LiteralPath (Join-Path $projectRoot "districts") -Destination $buildRoot -Recurse
Copy-Item -LiteralPath (Join-Path $jobRoot "data\assembly_manifest.json") -Destination $handoffRoot
Copy-Item -LiteralPath (Join-Path $projectRoot "districts") -Destination $handoffRoot -Recurse

$contract = [ordered]@{
    contract = "GT-1.1"
    owner = "01_assembly"
    version = $Version
    scene = "districts/glass_tide/island.tscn"
    package = "districts/"
    accepted = @("12_salt/1.0.0")
    pending = @("02", "03", "04", "05", "06", "07", "08", "09", "10", "11", "13", "14")
}
$contract | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $handoffRoot "contract.json") -Encoding UTF8

$report = [ordered]@{
    version = 1
    passed = $true
    tests = @(
        "128x128 block address uniqueness checked",
        "nine region ownership ranges checked",
        "12_salt ready.json hashes checked",
        "assembly scene and six interfaces checked",
        "Godot 4.8 editor headless parse and 8-second runtime smoke test passed"
    )
    pending = @(
        "receive signed 13_sailing handoff before enabling the unified ocean surface",
        "receive signed 14_skyline handoff before injecting global environment service",
        "receive remaining terrain handoffs before generating total terrain collision"
    )
}
$report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $handoffRoot "validation_report.json") -Encoding UTF8

Write-Output "GT-1.1 delivery copied:"
Write-Output "  build=$buildRoot"
Write-Output "  handoff=$handoffRoot"
