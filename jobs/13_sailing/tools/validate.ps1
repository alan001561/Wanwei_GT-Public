param([string]$Engine = "")
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$required = @(
    "project/project.godot",
    "project/demo/demo.tscn",
    "project/demo/demo.gd",
    "project/demo/boat_controller.gd",
    "project/demo/validation_harness.gd",
    "project/demo/test_sailing.gd",
    "project/demo/test_view.gd",
    "project/districts/glass_tide/modules/13_sailing/module.tscn",
    "project/districts/glass_tide/modules/13_sailing/sailing_module.gd",
    "project/districts/glass_tide/modules/13_sailing/route_data.gd",
    "project/districts/glass_tide/modules/13_sailing/route_manifest.json",
    "project/districts/glass_tide/modules/13_sailing/ocean_surface.gd",
    "project/districts/glass_tide/modules/13_sailing/route_layer.gd",
    "project/districts/glass_tide/modules/13_sailing/loft.gd",
    "project/districts/glass_tide/modules/13_sailing/junk.gd",
    "project/districts/glass_tide/modules/13_sailing/wake.gd",
    "project/districts/glass_tide/modules/13_sailing/shaders/foam.gdshader",
    "project/districts/glass_tide/modules/13_sailing/shaders/ocean_depth.gdshader",
    "README.md"
)

$missing = @($required | Where-Object { -not (Test-Path -LiteralPath $_) })
if($missing.Count -gt 0) {
    throw ("缺失文件: " + ($missing -join ", "))
}

$forbidden = rg -n -i "placeholder|todo|fixme|default material|占位几何|以后再做" `
    --glob "!handoff/**" --glob "!tools/validate.ps1" . 2>$null
if($LASTEXITCODE -eq 0 -and $forbidden) {
    throw ("发现禁止项文本:`n" + ($forbidden -join "`n"))
}

$gdFiles = Get-ChildItem -Path project -Recurse -Filter *.gd
foreach($file in $gdFiles) {
    if($file.Length -lt 200) { throw ("脚本过短: " + $file.FullName) }
}

& (Join-Path $PSScriptRoot "validate_routes.ps1")
Write-Output ("[13_sailing] static package validation: PASS | scripts={0}" -f $gdFiles.Count)

$runtime = "project/districts/glass_tide/modules/13_sailing"
$unexpected = Get-ChildItem -LiteralPath $runtime -File -Recurse |
    Select-String -Pattern 'Input\.|_input\(|res://demo|island_to_world|world_offset|BoxMesh|28672'
if ($unexpected) { throw ($unexpected -join "`n") }
if (!$Engine) {
    $Engine = (Get-Command godot -ErrorAction SilentlyContinue).Source
}
if($Engine) {
    $result = & $Engine --headless --single-threaded-scene --fixed-fps 30 --path (Join-Path $root "project") --script res://demo/test_sailing.gd --quit-after 6 2>&1
    $result
    if($LASTEXITCODE -ne 0 -or $result -match 'ERROR:' -or !($result -match 'checks=\d+ failures=0')) {
        throw "Godot sailing validation failed."
    }
} else {
    Write-Output "[13_sailing] Godot executable not found; engine validation is pending."
}

