param(
    [ValidateSet('Before','Test','Probe','Motion','Compat','Capture')][string]$Mode='Test',
    [string]$Godot,
    [switch]$ControllerSlot
)
$ErrorActionPreference='Stop'
$job=(Resolve-Path -LiteralPath "$PSScriptRoot/..").Path
if (!$Godot) { $Godot="$job/../../../../../.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe" }
$Godot=(Resolve-Path -LiteralPath $Godot).Path
$ev="$job/r5/evidence"
$base="$ev/baseline/project"
if ($Mode -eq 'Capture' -and !$ControllerSlot) { throw '仅供总控在预留时段运行。' }
# 原始 22 文件按相对路径与 SHA-256 组成稳定签名，避免比较对象被替换。
$refRoot=(Resolve-Path -LiteralPath $base).Path
[string[]]$entries=Get-ChildItem -Recurse -File -LiteralPath $refRoot | ForEach-Object {
    $_.FullName.Substring($refRoot.Length+1).Replace('\','/') + '=' + (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
}
[Array]::Sort($entries,[StringComparer]::Ordinal)
$baselineHash=[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash(
    [Text.Encoding]::UTF8.GetBytes(($entries -join "`n")))).Replace('-','')
if ($entries.Count -ne 22 -or $baselineHash -ne '1F9F4C34D24B7738A1FAC8F0EEEE67FD07F38E79C84F0E96F5C768460E9643F1') {
    throw '对照原件与开工快照不符'
}
function RunProbe([string]$phase,[string]$probe,[switch]$Draw) {
    $stem="${phase}_${probe}"
    $sentinel = @{
        test_abyss='挂点 19 路线采样 8004'
        probe='岸坡对照完成'
        frames='机位检查完成 27'
        crossings='验收汇总'
        traverse='连续试走完成'
        compat='兼容复验完成'
    }
    $argsR5=@('--headless','--quit-after','150')
    if ($probe -eq 'traverse') { $argsR5=@('--headless','--quit-after','8500') }
    if ($Draw) {
        $argsR5=@('--rendering-method','gl_compatibility','--resolution','960x540','--position','-32000,-32000','--quit-after','100')
    }
    & $Godot --path "$ev/work_$phase" --audio-driver Dummy --fixed-fps 60 --single-threaded-scene --log-file "$ev/$stem.log" @argsR5 --script "res://demo/$probe.gd" -- $phase $ev
    if ($LASTEXITCODE -or (Select-String -LiteralPath "$ev/$stem.log" -Pattern 'ERROR:|SCRIPT ERROR|SHADER ERROR')) {throw "失败：$stem"}
    if (!(Select-String -LiteralPath "$ev/$stem.log" -Encoding UTF8 -SimpleMatch -Pattern $sentinel[$probe])) { throw "提前退出：$stem" }
    if ($Draw -and !(Select-String -LiteralPath "$ev/$stem.log" -Encoding UTF8 -Pattern '实拍 27 ')) { throw '复拍不完整' }
}
$phases = if ($Mode -eq 'Capture') { @('before','after') } elseif ($Mode -eq 'Before') { 'before' } else { 'after' }
foreach ($phase in $phases) {
    $src=if ($phase -eq 'before') { $base } else { "$job/project" }
    $dest="$ev/work_$phase"
    [void][IO.Directory]::CreateDirectory($dest)
    if ((Get-Item -LiteralPath $dest).LinkType) { throw '测试目录不是本地目录' }
    Get-ChildItem -LiteralPath $src -Force | Where-Object { $_.Name -ne '.godot' } |
        ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $dest -Recurse -Force }
    Get-ChildItem -LiteralPath "$job/r5/tests" -Filter '*.gd' | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination "$dest/demo" -Force
    }
    if ($Mode -eq 'Capture') { RunProbe $phase 'frames' -Draw; continue }
    if ($Mode -eq 'Motion') { RunProbe $phase 'traverse'; continue }
    if ($Mode -eq 'Compat') { RunProbe $phase 'compat'; continue }
    RunProbe $phase 'test_abyss'
    RunProbe $phase 'probe'
    RunProbe $phase 'frames'
    if ($Mode -eq 'Test') {
        RunProbe $phase 'crossings'
        RunProbe $phase 'traverse'
        RunProbe $phase 'compat'
    }
}
