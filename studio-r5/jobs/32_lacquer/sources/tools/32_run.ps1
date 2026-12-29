param(
    [ValidateSet("verify","preview","compile","import","guest","routes","physics","save","diagnose")]
    [string] $Case = "verify",
    [string] $Engine = "",
    [string] $Label = "",
    [string[]] $Extra = @()
)
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$base = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "../..")).Path
Set-Location -LiteralPath $base
if (-not $Engine) {
    $tools = ".tools/godot-4.8/Godot_v4.8-stable_win64_console.exe"
    $candidate = Join-Path $base "../../../../../$tools"
    if (-not (Test-Path -LiteralPath $candidate)) { $candidate = Join-Path $base "../../../../../../../$tools" }
    if (Test-Path -LiteralPath $candidate) { $Engine = (Resolve-Path -LiteralPath $candidate).Path }
    else { $Engine = (Get-Command godot -ErrorAction Stop).Source }
}
if (!$Label) { $Label = $Case }
if ($Label -notmatch '^[a-zA-Z_0-9.-]+$') { throw "记录名应是单一文件名" }
foreach ($dir in @(".work/tmp",".work/editor",".work/local",".work/logs","proof/raw")) {
    [void][IO.Directory]::CreateDirectory((Join-Path $base $dir))
}
$env:TEMP = Join-Path $base ".work/tmp"
$env:TMP = $env:TEMP
$env:APPDATA = Join-Path $base ".work/editor"
$env:LOCALAPPDATA = Join-Path $base ".work/local"
$env:PYTHONDONTWRITEBYTECODE = "1"
$options = @("--headless","--path","project","--log-file",(Join-Path $base ".work/logs/32_$Label.log"),"--audio-driver","Dummy","--max-fps","90")
if ($Case -notin @("import","preview","guest")) { $options += @("--quit-after","480") }
switch ($Case) {
    "import" { $options += "--import" }
    "preview" { $options += @("--quit-after","8","--","--guest","--32-check") }
    "guest" { $options += @("--quit-after","18","--","--guest") }
    "verify" { $options += @("--script","res://tests/verify.gd") }
    "compile" { $options += @("--check-only","--script","res://tests/verify.gd") }
    default { $options += @("--script","res://tests/32_$Case.gd") }
}
if ($Extra.Length -gt 0) {
    if ("--" -notin $options) { $options += "--" }
    $options += $Extra
}
$record = Join-Path $base "proof/raw/32_$Label.txt"
& $Engine @options 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $record
$code = $LASTEXITCODE
if (Select-String -LiteralPath $record -Pattern "SCRIPT ERROR|^ERROR:|ObjectDB instances were leaked" -Quiet) { $code = 1 }
if ($Case -eq "verify" -and -not (Select-String -LiteralPath $record -Pattern "^32_VERIFY_PASS$" -Quiet)) { $code = 1 }
if ($Case -in @("guest","preview") -and -not (Select-String -LiteralPath $record -SimpleMatch "32 入口就绪 · res://demo/32_guest.tscn" -Quiet)) { $code = 1 }
exit $code
