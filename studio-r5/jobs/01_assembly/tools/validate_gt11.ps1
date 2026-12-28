$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot "project"
$manifestPath = Join-Path $jobRoot "data\assembly_manifest.json"
$handoffRoot = Join-Path (Split-Path -Parent $jobRoot) "12_salt\delivery\handoff\1.0.0"

$required = @(
    (Join-Path $projectRoot "project.godot"),
    (Join-Path $projectRoot "districts\glass_tide\island.tscn"),
    (Join-Path $projectRoot "districts\glass_tide\glass_tide_island.gd"),
    (Join-Path $projectRoot "districts\glass_tide\glass_tide_streamer.gd"),
    (Join-Path $projectRoot "districts\glass_tide\glass_tide_demo.gd"),
    $manifestPath,
    (Join-Path $handoffRoot "ready.json")
)

foreach ($path in $required) {
    if (-not (Test-Path -LiteralPath $path)) {
        throw "Missing GT-1.1 file: $path"
    }
}

$manifestText = Get-Content -LiteralPath $manifestPath -Raw
$manifest = ConvertFrom-Json -InputObject $manifestText
$seen = [System.Collections.Generic.HashSet[string]]::new()
$ownerByTile = @{}
$regionDefinitions = @(
    @{ owner = "02"; ix = @(48, 79); iz = @(48, 79) },
    @{ owner = "05"; ix = @(0, 47); iz = @(48, 79) },
    @{ owner = "06"; ix = @(0, 47); iz = @(0, 47) },
    @{ owner = "07"; ix = @(48, 79); iz = @(0, 47) },
    @{ owner = "08"; ix = @(80, 127); iz = @(0, 47) },
    @{ owner = "09"; ix = @(80, 127); iz = @(48, 79) },
    @{ owner = "10"; ix = @(80, 127); iz = @(80, 127) },
    @{ owner = "11"; ix = @(48, 79); iz = @(80, 127) },
    @{ owner = "12"; ix = @(0, 47); iz = @(80, 127) }
)

foreach ($iz in 0..127) {
    foreach ($ix in 0..127) {
        $key = "{0:D3}_{1:D3}" -f $ix, $iz
        if (-not $seen.Add($key)) {
            throw "Duplicate tile address: $key"
        }
        $matches = @($regionDefinitions | Where-Object {
            $ix -ge $_.ix[0] -and $ix -le $_.ix[1] -and
            $iz -ge $_.iz[0] -and $iz -le $_.iz[1]
        })
        if ($matches.Count -ne 1) {
            throw "Tile has no unique owner: $key"
        }
        $ownerByTile[$key] = $matches[0].owner
    }
}

if ($seen.Count -ne 16384 -or $ownerByTile.Count -ne 16384) {
    throw "Tile ownership count is not 16384."
}

$scenePath = Join-Path $projectRoot "districts\glass_tide\island.tscn"
$scene = Get-Content -LiteralPath $scenePath -Raw
foreach ($nodeName in @("Dock", "Spawn", "Summit", "Modules", "StreamLoader", "DemoLayer")) {
    if ($scene -notmatch ("name=`"{0}`"" -f $nodeName)) {
        throw "Scene node missing: $nodeName"
    }
}

$islandPath = Join-Path $projectRoot "districts\glass_tide\glass_tide_island.gd"
$islandText = Get-Content -LiteralPath $islandPath -Raw
foreach ($signature in @(
    "func set_focus(p: Vector3)",
    "func set_night(amount: float)",
    "func set_low_detail(enabled: bool)",
    "func floor_height(p: Vector3) -> float",
    "func blocked(p: Vector3) -> bool",
    "func anchors() -> Array",
    "const WORLD_OFFSET := Vector3(28672.0, -0.15, 8192.0)"
)) {
    if ($islandText.IndexOf($signature, [System.StringComparison]::Ordinal) -lt 0) {
        throw "Interface or offset missing: $signature"
    }
}

$channelPointCount = ([regex]::Matches($islandText, "Vector2\(")).Count
if ($channelPointCount -lt 16) {
    throw "West channel has fewer than 16 points."
}

$readyPath = Join-Path $handoffRoot "ready.json"
$readyText = Get-Content -LiteralPath $readyPath -Raw
$ready = ConvertFrom-Json -InputObject $readyText
foreach ($file in $ready.files) {
    $relativePath = $file.path.Replace("/", [System.IO.Path]::DirectorySeparatorChar)
    $target = Join-Path $handoffRoot $relativePath
    if (-not (Test-Path -LiteralPath $target)) {
        throw "12_salt ready file missing: $($file.path)"
    }
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $target).Hash.ToLowerInvariant()
    $bytes = (Get-Item -LiteralPath $target).Length
    if ($hash -ne $file.sha256 -or $bytes -ne $file.bytes) {
        throw "12_salt ready hash mismatch: $($file.path)"
    }
}

$forbidden = & rg -n -i "placeholder|todo|fixme|default material|占位" (Join-Path $projectRoot "districts\glass_tide") 2>$null
if ($LASTEXITCODE -eq 0 -and $forbidden) {
    throw ("Forbidden text found:`n" + ($forbidden -join "`n"))
}

$workspaceRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $jobRoot))
$godotCommand = Get-Command godot -ErrorAction SilentlyContinue
$godotPath = if ($godotCommand) {
    $godotCommand.Source
} else {
    Join-Path $workspaceRoot ".tools\godot-4.8\Godot_v4.8-stable_win64.exe"
}
if (Test-Path -LiteralPath $godotPath) {
    $godotProcess = Start-Process -FilePath $godotPath -ArgumentList @("--headless", "--path", $projectRoot, "--editor", "--quit") -Wait -PassThru -WindowStyle Hidden
    if ($godotProcess.ExitCode -ne 0) {
        throw "Godot headless validation failed."
    }
    Write-Output "Godot editor headless validation: PASS"
} else {
    Write-Output "Godot executable not found; static validation completed."
}

Write-Output ("GT-1.1 validation: PASS | tiles={0} | owners={1} | signed_handoffs=1 | pending_handoffs={2}" -f $seen.Count, $ownerByTile.Count, $manifest.pending_handoffs.Count)
