$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$versionRoot = Join-Path $jobRoot "handoff\v1"
$moduleRoot = Join-Path $jobRoot "project\districts\glass_tide\modules\11_lagoon"

& (Join-Path $PSScriptRoot "validate.ps1") | Out-Null
if (Test-Path $versionRoot) {
    Get-ChildItem -LiteralPath $versionRoot -Force | Remove-Item -Recurse -Force
} else {
    New-Item -ItemType Directory -Force -Path $versionRoot | Out-Null
}

New-Item -ItemType Directory -Force -Path (Join-Path $versionRoot "module\data") | Out-Null
Copy-Item -LiteralPath (Join-Path $moduleRoot "module.tscn") -Destination (Join-Path $versionRoot "module\module.tscn")
Copy-Item -LiteralPath (Join-Path $moduleRoot "lagoon_module.gd") -Destination (Join-Path $versionRoot "module\lagoon_module.gd")
Copy-Item -LiteralPath (Join-Path $moduleRoot "data\anchors.json") -Destination (Join-Path $versionRoot "module\data\anchors.json")
Copy-Item -LiteralPath (Join-Path $moduleRoot "data\routes.json") -Destination (Join-Path $versionRoot "module\data\routes.json")
Copy-Item -LiteralPath (Join-Path $moduleRoot "data\build_zones.json") -Destination (Join-Path $versionRoot "module\data\build_zones.json")
Copy-Item -LiteralPath (Join-Path $moduleRoot "data\tide_states.json") -Destination (Join-Path $versionRoot "module\data\tide_states.json")
Copy-Item -LiteralPath (Join-Path $moduleRoot "data\tile_index.json") -Destination (Join-Path $versionRoot "module\data\tile_index.json")
Copy-Item -LiteralPath (Join-Path $jobRoot "制作约定.md") -Destination (Join-Path $versionRoot "制作约定.md")
Copy-Item -LiteralPath (Join-Path $jobRoot "README.md") -Destination (Join-Path $versionRoot "README.md")
Copy-Item -LiteralPath (Join-Path $jobRoot "verification\verification_report.md") -Destination (Join-Path $versionRoot "verification_report.md")
Copy-Item -LiteralPath (Join-Path $jobRoot "verification\route_diagnostic.json") -Destination (Join-Path $versionRoot "route_diagnostic.json")

foreach ($tile in @("x061_z102", "x062_z102", "x061_z103", "x062_z103")) {
    $dest = Join-Path $versionRoot "module\data\tiles\$tile"
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    Copy-Item -LiteralPath (Join-Path $moduleRoot "data\tiles\$tile\height_mm.i32") -Destination (Join-Path $dest "height_mm.i32")
    Copy-Item -LiteralPath (Join-Path $moduleRoot "data\tiles\$tile\edges.json") -Destination (Join-Path $dest "edges.json")
}

$fileEntries = @()
Get-ChildItem -LiteralPath $versionRoot -File -Recurse | Where-Object { $_.Name -ne "ready.json" } | Sort-Object FullName | ForEach-Object {
    $relative = $_.FullName.Substring($versionRoot.Length + 1).Replace("\", "/")
    $sha = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    $fileEntries += [ordered]@{path = $relative; bytes = $_.Length; sha256 = $sha}
}

$ready = [ordered]@{
    contract = "GT-1.1"
    owner = "11_lagoon"
    version = "v1"
    files = $fileEntries
    tests = @(
        [ordered]@{name = "static_validation"; command = "powershell -ExecutionPolicy Bypass -File tools/validate.ps1"; result = "PASS"},
        [ordered]@{name = "route_tide_diagnostic"; command = "powershell -ExecutionPolicy Bypass -File tools/verify_routes.ps1"; result = "PASS"},
        [ordered]@{name = "godot_headless_editor"; command = "godot --headless --path project --editor --quit"; result = "NOT_RUN (local Godot missing)"},
        [ordered]@{name = "tide_walk_boat_clearance"; command = "Godot demo manual pass"; result = "PENDING"}
    )
    pending = @(
        "在安装 Godot 4.7.2 的环境完成引擎导入与运行冒烟测试。",
        "补录落潮/涨潮、两人对向、席位间距与船底水深的实测输出。",
        "补录同机位远中近、日夜、低档/高档的场景记录。"
    )
}
$ready | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $versionRoot "ready.json") -Encoding UTF8
Write-Output ("Handoff ready: {0} files" -f $fileEntries.Count)

