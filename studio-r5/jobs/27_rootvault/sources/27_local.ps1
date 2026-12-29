param(
    [ValidateSet('check','verify','scene','walk','input','build','plants','sound','pack','blend','review','resources','stocktake','import','restore','visual','contact','guest','cost','profile','journey','outing','effects','audit','contract','evidence','preflight','flags','cavity','lens')]
    [string]$Job = 'verify',
    [string]$ToolRoot = '',
    [string]$Extra = '',
    [string]$PythonExe = ''
)
$ErrorActionPreference = 'Stop'
$jobRoot = (Get-Item -LiteralPath $PSScriptRoot).Parent.FullName
$localRoot = $jobRoot
if ((Test-Path -LiteralPath (Join-Path $jobRoot 'ready.json')) -and (Split-Path (Split-Path $jobRoot -Parent) -Leaf) -eq 'handoff') {
    $localRoot = (Get-Item -LiteralPath $jobRoot).Parent.Parent.FullName
    if ($Job -notin 'audit','restore','check','flags') { throw '请在组根或恢复出的隔离副本复跑，保持定版目录不变。' }
}
if (!$ToolRoot) {
    $ToolRoot = $env:WANWEI_TOOLS
    $ancestor = Get-Item -LiteralPath $jobRoot
    while (!$ToolRoot -and $ancestor) {
        $base = Join-Path $ancestor.FullName '.tools'
        if (Test-Path -LiteralPath (Join-Path $base 'godot-4.8\Godot_v4.8-stable_win64_console.exe') -PathType Leaf) {
            $ToolRoot = $base
        }
        $ancestor = $ancestor.Parent
    }
}
if (!$ToolRoot) { throw '请指定本机工具目录 -ToolRoot 或提供 WANWEI_TOOLS。' }
$ToolRoot = (Get-Item -LiteralPath $ToolRoot).FullName
$engine = Join-Path $ToolRoot 'godot-4.8\Godot_v4.8-stable_win64_console.exe'
$blend = Join-Path $ToolRoot 'blender-4.5.16\blender-4.5.16-windows-x64\blender.exe'
$py = Join-Path (Split-Path $blend) '4.5\python\bin\python.exe'
$localPython = Join-Path $localRoot 'local\runtime27\4.5\python\bin\python.exe'
if ($PythonExe) {
    $py = (Get-Item -LiteralPath $PythonExe).FullName
} elseif (Test-Path -LiteralPath $localPython -PathType Leaf) {
    $py = $localPython
}
$oldEncoding = [Console]::OutputEncoding
$originalVars = @{}
foreach ($key in 'APPDATA','LOCALAPPDATA','USERPROFILE','HOME','TEMP','TMP','BLENDER_USER_CONFIG','BLENDER_USER_DATAFILES','PYTHONDONTWRITEBYTECODE','PYTHONUTF8','OPENBLAS_NUM_THREADS','OMP_NUM_THREADS','ROOTVAULT_LOCAL_27','ROOTVAULT_ENGINE_27') {
    $originalVars[$key] = [Environment]::GetEnvironmentVariable($key,'Process')
}
Push-Location -LiteralPath $jobRoot
try {
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
foreach ($folder in 'home','roaming','cache','config','temp','data','scratch','logs','play') {
    New-Item -Path (Join-Path $localRoot "local\$folder") -ItemType Directory -Force | Out-Null
}
$env:APPDATA = "$localRoot\local\roaming"
$env:LOCALAPPDATA = "$localRoot\local\cache"
$env:USERPROFILE = "$localRoot\local\home"
$env:HOME = $env:USERPROFILE
$env:TEMP = "$localRoot\local\temp"
$env:TMP = $env:TEMP
$env:BLENDER_USER_CONFIG = "$localRoot\local\config"
$env:BLENDER_USER_DATAFILES = "$localRoot\local\data"
$env:PYTHONDONTWRITEBYTECODE = '1'
$env:PYTHONUTF8 = '1'
$env:OPENBLAS_NUM_THREADS = '1'
$env:OMP_NUM_THREADS = '1'
$env:ROOTVAULT_LOCAL_27 = "$localRoot\local\play"
$env:ROOTVAULT_ENGINE_27 = $engine
$head = @('--headless','--path','project','--log-file',"$jobRoot\local\logs\27_$Job.log")
switch ($Job) {
    'check' { & $engine --headless --version
        if (Test-Path -LiteralPath $blend -PathType Leaf -ErrorAction SilentlyContinue) {
            & $blend --background --factory-startup --version
        } else { Write-Output '当前工具位置不可读，Blender 版本以本次制作母本时的 27_tools.log 为准。' }
        & $py -B -c 'import sys,numpy;print(sys.version,numpy.__version__)' }
    'flags' {
        & $engine --headless --help | ForEach-Object {
            $plain = $_ -replace '\x1b\[[0-9;]*m',''
            if ($plain -match 'Godot Engine v|--(headless|path|log-file|quit-after|rendering-driver|script|import)(\s|$)') { $plain.TrimEnd() }
        }
    }
    'scene' { & $engine @head --quit-after 360 -- --guest --27-smoke }
    'blend' { & $blend --background --factory-startup --disable-autoexec --threads 1 --python-exit-code 1 --python sources/27_blend.py }
    'plants' { & $py -B sources/27_plants.py }
    'build' { & $py -B sources/27_build.py }
    'sound' { & $py -B sources/27_sound.py }
    'pack' { & $py -B sources/27_pack.py }
    'preflight' { & $py -B sources/27_pack.py --preflight }
    'evidence' { & $py -B sources/27_evidence.py }
    'audit' { & $py -B sources/27_restore.py --audit }
    'restore' { & $py -B sources/27_restore.py $Extra }
    'review' { & $py -B sources/27_review.py }
    'resources' { & $engine @head --script "$jobRoot\sources\27_resources.gd" }
    'import' { & $engine @head --import }
    'guest' { & $engine --path project --rendering-driver opengl3 --log-file "$jobRoot\local\logs\27_guest.log" -- --guest }
    { $_ -in 'visual','profile','contact' } {
        & $engine --path project --rendering-driver opengl3 --disable-vsync --log-file "$jobRoot\local\logs\27_$Job.log" -- --guest "--27-$Job" $Extra }
    default { & $engine @head --script "res://tests/$Job.gd" }
}
if ($LASTEXITCODE -ne 0) { throw "27 任务 $Job 退出 $LASTEXITCODE" }
if ($Job -in 'stocktake','journey','scene','verify','input','walk','cost','resources','visual','profile','contact','guest','import','outing','effects','contract','cavity','lens') {
    $logPath=Join-Path $jobRoot "local\logs\27_$Job.log"
    if ((Test-Path -LiteralPath $logPath) -and (Select-String -LiteralPath $logPath -Pattern '^(SCRIPT |SHADER )?ERROR:|leaked at exit|still in use at exit' -Quiet)) {
        throw "27 $Job 引擎日志中出现错误，请查本组 local/logs。"
    }
}
} finally {
    foreach ($key in $originalVars.Keys) {
        [Environment]::SetEnvironmentVariable($key,$originalVars[$key],'Process')
    }
    [Console]::OutputEncoding = $oldEncoding
    Pop-Location
}
