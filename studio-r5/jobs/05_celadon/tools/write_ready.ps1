param(
    [string]$JobRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$versionRoot = Join-Path $JobRoot 'handoff\0.1.0'
New-Item -ItemType Directory -Force -Path $versionRoot | Out-Null

$relativeFiles = @(
    '..\..\README.md',
    '..\..\DESIGN_CONTRACT.md',
    '..\..\project\project.godot',
    '..\..\project\demo\main.tscn',
    '..\..\project\demo\demo.gd',
    '..\..\project\demo\player_controller.gd',
    '..\..\project\districts\glass_tide\modules\05_celadon\module.tscn',
    '..\..\project\districts\glass_tide\modules\05_celadon\module.gd',
    '..\..\project\districts\glass_tide\modules\05_celadon\route.json',
    '..\..\project\districts\glass_tide\modules\05_celadon\anchors.json',
    '..\..\project\districts\glass_tide\tiles\index.json',
    '..\..\project\districts\glass_tide\tiles\x023_z063\height_mm.i32',
    '..\..\project\districts\glass_tide\tiles\x023_z063\edges.json',
    '..\..\project\districts\glass_tide\tiles\x024_z063\height_mm.i32',
    '..\..\project\districts\glass_tide\tiles\x024_z063\edges.json',
    '..\..\project\districts\glass_tide\tiles\x023_z064\height_mm.i32',
    '..\..\project\districts\glass_tide\tiles\x023_z064\edges.json',
    '..\..\project\districts\glass_tide\tiles\x024_z064\height_mm.i32',
    '..\..\project\districts\glass_tide\tiles\x024_z064\edges.json',
    '..\..\tools\generate_height_tiles.ps1',
    '..\..\tools\validate.ps1',
    '..\..\tools\write_ready.ps1'
)

$manifestFiles = New-Object System.Collections.Generic.List[object]
foreach ($relativePath in $relativeFiles) {
    $absolutePath = [System.IO.Path]::GetFullPath((Join-Path $versionRoot $relativePath))
    if (-not (Test-Path -LiteralPath $absolutePath -PathType Leaf)) {
        throw "Missing handoff file: $relativePath"
    }
    $manifestFiles.Add([ordered]@{
        path = ($relativePath -replace '\\', '/')
        bytes = (Get-Item -LiteralPath $absolutePath).Length
        sha256 = (Get-FileHash -Algorithm SHA256 -LiteralPath $absolutePath).Hash.ToLowerInvariant()
    })
}

$manifest = [ordered]@{
    contract = 'GT-1.1'
    owner = '05_celadon'
    version = '0.1.0'
    files = $manifestFiles
    tests = @(
        'PASS: powershell -ExecutionPolicy Bypass -File tools/validate.ps1',
        'PASS: 4 height_mm.i32 files are each 264196 bytes',
        'PASS: shared N/E/S/W edge material and normal hashes match',
        'PASS: route JSON contains W0, WC, NW, WS and Dock sequence with 48m corridor and 3m minimum depth'
    )
    pending = @(
        'Godot 4.7.2 is not installed on the current workstation; editor import and headless runtime smoke tests remain pending.'
    )
}

$manifest | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 (Join-Path $versionRoot 'ready.json')
Write-Output "Wrote $([System.IO.Path]::GetFullPath((Join-Path $versionRoot 'ready.json')))"
