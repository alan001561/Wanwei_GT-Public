# 仅用于可写的本区工作副本。所有子进程以无窗口模式运行，记录在本副本。
param(
    [switch]$ImportOnly,
    [switch]$Rebuild,
    [switch]$SkipBlender
)
. (Join-Path $PSScriptRoot '36_local.ps1')
$args36 = @('-B','sources/36_check.py','--godot',$godot36)
if ($ImportOnly) { $args36 += '--import-only' }
if ($Rebuild) { $args36 += '--rebuild' }
if (-not $SkipBlender) { $args36 += @('--blender',$blender36) }
& $python36 @args36
if ($LASTEXITCODE -ne 0) { throw "36 verification failed: $LASTEXITCODE" }
