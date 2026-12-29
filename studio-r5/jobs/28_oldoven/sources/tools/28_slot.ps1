# 只在总控已排到本组的工作副本中手动选择一个工序。无参数不启动引擎。
param(
    [ValidateSet('Info','Import','Guest','Frames','Long','Actor','Blend')][string]$Stage='Info',
    [string]$ToolsRoot=''
)
. "$PSScriptRoot\28_env.ps1" -ToolsRoot $ToolsRoot
$Project28 = Join-Path $OvenHome 'project'
if ($Stage -eq 'Info') {
    Write-Output '总控错峰专用。Import 独立导入，Guest 人工试玩，Frames 固定取景，Long 帧时间采集，Actor 已授权演员，Blend 母件回读。'
    return
}
if ($Stage -eq 'Blend') {
    & $Blender28 --background --factory-startup --disable-autoexec -t 1 --python-exit-code 17 --python (Join-Path $PSScriptRoot '28_reopen.py')
} elseif ($Stage -eq 'Import') {
    & $Godot28 --headless --path $Project28 --import
} elseif ($Stage -eq 'Guest') {
    & $Godot28 --path $Project28 --rendering-driver opengl3 -- --guest
} else {
    $Extra28 = @('--guest','--28-proof','--28-slot')
    if ($Stage -eq 'Long') { $Extra28 += '--28-bench' }
    if ($Stage -eq 'Actor') {
        if (-not (Test-Path -LiteralPath (Join-Path $Project28 'tests\28_permitted_actor.tscn'))) { throw '试验副本中尚未放入获准的成品参考演员。' }
        $Extra28 += '--28-actor'
    }
    & $Godot28 --path $Project28 --rendering-driver opengl3 --script res://tests/28_capture.gd -- @Extra28
}
if ($LASTEXITCODE -ne 0) { throw "本组 $Stage 退出 $LASTEXITCODE" }
