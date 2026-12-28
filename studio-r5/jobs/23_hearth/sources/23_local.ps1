param(
    [ValidateSet('build','check','test','demo','import','audio','scene','contacts','input','sample','city','sound','controls','assets','views','shortfall','pilgrim','guard','panels','simmer','feast','pack','share','resume','west','east','north','south')]
    [string] $Mode = 'test',
    [string] $Godot = '',
    [string] $Python = '',
    [string] $Target = 'res://districts/glass_deep/23_hearth/23_hearth.gd',
    [string] $Label = ''
)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$false
$job=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$oldEnv=@{}
foreach ($key in @('APPDATA','LOCALAPPDATA','TEMP','TMP','USERPROFILE','HOME','PYTHONDONTWRITEBYTECODE','PYTHONUTF8','BLENDER_USER_CONFIG','BLENDER_USER_SCRIPTS')) {
    $oldEnv[$key]=[Environment]::GetEnvironmentVariable($key,'Process')
}
Push-Location -LiteralPath $job
try {
if (Test-Path -LiteralPath 'ready.json') {throw '本目录已封版。请在本组工作目录复跑，不向固定交件写入日志。'}
$parent=Get-Item -LiteralPath $job
while ($parent -and !(Test-Path -LiteralPath (Join-Path $parent.FullName '.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'))) { $parent=$parent.Parent }
if ($parent) {
    $tools=Join-Path $parent.FullName '.tools'
    if (!$Godot) { $Godot=Join-Path $tools 'godot-4.8/Godot_v4.8-stable_win64_console.exe' }
    $bundle=Join-Path $tools 'blender-4.5.16/blender-4.5.16-windows-x64'
    if (!$Python) { $Python=Join-Path $bundle '4.5/python/bin/python.exe' }
}
if (!$Godot) { $Godot='godot' }
if (!$Python) { $Python='python' }
foreach($dir in @('isolation','isolation/app','isolation/tmp','isolation/user','isolation/profile','proof/logs')) {
    if (!(Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
}
# 仅改变本次子进程的环境。用户目录、编辑器参数与临时文件都落在本组。
$env:APPDATA=Join-Path $job 'isolation/app'
$env:LOCALAPPDATA=Join-Path $job 'isolation/user'
$env:TEMP=Join-Path $job 'isolation/tmp'
$env:TMP=$env:TEMP
$env:USERPROFILE=Join-Path $job 'isolation/profile'
$env:HOME=$env:USERPROFILE
$env:PYTHONDONTWRITEBYTECODE='1'
$env:PYTHONUTF8='1'
$env:BLENDER_USER_CONFIG=Join-Path $job 'isolation/user'
$env:BLENDER_USER_SCRIPTS=Join-Path $job 'isolation/profile'
if (!$Label) { $Label='_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff') }
if ($Label -cnotmatch '^[0-9a-zA-Z_-]{1,42}$') { throw '记录名不合法' }
$tag="23_${Mode}${Label}"
$log=Join-Path $job ("proof/logs/$tag.log")
if ($Label -and ((Test-Path -LiteralPath $log) -or (Test-Path -LiteralPath "isolation/$tag.engine.log"))) {throw '已有同名记录，请换一个标签'}
$argList=@('--headless','--path','project','--log-file', (Join-Path $job "isolation/$tag.engine.log"))
$program=$Godot
switch($Mode) {
    'build' { $program=$Python; $argList=@('-I','-B','-X','utf8','sources/art/h23_build.py') }
    'audio' { $program=$Python; $argList=@('-I','-B','-X','utf8','sources/art/h23_sound.py') }
    'import' { $argList+=@('--import') }
    'check' { $argList+=@('--check-only','--script',$Target) }
    'test' { $argList+=@('--script','res://tests/verify.gd') }
    'guard' { $argList+=@('--script','res://tests/23_capture.gd','--','--test-isolation') }
    'shortfall' { $argList+=@('--script','res://tests/verify.gd','--','--h23-block-return') }
    {$_ -in @('simmer','feast','pack','share','resume')} {
        $argList+=@('--script','res://tests/23_restart.gd','--','--test-isolation',"--h23-stage=$Mode","--h23-series=$Label")
    }
    {$_ -in @('west','east','north','south')} {
        $argList+=@('--script','res://tests/23_trails.gd','--','--test-isolation',"--h23-walk=$Mode")
    }
    {$_ -in @('city','controls','sound','assets','views','contacts','pilgrim','panels')} { $argList+=@('--script',"res://tests/23_$Mode.gd",'--','--test-isolation') }
    'sample' { $argList+=@('--script','res://tests/23_sample.gd','--','--test-isolation') }
    'input' { $argList+=@('--script','res://tests/23_input.gd','--','--test-isolation') }
    'demo' { $argList+=@('--quit-after','12','--','--guest','--test-isolation') }
    default { $argList+=@('--script',"res://tests/23_$Mode.gd") }
}
& $program @argList 2>&1 | ForEach-Object { $_.ToString().Replace($job,'<23_hearth>').Replace($env:USERPROFILE,'<本组隔离目录>') } | Tee-Object -FilePath $log
$code=$LASTEXITCODE
if ($code -ne 0) { exit $code }
if ((Test-Path -LiteralPath $log) -and (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR:|^ERROR:|^SHADER ERROR:|Traceback ' -Quiet)) { exit 7 }
exit 0
} finally {
    foreach ($item in $oldEnv.GetEnumerator()) {
        [Environment]::SetEnvironmentVariable($item.Key,$item.Value,'Process')
    }
    Pop-Location
}
