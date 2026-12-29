param(
    [ValidateSet('versions','craft','street','valley','entry','blend','masters','audit','survey','light','verify','input','walk','import','guest','capture','package','plan','check','native','default','module','seams','restore','finish','fixtures','detail','budget')]
    [string]$Step='versions',
    [string]$Godot='', [string]$Blender='', [string]$Version='R5.1.0', [string]$Python='',
    [string[]]$Extra=@()
)
$ErrorActionPreference = 'Stop'
$base = Split-Path -Parent $PSScriptRoot
$readOnly = $Step -in @('check','restore','plan')
if ((Test-Path -LiteralPath (Join-Path $base 'ready.json')) -and $Step -notin @('check','restore')) {
    throw '固定版只读。请在本组新的工作副本复跑。'
}
$savedEncoding = [Console]::OutputEncoding
$savedEnv = @{}
foreach ($key in @('PYTHONDONTWRITEBYTECODE','PYTHONUTF8','OPENBLAS_NUM_THREADS','OMP_NUM_THREADS','MKL_NUM_THREADS',
    'APPDATA','LOCALAPPDATA','BLENDER_USER_RESOURCES','TEMP','TMP','XDG_CACHE_HOME','XDG_CONFIG_HOME','XDG_DATA_HOME')) {
    $savedEnv[$key]=[Environment]::GetEnvironmentVariable($key,'Process')
}
Push-Location -LiteralPath $base
try {
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
if (!$Godot) { $Godot = 'Godot_v4.8-stable_win64_console.exe' }
if (!$Blender) { $Blender='blender.exe' }
if (!$readOnly) {
foreach ($folder in @('_local','_local/home','_local/cache','_local/temp','_local/report','proof')) {
    [void][IO.Directory]::CreateDirectory((Join-Path $base $folder))
}
}
$env:PYTHONDONTWRITEBYTECODE='1'
$env:PYTHONUTF8='1'
$env:OPENBLAS_NUM_THREADS='1'
$env:OMP_NUM_THREADS='1'
$env:MKL_NUM_THREADS='1'
$env:APPDATA=Join-Path $base '_local/home'
$env:LOCALAPPDATA=Join-Path $base '_local/cache'
$env:BLENDER_USER_RESOURCES=$env:APPDATA
$env:TEMP=Join-Path $base '_local/temp'
$env:TMP=$env:TEMP
$env:XDG_CACHE_HOME=$env:LOCALAPPDATA
$env:XDG_CONFIG_HOME=$env:APPDATA
$env:XDG_DATA_HOME=$env:APPDATA
function Invoke-KilnPython {
    param([string]$Script,[string[]]$Arguments)
    $py = $Python
    if (!$py) { $py = Join-Path (Split-Path -Parent (Get-Command $Blender).Source) '4.5/python/bin/python.exe' }
    & $py -B -u $Script @Arguments
    if ($LASTEXITCODE -ne 0) { throw "制件失败 $Script ($LASTEXITCODE)" }
}
function Invoke-PorcelainTest {
    param([string]$Name)
    $log = Join-Path $base "_local/report/$Name.log"
    $params=@('--headless','--path','project','--log-file',$log)
    if ($Name -eq 'import') { $params+='--import' }
    elseif ($Name -eq 'light') { $params+=@('--quit-after','8','--','--guest','--dry') }
    elseif ($Name -eq 'module') { $params+=@('--scene','res://districts/glass_deep/45_banquetware/module.tscn','--quit-after','8') }
    elseif ($Name -eq 'fixtures') { $params+=@('--script',(Join-Path $base 'sources/checks/45_open_masters.gd')) }
    elseif ($Name -eq 'default') { $params=@('--headless','--path','project','--script','res://tests/verify.gd') }
    elseif ($Name -in @('verify','input','walk','seams','detail','budget')) { $params+=@('--fixed-fps','60','--disable-render-loop','--script',"res://tests/$Name.gd",'--','--dry') }
    else { $params+=@('--script',"res://tests/$Name.gd",'--','--dry') }
    $lines = @(& $Godot @params @Extra 2>&1 | ForEach-Object { "$_" })
    $exit = $LASTEXITCODE
    $lines | Write-Output
    $console = ($lines -join "`n") + "`n"
    if ($exit -ne 0) { throw "$Name 退出码 $exit" }
    if ($Name -ne 'default' -and !(Test-Path -LiteralPath $log)) { throw "缺少本次输出 $Name" }
    if ($Name -eq 'default' -or (Test-Path -LiteralPath $log)) {
        $raw = if ($Name -eq 'default') { '' } else { [IO.File]::ReadAllText($log) }
        if (($raw + $console) -match '(SCRIPT ERROR|ERROR:|Parse Error|leaked at exit|Leaked instance:)') { throw "检查原始日志 $Name" }
        if ($console.Contains($base) -or $console -match '(?i)[a-z]:[\\/]Users[\\/]') { throw '日志含机器路径，暂留隔离区' }
        if ($Name -in @('default','verify') -and $console -notmatch '45_VERIFY_OK') { throw '没有收到验收结束标记' }
        if ($Name -in @('walk','input','seams','fixtures','detail','budget') -and $console -notmatch "45_$($Name.ToUpperInvariant())_OK") { throw '没有收到分项验收结束标记' }
        if ($Name -eq 'walk') {
            $found = [regex]::Match($console,'(?m)^45_TRACK_FILE \| (test_[0-9]+_[0-9]+/45_steps\.csv)\s*$')
            if (!$found.Success) { throw '没有收到本次隔离轨迹' }
            $trace = Join-Path $base ('project/.45_local/' + $found.Groups[1].Value)
            $dest = Join-Path $base 'proof/45_steps.csv'
            [IO.File]::Copy($trace,$dest,$true)
            if ((Get-FileHash -LiteralPath $trace).Hash -ne (Get-FileHash -LiteralPath $dest).Hash) { throw '轨迹摘要不符' }
        }
        [IO.File]::WriteAllText((Join-Path $base "proof/45_R5_$Name.log"),$console,[Text.UTF8Encoding]::new($false))
    }
}
switch ($Step) {
    'versions' { & $Godot --version; & $Blender -b --factory-startup --disable-autoexec --version }
    'craft' { Invoke-KilnPython 'sources/atelier/45_craft.py' $Extra }
    'street' { Invoke-KilnPython 'sources/atelier/street.py' $Extra }
    'survey' { Invoke-KilnPython 'sources/checks/45_survey.py' $Extra }
    'valley' { Invoke-KilnPython 'sources/atelier/45_valley.py' $Extra }
    'entry' { Invoke-KilnPython 'sources/atelier/45_entry.py' $Extra }
    'masters' { Invoke-KilnPython 'sources/atelier/45_masters.py' $Extra }
    'finish' { Invoke-KilnPython 'sources/atelier/45_finishing.py' $Extra }
    'blend' {
        & $Blender --background --factory-startup --disable-autoexec --threads 1 --python-exit-code 1 --python 'sources/atelier/45_blend.py'
        if ($LASTEXITCODE -ne 0) { throw '母件生成失败' }
    }
    'audit' { Invoke-KilnPython 'sources/checks/45_district_audit.py' $Extra }
    'plan' { Invoke-KilnPython 'sources/checks/45_package.py' @($Version,'--plan') }
    'package' { Invoke-KilnPython 'sources/checks/45_package.py' @($Version) }
    'check' { Invoke-KilnPython 'sources/checks/45_package.py' @($Version,'--check') }
    'restore' { Invoke-KilnPython 'sources/checks/45_package.py' @($Version,'--restore') }
    'guest' { & $Godot --path project --rendering-driver opengl3 -- --guest @Extra }
    'capture' { & $Godot --path project --rendering-driver opengl3 --log-file (Join-Path $base '_local/report/gpu.log') -- --guest --capture @Extra }
    'native' { & $Godot --headless --path project --log-file (Join-Path $base '_local/report/native.log') @Extra }
    default { Invoke-PorcelainTest $Step }
}
} finally {
    foreach ($key in $savedEnv.Keys) {
        [Environment]::SetEnvironmentVariable($key,$savedEnv[$key],'Process')
    }
    [Console]::OutputEncoding=$savedEncoding
    Pop-Location
}
