# 在本组根下点加载，子进程用本组临时目录。工具位置只在制作用，不进入运行项目。
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$job36 = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if (Test-Path -LiteralPath (Join-Path $job36 'ready.json')) { throw '定版目录只读，请先还原分卷，在独立工作副本中复跑。' }
$tree36 = [System.IO.DirectoryInfo]::new($job36)
while ($tree36.Parent -and $tree36.Name -ne '.worktrees') { $tree36 = $tree36.Parent }
$toolbase36 = if ($tree36.Name -eq '.worktrees') { Join-Path $tree36.Parent.FullName '.tools' } else { Join-Path $job36 '.tools' }
if ($env:TOOLS36) { $toolbase36 = $env:TOOLS36 }
$godot36 = Join-Path $toolbase36 'godot-4.8\Godot_v4.8-stable_win64_console.exe'
$blendDir36 = Join-Path $toolbase36 'blender-4.5.16\blender-4.5.16-windows-x64'
$blender36 = Join-Path $blendDir36 'blender.exe'
$python36 = Join-Path $blendDir36 '4.5\python\bin\python.exe'
if ($env:GODOT36) { $godot36 = $env:GODOT36 }
if ($env:BLENDER36) { $blender36 = $env:BLENDER36 }
if ($env:PYTHON36) { $python36 = $env:PYTHON36 }
Set-Location -LiteralPath $job36
foreach ($sub36 in @('tmp','app','cache','home')) { [void][System.IO.Directory]::CreateDirectory((Join-Path $job36 ".local\$sub36")) }
$env:TEMP = "$job36\.local\tmp"
$env:TMP = $env:TEMP
$env:APPDATA = "$job36\.local\app"
$env:LOCALAPPDATA = "$job36\.local\cache"
$env:USERPROFILE = "$job36\.local\home"
$env:HOME = $env:USERPROFILE
$env:XDG_CONFIG_HOME = $env:APPDATA
$env:XDG_CACHE_HOME = $env:LOCALAPPDATA
$env:XDG_DATA_HOME = $env:APPDATA
$env:BLENDER_USER_RESOURCES = "$job36\.local\app\blender"
$env:PYTHONDONTWRITEBYTECODE = '1'
$env:PYTHONUTF8 = '1'
$env:OPENBLAS_NUM_THREADS = '1'
$env:OMP_NUM_THREADS = '1'
