param(
    [ValidateSet('version','craft','verify','walk','demo','audit','audio','import','gpu','capture','controls','journey')]
    [string]$Task = 'verify',
    [string]$Godot = '',
    [string]$Blender = '',
    [switch]$Scheduled
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if (-not (Test-Path -LiteralPath (Join-Path $root 'project/project.godot'))) { throw '本组工程缺失' }
if ($Task -in @('import','gpu','capture') -and -not $Scheduled) { throw '该项留给主控错峰，显式传入 -Scheduled。' }
function Find-BellarchTool([string]$Supplied,[string]$Relative,[string]$Fallback) {
    if ($Supplied) { return (Resolve-Path -LiteralPath $Supplied).Path }
    $place = [IO.DirectoryInfo]::new($root)
    while ($place) {
        $candidate = Join-Path $place.FullName $Relative
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
        $place = $place.Parent
    }
    return (Get-Command $Fallback -ErrorAction Stop).Source
}
$scratch = Join-Path $root 'scratch'
foreach ($d in @('home','temp','logs','captures','config','data','cache','home/AppData/Local','home/AppData/Roaming')) {
    [void][IO.Directory]::CreateDirectory((Join-Path $scratch $d))
}
$paths = @{
    TEMP='temp'; TMP='temp'; APPDATA='home/AppData/Roaming'; LOCALAPPDATA='home/AppData/Local'
    HOME='home'; USERPROFILE='home'; BLENDER_USER_CONFIG='config'; BLENDER_USER_DATAFILES='data'
    XDG_CACHE_HOME='cache'; XDG_CONFIG_HOME='config'; XDG_DATA_HOME='data'
}
$original = @{}
foreach ($k in $paths.Keys) {
    $original[$k] = [Environment]::GetEnvironmentVariable($k,'Process')
    [Environment]::SetEnvironmentVariable($k, (Join-Path $scratch $paths[$k]), 'Process')
}
Push-Location -LiteralPath $root
try {
    if ($Task -in @('craft','version')) {
        $b = Find-BellarchTool $Blender '.tools/blender-4.5.16/blender-4.5.16-windows-x64/blender.exe' 'blender'
        if ($Task -eq 'craft') {
            & $b --background --factory-startup --disable-autoexec -t 2 --python-exit-code 1 --python sources/22_workshop.py
            if ($LASTEXITCODE -ne 0) { throw '母件生成失败' }
            return
        }
        & $b --background --factory-startup --disable-autoexec --version | Select-Object -First 10
    }
    $g = Find-BellarchTool $Godot '.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe' 'godot'
    if ($Task -eq 'version') { & $g --headless --version; return }
    $options = @('--path','project','--log-file',(Join-Path $scratch "logs/22_$Task.log"),'--disable-crash-handler')
    if ($Task -notin @('gpu','capture')) { $options += @('--headless','--single-threaded-scene') }
    switch ($Task) {
        'demo' { $options += @('--fixed-fps','60','--quit-after','180','--','--guest','--test-22') }
        'import' { $options += '--import' }
        'gpu' { $options += @('--rendering-driver','opengl3','--','--guest') }
        'capture' { $options += @('--rendering-driver','opengl3','--resolution','1600x900','--fixed-fps','60','--quit-after','26000','--script','res://tests/controls.gd','--','--guest','--capture-22','--test-22') }
        default {
            $limit = if ($Task -eq 'walk') { '280000' } elseif ($Task -in @('journey','controls')) { '45000' } elseif ($Task -eq 'audit') { '1400' } else { '18000' }
            $options += @('--fixed-fps','60','--quit-after',$limit,'--script',"res://tests/$Task.gd",'--','--test-22')
        }
    }
    & $g @options
    if ($LASTEXITCODE -ne 0) { throw "22 组 $Task 引擎返回 $LASTEXITCODE" }
    $errorsInLog = Select-String -LiteralPath (Join-Path $scratch "logs/22_$Task.log") -Pattern 'SCRIPT ERROR:|^ERROR:|SHADER ERROR:'
    if ($errorsInLog) { throw "22 组 $Task 日志中有异常，不能记作通过" }
    if ($Task -in @('audit','journey','verify','walk','audio','controls','capture')) {
        $finished = Select-String -LiteralPath (Join-Path $scratch "logs/22_$Task.log") -Pattern '^22_RESULT PASS'
        if (-not $finished) { throw "22 组 $Task 未运行到测试终点" }
    }
} finally {
    Pop-Location
    foreach ($k in $paths.Keys) { [Environment]::SetEnvironmentVariable($k, $original[$k], 'Process') }
}
