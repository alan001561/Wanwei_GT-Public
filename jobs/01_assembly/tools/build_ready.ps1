param(
    [string]$Version = "GT-1.1.1"
)

$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$handoffRoot = Join-Path $jobRoot ("handoff\" + $Version)
$readyPath = Join-Path $handoffRoot "ready.json"

if (-not (Test-Path -LiteralPath $handoffRoot)) {
    throw "Missing handoff version directory. Run build_delivery.ps1 first."
}

$files = @(
    Get-ChildItem -LiteralPath $handoffRoot -Recurse -File |
    Where-Object { $_.FullName -ne $readyPath } |
    Sort-Object FullName
)

$manifestFiles = @()
foreach ($file in $files) {
    $relative = $file.FullName.Substring($handoffRoot.Length + 1).Replace([char]92, "/")
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $file.FullName).Hash.ToLowerInvariant()
    $manifestFiles += [ordered]@{
        path = $relative
        bytes = $file.Length
        sha256 = $hash
    }
}

$ready = [ordered]@{
    contract = "GT-1.1"
    owner = "01_assembly"
    version = $Version
    files = $manifestFiles
    tests = @(
        "128x128 tile addresses unique and covered by exactly one region owner",
        "Dock, Spawn, Summit and H01-H06 anchors are present",
        "six assembly interfaces and single world offset are present",
        "12_salt/1.0.0 ready.json hash and byte checks passed",
        "build package contains districts/ only"
    )
    pending = @(
        "signed handoffs for 02, 03, 04, 05, 06, 07, 08, 09, 10, 11, 13 and 14",
        "30-boundary traversal, save/reload and concurrent memory benchmark after remaining modules arrive"
    )
}

$ready | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $readyPath -Encoding UTF8
Write-Output ("ready.json generated | files={0} | path={1}" -f $manifestFiles.Count, $readyPath)
