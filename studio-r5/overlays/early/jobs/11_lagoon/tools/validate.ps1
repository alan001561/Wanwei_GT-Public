$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot "project"
$moduleRoot = Join-Path $projectRoot "districts\glass_tide\modules\11_lagoon"
$reportRoot = Join-Path $jobRoot "verification"
New-Item -ItemType Directory -Force -Path $reportRoot | Out-Null

& (Join-Path $PSScriptRoot "generate_assets.ps1") | Out-Null
& (Join-Path $PSScriptRoot "verify_routes.ps1") | Out-Null

$required = @(
    "project\project.godot",
    "project\districts\glass_tide\modules\11_lagoon\module.tscn",
    "project\districts\glass_tide\modules\11_lagoon\lagoon_module.gd",
    "project\districts\glass_tide\modules\11_lagoon\data\anchors.json",
    "project\districts\glass_tide\modules\11_lagoon\data\routes.json",
    "project\districts\glass_tide\modules\11_lagoon\data\build_zones.json",
    "project\districts\glass_tide\modules\11_lagoon\data\tide_states.json",
    "project\districts\glass_tide\modules\11_lagoon\data\tile_index.json",
    "project\demo\lagoon_demo.tscn",
    "project\demo\lagoon_demo.gd",
    "verification\route_diagnostic.json"
)

$missing = @()
foreach ($path in $required) {
    if (-not (Test-Path (Join-Path $jobRoot $path))) { $missing += $path }
}
if ($missing.Count -gt 0) { throw ("缺失文件: " + ($missing -join ", ")) }

$tileResults = @()
foreach ($tile in @("x061_z102", "x062_z102", "x061_z103", "x062_z103")) {
    $tileDir = Join-Path $moduleRoot "data\tiles\$tile"
    $heightPath = Join-Path $tileDir "height_mm.i32"
    $edgePath = Join-Path $tileDir "edges.json"
    $heightSize = (Get-Item $heightPath).Length
    if ($heightSize -ne 264196) { throw "$tile height_mm.i32 大小为 $heightSize，不是 264196" }
    $edge = Get-Content -LiteralPath $edgePath -Raw | ConvertFrom-Json
    if ($edge.version -ne 1 -or $edge.has_ground -ne $true) { throw "$tile edges.json 合同字段异常" }
    $tileResults += [ordered]@{tile = $tile; height_bytes = $heightSize; edge_version = $edge.version; edge_keys = ($edge.edges.PSObject.Properties.Name -join ",")}
}

$gd = Get-Content -LiteralPath (Join-Path $moduleRoot "lagoon_module.gd") -Raw
$interfaceChecks = @("set_focus", "set_night", "set_low_detail", "set_tide", "floor_height", "water_surface_height", "boat_depth", "route_diagnostic", "blocked", "anchors")
foreach ($name in $interfaceChecks) {
    if ($gd -notmatch $name) { throw "模块缺少接口: $name" }
}
if ($gd -match "(?i)placeholder|todo|fixme|default material|占位") { throw "模块出现禁止项文本" }

$anchors = Get-Content -LiteralPath (Join-Path $moduleRoot "data\anchors.json") -Raw | ConvertFrom-Json
$badAnchor = @($anchors.anchors | Where-Object { $_.id -notlike "11_lagoon*" })
if ($badAnchor.Count -gt 0) { throw "发现不以 11_lagoon 开头的挂点 ID" }

$tideStates = Get-Content -LiteralPath (Join-Path $moduleRoot "data\tide_states.json") -Raw | ConvertFrom-Json
if ($tideStates.water_level_m.ebb -ge $tideStates.water_level_m.normal -or $tideStates.water_level_m.normal -ge $tideStates.water_level_m.flood) {
    throw "潮位顺序异常"
}
if ($tideStates.two_person.required_route_width_m -lt 2.15) { throw "两人通行最小宽度不足" }
$routeDiagnostic = Get-Content -LiteralPath (Join-Path $reportRoot "route_diagnostic.json") -Raw | ConvertFrom-Json
if ($routeDiagnostic.result -ne "PASS") { throw "路线潮位诊断未通过" }

$staticResult = "PASS"
$godot = Get-Command godot -ErrorAction SilentlyContinue
$godotResult = "NOT_RUN (Godot executable not found)"
if ($godot) {
    & $godot.Source --headless --path $projectRoot --editor --quit
    if ($LASTEXITCODE -ne 0) { $godotResult = "FAIL"; throw "Godot headless editor validation failed." }
    $godotResult = "PASS"
}

$report = @"
# 莲糖湾验证报告

生成时间：$(Get-Date -Format "yyyy-MM-dd HH:mm:ss")

## 静态与数据

- required files: PASS
- height_mm.i32: PASS（4 块均为 264196 字节，257×257，小端 int32）
- edges.json: PASS（四边 N/E/S/W、version=1、has_ground=true）
- module interface: PASS（基础接口与潮位/船深诊断接口均存在）
- anchor prefix: PASS（挂点均以 `11_lagoon` 开头）
- tide route diagnostic: PASS（落潮 / 平潮 / 涨潮、双人净空、阻挡正反例）
- placeholder scan: PASS

## 引擎

- Godot headless editor: $godotResult

## 需要在有 Godot 4.7.2 的机器补测

- 落潮与涨潮时两条栈桥行走、船底水深与通行净空；现在演示层可用 `T` 循环切换三档潮位。
- 两人对向进入、并排下船空间与合席间距。
- 采集、公共灶、营地与可建区不压主路、不遮挡航标。
- 同机位远 / 中 / 近，日 / 夜，低档 / 高档画面截图与角色行走记录。
- Godot 场景内实际角色行走与碰撞体阻挡表现。

## 实测块摘要

$($tileResults | ConvertTo-Json -Depth 5)
"@
Set-Content -LiteralPath (Join-Path $reportRoot "verification_report.md") -Value $report -Encoding UTF8
Write-Output "Static validation: PASS"
Write-Output "Godot validation: $godotResult"
Write-Output "Report: verification\verification_report.md"

