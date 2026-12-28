$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot "project"
$workspaceRoot = Split-Path (Split-Path (Split-Path $jobRoot -Parent) -Parent) -Parent
$godot = Join-Path $workspaceRoot ".tools\godot-4.8\Godot_v4.8-stable_win64.exe"
if (-not (Test-Path $godot)) {
    $godotCommand = Get-Command godot -ErrorAction SilentlyContinue
    if (-not $godotCommand) {
        throw "未找到 Godot 4 可执行程序。"
    }
    $godot = $godotCommand.Source
}
& $godot --path $projectRoot --editor
