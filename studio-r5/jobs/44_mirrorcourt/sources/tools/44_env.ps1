# 在本组进程内隔离工具数据。可用环境变量 MC44_GODOT、MC44_BLENDER 指定工具的实际位置。
$ErrorActionPreference = 'Stop'
$script:Area44 = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$script:Work44 = $Area44
if ((Split-Path -Leaf (Split-Path -Parent $Area44)) -eq 'handoff') {
    $script:Work44 = [IO.Path]::GetFullPath((Join-Path $Area44 '..\..'))
}
$tools44 = [IO.Path]::GetFullPath((Join-Path $Work44 '..\..\..\..\..\.tools'))
$script:Godot44 = if ($env:MC44_GODOT) { $env:MC44_GODOT } else {Join-Path $tools44 'godot-4.8\Godot_v4.8-stable_win64_console.exe'}
$script:Blender44 = if ($env:MC44_BLENDER) { $env:MC44_BLENDER } else {Join-Path $tools44 'blender-4.5.16\blender-4.5.16-windows-x64\blender.exe'}
$script:Python44 = Join-Path (Split-Path -Parent $Blender44) '4.5\python\bin\python.exe'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$env:PYTHONUTF8 = '1'
$env:PYTHONDONTWRITEBYTECODE = '1'
$env:OMP_NUM_THREADS = '1'
$env:OPENBLAS_NUM_THREADS = '1'
$env:APPDATA = Join-Path $Work44 '_local\profile'
$env:LOCALAPPDATA = Join-Path $Work44 '_local\cache'
$env:USERPROFILE = $env:APPDATA
$env:HOME = $env:USERPROFILE
$env:BLENDER_USER_RESOURCES = Join-Path $Work44 '_local\blender'
$env:TEMP = Join-Path $Work44 '_local\tmp'
$env:TMP = $env:TEMP
$script:Evidence44 = if ($Area44 -eq $Work44) {Join-Path $Work44 'proof'} else {Join-Path $Work44 '_local\复跑'}
foreach ($dir44 in @($env:TEMP,$env:APPDATA,$env:LOCALAPPDATA,$env:BLENDER_USER_RESOURCES,$Evidence44)) {
    [void][IO.Directory]::CreateDirectory($dir44)
}
Set-Location -LiteralPath $Area44
function Invoke-MirrorCourtGodot {
    param([Parameter(Mandatory=$true)][string]$LogName,[string[]]$Options,[switch]$Standard)
    if ($LogName -notmatch '^44_[a-z_0-9\-]+$') { throw '日志名超出本区' }
    $file44 = Join-Path $Evidence44 "$LogName.log"
    if ($Standard) {
        $items44 = & $Godot44 --headless --path project @Options 2>&1
    }else{
        $items44 = & $Godot44 --headless --path project --audio-driver Dummy --max-fps 0 --single-threaded-scene --log-file (Join-Path $Work44 "_local\$LogName.godot.log") @Options 2>&1
    }
    $exit44 = $LASTEXITCODE
    $log44 = (@($items44 | ForEach-Object {([string]$_).Replace($Area44,'<本组>').Replace($Work44,'<工作根>')}) -join "`n")+"`n"
    [IO.File]::WriteAllText($file44,$log44,[Text.UTF8Encoding]::new($false))
    Write-Output $log44.TrimEnd()
    if ($exit44 -ne 0 -or $log44 -match '(?im)^\s*(?:SCRIPT ERROR|SHADER ERROR|ERROR|WARNING|FATAL)\b') {throw "Godot 异常，返回值 $exit44，见 $LogName.log"}
}
