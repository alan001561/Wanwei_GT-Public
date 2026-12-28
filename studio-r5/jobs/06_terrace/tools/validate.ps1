param([string]$Godot = $env:GODOT_BIN)
$ErrorActionPreference = 'Stop'
$job = Split-Path -Parent $PSScriptRoot
$project = Join-Path $job 'project'
if (-not $Godot) {
    $exe = Get-Command godot -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($exe) { $Godot = $exe.Source }
}
if (-not $Godot) {
    $shared = Join-Path $job '../../../../.tools'
    $Godot = Get-ChildItem -LiteralPath $shared -Recurse -File -Filter 'Godot*_console.exe' -ErrorAction SilentlyContinue |
        Sort-Object Name | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $Godot) { throw 'Godot unavailable. Use -Godot <executable>.' }
$result = & $Godot --headless --disable-crash-handler --path $project --script res://scripts/check_terrace.gd --quit-after 30 2>&1
$code = $LASTEXITCODE
$result | ForEach-Object { Write-Output "$_" }
if ($code -ne 0 -or $result -match 'SCRIPT ERROR|ERROR:|FAILED' -or -not ($result -match '06_terrace CHECKS PASSED')) {
    throw "06_terrace checks failed (exit $code)"
}
