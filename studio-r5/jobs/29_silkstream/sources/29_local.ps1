param(
    [string] $Mode="verify",
    [string] $Target="",
    [string] $Engine="",
    [string] $OutFile=""
)
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$job=(Get-Item -LiteralPath (Join-Path $PSScriptRoot "..")).FullName
$app=Join-Path $job ".local"
foreach ($d in "roaming","cache","temp","bin") {
    New-Item -Path (Join-Path $app $d) -ItemType Directory -Force | Out-Null
}
$env:APPDATA=Join-Path $app "roaming"
$env:LOCALAPPDATA=Join-Path $app "cache"
$env:TEMP=Join-Path $app "temp"
$env:TMP=$env:TEMP
$env:PYTHONNOUSERSITE="1"
$env:PYTHONDONTWRITEBYTECODE="1"
$env:BLENDER_USER_RESOURCES=Join-Path $app "blender"
$exe=Join-Path $app "bin/Godot_v4.8-stable_win64_console.exe"
if ($Engine) {
    $origin=Get-Item -LiteralPath $Engine
    if ($origin.Name -ne "Godot_v4.8-stable_win64_console.exe") { throw "请传入 4.8 官方控制台文件。" }
    foreach ($name in $origin.Name, "Godot_v4.8-stable_win64.exe") {
        $source=Join-Path $origin.Directory.FullName $name
        $dest=Join-Path $app "bin/$name"
        if (!(Test-Path -LiteralPath $dest)) { Copy-Item -LiteralPath $source -Destination $dest }
        if ((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $dest).Hash) { throw "引擎副本不同，请检查本组隔离副本。" }
    }
}
if (!(Test-Path -LiteralPath $exe)) { throw "请用 -Engine 指向本机 Godot 4.8 官方控制台版。" }
New-Item -Path (Join-Path $app "bin/_sc_") -ItemType File -Force | Out-Null
$argv=@("--headless","--path",(Join-Path $job "project"),"--log-file",(Join-Path $app "29_engine.log"))
switch ($Mode) {
    "import" { $argv+="--import" }
    "check"  { $argv+=@("--check-only","--script","res://$Target") }
    "walk"   { $argv+=@("--script","res://tests/29_walk.gd") }
    "verify" { $argv+=@("--script","res://tests/verify.gd") }
    "smoke"  { $argv+=@("--quit-after","120","--fixed-fps","60","--","--guest","--no-write") }
    "script" { $argv+=@("--script","res://tests/$Target.gd") }
    default  { throw "此脚本仅做无窗口验证。" }
}
if ($OutFile) {
    if ($OutFile -notmatch '^[a-zA-Z0-9_-]+\.log$') { throw "记录名只接受本地 .log 文件名" }
    New-Item -ItemType Directory -Path (Join-Path $job "proof") -Force | Out-Null
    & $exe @argv 2>&1 | ForEach-Object { "$_" -replace [regex]::Escape($job),"<本组>" } | Tee-Object -FilePath (Join-Path $job "proof/$OutFile")
} else {
    & $exe @argv
}
if ($LASTEXITCODE -ne 0) { throw "引擎退出码 $LASTEXITCODE" }
