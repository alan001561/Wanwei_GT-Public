param([string]$LogDirectory)

$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$root = Join-Path $jobRoot "project"
if ($LogDirectory) {
    $LogDirectory = (Resolve-Path -LiteralPath $LogDirectory).Path
}
Set-Location $root

$required = @(
    "project.godot",
    "main.tscn",
    "..\DESIGN_PROMPT.md",
    "..\ASSET_LEDGER.md",
    "..\ART_DIRECTION.md",
    "scripts/main.gd",
    "scripts/player.gd",
    "scripts/enemy.gd",
    "scripts/projectile.gd",
    "scripts/pickup.gd",
    "scripts/audio_manager.gd",
    "scripts/backdrop_visual.gd",
    "scripts/extraction_zone.gd",
    "scripts/fx.gd",
    "scripts/hud.gd",
    "tools/smoke_test.gd",
    "tools/input_test.gd",
    "shaders/post_process.gdshader",
    "assets/generated/backdrop.svg",
    "assets/generated/player_drone.svg",
    "assets/generated/sentinel.svg",
    "assets/generated/harvester.svg",
    "assets/generated/core.svg",
    "assets/generated/salvage_relay.png",
    "assets/generated/salvage_relay.glb",
    "assets/external/godot_glow_map.webp",
    "assets/external/godot_forest_loop.ogg"
)

$missing = @()
foreach ($file in $required) {
    if (-not (Test-Path $file)) {
        $missing += $file
    }
}
if ($missing.Count -gt 0) {
    Write-Error ("缺失文件: " + ($missing -join ", "))
}

$placeholderHits = rg -n -i "placeholder|todo|fixme|default material|纯色几何|占位" --glob "!ASSET_LEDGER.md" --glob "!DESIGN_PROMPT.md" --glob "!tools/validate.ps1" --glob "!Wanwei_GT/**" . 2>$null
if ($LASTEXITCODE -gt 1) {
    Write-Error "Source scan failed."
} elseif ($LASTEXITCODE -eq 0 -and $placeholderHits) {
    Write-Error ("发现禁止项文本:`n" + ($placeholderHits -join "`n"))
}

$gdFiles = Get-ChildItem -Recurse -Filter *.gd
foreach ($file in $gdFiles) {
    if ($file.Length -lt 200) {
        Write-Error ("脚本过短，可能是空文件: " + $file.FullName)
    }
}

$svgFiles = Get-ChildItem -Recurse -Filter *.svg
foreach ($file in $svgFiles) {
    $content = Get-Content -Raw $file.FullName
    if ($content -notmatch "<svg") {
        Write-Error ("SVG 结构异常: " + $file.FullName)
    }
}

$godotPath = $null
$repoRoot = $jobRoot
while ($repoRoot) {
    $localGodot = Join-Path $repoRoot ".tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"
    if (Test-Path -LiteralPath $localGodot -PathType Leaf) {
        $godotPath = $localGodot
        break
    }
    $repoRoot = Split-Path -Parent $repoRoot
}
if (-not $godotPath) {
    $godotPath = (Get-Command godot -ErrorAction SilentlyContinue).Source
}

function Invoke-RiftValidation {
    param([string]$TestName, [string[]]$Options, [string]$PassPattern)
    $riftArgs = @("--headless", "--path", $root)
    if ($LogDirectory) {
        $riftArgs += @("--log-file", (Join-Path $LogDirectory "$TestName.log"))
    }
    $result = & $godotPath @riftArgs @Options 2>&1
    $code = $LASTEXITCODE
    $result | Write-Output
    if ($code -ne 0 -or ($result -match "SCRIPT ERROR|ERROR:|WARNING:|Failed loading resource") -or
        ($PassPattern -and -not ($result -match $PassPattern))) {
        Write-Error "Rift $TestName failed or timed out (exit $code)."
    }
}

if ($godotPath) {
    Invoke-RiftValidation "editor" @("--editor", "--quit")
    Invoke-RiftValidation "smoke" @("--fixed-fps", "60", "--quit-after", "5100", "--script", "res://tools/smoke_test.gd") "^RIFT PASS$"
    $inputRun = @("--fixed-fps", "60", "--quit-after", "9000", "--script", "res://tools/input_test.gd")
    Invoke-RiftValidation "input" $inputRun "^RIFT INPUT PASS failures=0$"
    Invoke-RiftValidation "repair" ($inputRun + @("--", "--repair-route")) "^RIFT INPUT PASS failures=0$"
    Write-Output "Godot editor + gameplay + input validation: PASS"
} else {
    Write-Output "Godot executable not found; static validation completed."
}

Write-Output ("Static validation: PASS | scripts={0} svg={1}" -f $gdFiles.Count, $svgFiles.Count)

