# 仅影响当前进程及其子进程。工作目录固定在本组根。
$ErrorActionPreference = 'Stop'
$Root40 = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
if ([System.IO.Path]::GetFullPath((Get-Location).Path) -ne $Root40) { throw '请从本组根目录调用' }
$Owner40 = $Root40
$parent40 = [IO.Directory]::GetParent($Root40)
if ($parent40.Name -in @('handoff','.local') -and $parent40.Parent.Name -eq '40_bluecloth') {
    $Owner40 = $parent40.Parent.FullName
}
$Scratch40 = Join-Path $Owner40 '.local'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
foreach ($segment in @('temp','appdata','localappdata','profile','cache','config','data','bconfig','bscript','bdata','bext')) {
    [System.IO.Directory]::CreateDirectory((Join-Path $Scratch40 $segment)) | Out-Null
}
$env:TEMP = "$Scratch40\temp"
$env:TMP = $env:TEMP
$env:TMPDIR = $env:TEMP
$env:USERPROFILE = "$Scratch40\profile"
$env:HOME = $env:USERPROFILE
$env:APPDATA = "$Scratch40\appdata"
$env:LOCALAPPDATA = "$Scratch40\localappdata"
$env:XDG_CACHE_HOME = "$Scratch40\cache"
$env:XDG_CONFIG_HOME = "$Scratch40\config"
$env:XDG_DATA_HOME = "$Scratch40\data"
$env:BLENDER_USER_CONFIG = "$Scratch40\bconfig"
$env:BLENDER_USER_DATAFILES = "$Scratch40\bdata"
$env:BLENDER_USER_SCRIPTS = "$Scratch40\bscript"
$env:BLENDER_USER_EXTENSIONS = "$Scratch40\bext"
$env:PYTHONDONTWRITEBYTECODE = '1'
$env:PYTHONUTF8 = '1'
$env:OMP_NUM_THREADS = '1'
$env:OPENBLAS_NUM_THREADS = '1'
$ToolHome40 = [System.IO.Path]::GetFullPath((Join-Path $Owner40 '..\..\..\..\..\.tools'))
$Godot40 = if ($env:GODOT40) { $env:GODOT40 } else { Join-Path $ToolHome40 'godot-4.8\Godot_v4.8-stable_win64_console.exe' }
$BlenderHome40 = if ($env:BLENDER_HOME40) { $env:BLENDER_HOME40 } elseif ([IO.File]::Exists("$Scratch40\b40\blender.exe")) { "$Scratch40\b40" } else { Join-Path $ToolHome40 'blender-4.5.16\blender-4.5.16-windows-x64' }
$Blender40 = Join-Path $BlenderHome40 'blender.exe'
$Python40 = if ($env:PYTHON40) { $env:PYTHON40 } elseif ([IO.File]::Exists("$Scratch40\p40\bin\python.exe")) { "$Scratch40\p40\bin\python.exe" } else { Join-Path $BlenderHome40 '4.5\python\bin\python.exe' }
function Invoke-BlueclothGodot {
    & $Godot40 --headless --single-threaded-scene --path project --log-file "$Scratch40\godot40.log" @args
    if ($LASTEXITCODE -ne 0) { throw "Godot 返回 $LASTEXITCODE" }
}
function Invoke-BlueclothPython {
    & $Python40 -B @args
    if ($LASTEXITCODE -ne 0) { throw "Python 返回 $LASTEXITCODE" }
}
function New-BlueclothTestCopy {
    # 白名单只复制运行源与测试脚本。缓存、测试档、个人归程档从不复制。
    $stage = Join-Path $Scratch40 ('check_' + [Guid]::NewGuid().ToString('N'))
    $project = Join-Path $stage 'project'
    $source = Join-Path $Root40 'project'
    [IO.Directory]::CreateDirectory($project) | Out-Null
    [IO.Directory]::CreateDirectory((Join-Path $stage 'proof\logs')) | Out-Null
    [IO.File]::Copy((Join-Path $source 'project.godot'), (Join-Path $project 'project.godot'))
    foreach ($group in @('districts\glass_deep\40_bluecloth','demo','tests')) {
        $path = Join-Path $source $group
        foreach ($file in Get-ChildItem -LiteralPath $path -File -Recurse) {
            if ($file.Extension -notin @('.gd','.gdshader','.tscn','.res','.wav')) { continue }
            $next = $file.FullName.Substring($source.Length+1)
            if ($next -like 'tests\40_approved\*') { continue }
            $target = Join-Path $project $next
            [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target)) | Out-Null
            [IO.File]::Copy($file.FullName,$target)
        }
    }
    return $stage
}
function Get-BlueclothPortableGodot {
    # 便携编辑器的 _sc_ 只放在本组临时目录，不碰公用工具和系统配置。
    $source = [IO.Path]::GetFullPath($Godot40)
    $folder = [IO.Path]::GetDirectoryName($source)
    $console = [IO.Path]::GetFileName($source)
    $binary = $console.Replace('_console.exe','.exe')
    $exe = Join-Path $folder $binary
    $signature = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
    $private = Join-Path $Scratch40 ('engine_' + $signature.Substring(0,12))
    [IO.Directory]::CreateDirectory($private) | Out-Null
    foreach ($name in @($console,$binary) | Select-Object -Unique) {
        $from = Join-Path $folder $name
        $to = Join-Path $private $name
        if (![IO.File]::Exists($to)) { [IO.File]::Copy($from,$to) }
        if ((Get-FileHash -LiteralPath $to -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $from -Algorithm SHA256).Hash) { throw '本地便携复测引擎校验失败' }
    }
    [IO.File]::WriteAllText((Join-Path $private '_sc_'),'')
    return (Join-Path $private $console)
}
