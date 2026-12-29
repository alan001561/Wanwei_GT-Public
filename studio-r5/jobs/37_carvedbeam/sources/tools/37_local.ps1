param(
    [ValidateSet('godot','python','blender','version')][string]$Tool = 'version',
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$PassThrough
)
$ErrorActionPreference = 'Stop'
$previousDirectory = (Get-Location).Path
$previousEncoding = [Console]::OutputEncoding
$folders = @('TEMP','TMP','APPDATA','LOCALAPPDATA','BLENDER_USER_CONFIG','BLENDER_USER_SCRIPTS','BLENDER_USER_DATAFILES','BLENDER_USER_EXTENSIONS','BLENDER_USER_RESOURCES','XDG_CONFIG_HOME','XDG_DATA_HOME','XDG_CACHE_HOME')
$before = @{}
foreach($name in ($folders + @('PYTHONDONTWRITEBYTECODE','PYTHONUTF8','PYTHONNOUSERSITE','OPENBLAS_NUM_THREADS','OMP_NUM_THREADS','PYTHONIOENCODING','PYTHONPATH'))){
    $before[$name] = [Environment]::GetEnvironmentVariable($name,'Process')
}
try {
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$base = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
if(Test-Path -LiteralPath (Join-Path $base 'ready.json')){throw '本目录已经封存。请在单独还原的副本中复跑。'}
$private = Join-Path $base '_local'
foreach($name in $folders){
    $subdir = New-Item -ItemType Directory -Path (Join-Path $private $name) -Force
    Set-Item -Path ('Env:'+$name) -Value $subdir.FullName
}
$env:PYTHONDONTWRITEBYTECODE = '1'
$env:PYTHONUTF8 = '1'
$env:PYTHONNOUSERSITE = '1'
$env:OPENBLAS_NUM_THREADS = '1'
$env:OMP_NUM_THREADS = '1'
$env:PYTHONIOENCODING = 'utf-8'
Set-Location -LiteralPath $base
$parent = Get-Item -LiteralPath $base
while ($null -ne $parent -and !(Test-Path -LiteralPath (Join-Path $parent.FullName '.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe') -ErrorAction SilentlyContinue)) {
    $parent = $parent.Parent
}
if ($null -ne $parent) {
    $tools = Join-Path $parent.FullName '.tools'
    $engine = Join-Path $tools 'godot-4.8\Godot_v4.8-stable_win64_console.exe'
    $bdir = Join-Path $tools 'blender-4.5.16\blender-4.5.16-windows-x64'
} else {
    $engine = 'godot'
    $bdir = Join-Path $private 'b45'
}
if ($Tool -ne 'godot') {
    if (Test-Path -LiteralPath (Join-Path $private 'b45\blender.exe')) { $bdir = Join-Path $private 'b45' }
    if ($Tool -in @('version','blender')) {
        $blender = Join-Path $bdir 'blender.exe'
        if (!(Test-Path -LiteralPath $blender -ErrorAction SilentlyContinue)) { $blender='blender' }
    }
    if ($Tool -in @('version','python')) {
        $pyArgs = @('-B','-X','utf8')
        $localPython = Join-Path $private '37_blender_py\bin\python.exe'
        if (Test-Path -LiteralPath $localPython) {
            $python = $localPython
            $pyArgs += '-S'
            $env:PYTHONPATH = (Join-Path $private '37_blender_py\lib\site-packages')+';'+$env:PYTHONPATH
        } else {
            $python = Join-Path $bdir '4.5\python\bin\python.exe'
            if (!(Test-Path -LiteralPath $python -ErrorAction SilentlyContinue)) { $python='python' }
        }
    }
}
switch($Tool) {
    'version' {
        & $engine --headless --version
        & $blender --background --factory-startup --disable-autoexec --version | Select-Object -First 6
        & $python @pyArgs -c "import numpy as np, sys; print(sys.version, np.__version__)"
    }
    'godot' { & $engine --headless --path project @PassThrough }
    'python' { & $python @pyArgs @PassThrough }
    'blender' { & $blender --background --factory-startup --disable-autoexec --threads 2 --python-exit-code 1 @PassThrough }
}
$result = $LASTEXITCODE
} finally {
    Set-Location -LiteralPath $previousDirectory
    [Console]::OutputEncoding = $previousEncoding
    foreach($name in $before.Keys) {
        [Environment]::SetEnvironmentVariable($name,$before[$name],'Process')
    }
}
exit $result
