# 从本组根执行。无窗口复测在全新副本中进行，默认不在已交件目录改写 proof。
param([switch]$ImportAudio,[switch]$Record,[switch]$ImportOnly,[switch]$Diagnostics)
. (Join-Path $PSScriptRoot '40_env.ps1')
if ($Record -and [IO.File]::Exists((Join-Path $Root40 'ready.json'))) { throw '固定版禁止回写。复跑时省略 -Record，结果保存在临时副本。' }
$stage40 = New-BlueclothTestCopy
$binary40 = if ($ImportAudio -or $ImportOnly) { Get-BlueclothPortableGodot } else { $Godot40 }
$runRoot40 = Join-Path $stage40 'project'
$evidence40 = Join-Path $stage40 'proof'
$inputManifest = @(foreach ($file in Get-ChildItem -LiteralPath $runRoot40 -File -Recurse | Sort-Object FullName) {
    [ordered]@{
        path='project/'+$file.FullName.Substring($runRoot40.Length+1).Replace('\','/')
        bytes=$file.Length
        sha256=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    }
})
[IO.File]::WriteAllText((Join-Path $evidence40 '40_tested_files.json'),(ConvertTo-Json -InputObject $inputManifest -Depth 4),[Text.UTF8Encoding]::new($false))
function Invoke-BlueclothCheck {
    param([string]$Log,[string]$Marker,[string[]]$Options)
    $started = [System.Diagnostics.Stopwatch]::StartNew()
    $lines = @(& $binary40 --headless --single-threaded-scene --path $runRoot40 --log-file (Join-Path $stage40 '40_engine.log') @Options 2>&1 | ForEach-Object {
        $line = ([string]$_).Replace($stage40,'.').Replace($Root40,'本组').Replace($ToolHome40,'工具')
        $line -replace '\x1B\[[0-?]*[ -/]*[@-~]',''
    })
    $exit = $LASTEXITCODE
    $started.Stop()
    $lines | ForEach-Object { Write-Host $_ }
    $lines += "40 进程实测 $Log 退出 $exit 耗时 $($started.ElapsedMilliseconds) ms"
    [IO.File]::WriteAllLines((Join-Path $evidence40 ('logs\40_'+$Log+'.log')),[string[]]$lines,[Text.UTF8Encoding]::new($false))
    if ($exit -ne 0 -or ($lines -match 'SCRIPT ERROR:|^ERROR:|^WARNING:|^SHADER ERROR:|^FATAL:')) { throw "复测有报错 $Log" }
    if ($Marker -and !($lines -match $Marker)) { throw "缺少完成记录 $Log" }
}
Write-Host ('40 复测根 ' + $stage40.Substring($Owner40.Length+1))
if ($ImportAudio -or $ImportOnly) {
    $tracks = @(Get-ChildItem -LiteralPath (Join-Path $runRoot40 'demo\40_audio') -File -Filter '*.wav')
    $bytes = ($tracks | Measure-Object -Property Length -Sum).Sum
    if ($tracks.Count -ne 11 -or $bytes -gt 2100000) { throw '本次仅允许十一段小型声音源的无窗口导入' }
    Invoke-BlueclothCheck 'import' '' @('--import')
    $cache = @(Get-ChildItem -LiteralPath (Join-Path $runRoot40 '.godot\imported') -File -Filter '*.sample')
    if ($cache.Count -ne 11) { throw "音频导入数与来源不符 $($cache.Count)" }
    Write-Host "40 仅 $($tracks.Count) 段 WAV，共 $bytes 字节，生成 $($cache.Count) 份引擎声音资源"
    [IO.File]::AppendAllText((Join-Path $evidence40 'logs\40_import.log'),"40 仅 $($tracks.Count) 段 WAV，共 $bytes 字节，生成 $($cache.Count) 份引擎声音资源`n",[Text.UTF8Encoding]::new($false))
}
if (!$ImportOnly) {
    Invoke-BlueclothCheck 'verify' '^40_BLUECLOTH_VERIFY_OK$' @('--script','res://tests/verify.gd','--','--record40')
    Invoke-BlueclothCheck 'camera_plan' '无窗口机位预检，无截图.*缺陷 \[\]' @('--script','res://tests/40_capture.gd','--','--plan40','--record40')
    Invoke-BlueclothCheck 'guest_headless' '40 独立演示就绪' @('--quit-after','18','--','--guest')
    if ($Diagnostics) {
        Invoke-BlueclothCheck 'survey' '接缝异常 \[\]' @('--script','res://tests/40_survey.gd')
        Invoke-BlueclothCheck 'market' '40 市街缺陷 \[\]' @('--script','res://tests/40_market_test.gd')
        Invoke-BlueclothCheck 'walk' '40 实走缺陷 \[\]' @('--script','res://tests/40_walkcheck.gd')
        Invoke-BlueclothCheck 'playtest' '40 输入缺陷 \[\]' @('--script','res://tests/40_playtest.gd')
    }
    $full40 = $runRoot40
    $runRoot40 = Join-Path $stage40 'standalone'
    [IO.Directory]::CreateDirectory((Join-Path $runRoot40 'tests')) | Out-Null
    [IO.File]::WriteAllText((Join-Path $runRoot40 'project.godot'),"config_version=5`n[rendering]`nrenderer/rendering_method=`"gl_compatibility`"`n",[Text.UTF8Encoding]::new($false))
    foreach ($row in $inputManifest) {
        if (!$row.path.StartsWith('project/districts/') -and $row.path -ne 'project/tests/40_portable.gd') { continue }
        $target = Join-Path $runRoot40 $row.path.Substring(8)
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target)) | Out-Null
        [IO.File]::Copy((Join-Path $stage40 $row.path),$target)
    }
    Invoke-BlueclothCheck 'portable' '40 独立模块 无演示目录 true.*缺陷 \[\]' @('--script','res://tests/40_portable.gd','--','--minimal40')
    $runRoot40 = $full40
}
if ($Record) {
    foreach ($item in Get-ChildItem -LiteralPath $evidence40 -File -Recurse) {
        $file = Join-Path (Join-Path $Root40 'proof') ($item.FullName.Substring($evidence40.Length+1))
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file)) | Out-Null
        [IO.File]::Copy($item.FullName,$file,$true)
    }
}
Write-Host '40 无窗口复测完成，临时副本与演示存档保持分离'
