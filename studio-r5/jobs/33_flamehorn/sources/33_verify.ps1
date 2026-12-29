param([string]$ToolRoot = '')
# PowerShell 7。只在本组下生成小型验收日志。进程逐一退出后再开下一个。
. (Join-Path $PSScriptRoot '33_env.ps1') -ToolRoot $ToolRoot
$stamp33 = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ')
$run33 = Join-Path $Job33 "proof/33_run_${stamp33}_$PID"
if (Test-Path -LiteralPath $run33) { throw '验收目录重名，未改写任何已有记录。' }
[void][IO.Directory]::CreateDirectory($run33)
$status33 = Join-Path $run33 '33_steps.log'

function Write-FlamehornRecord {
    param([string]$Line)
    Add-Content -LiteralPath $status33 -Encoding utf8NoBOM -Value $Line
    Write-Host $Line
}

function Invoke-FlamehornCheck {
    param([string]$Label, [string]$Program, [string[]]$Arguments, [string[]]$Markers)
    $file = Join-Path $run33 ($Label+'.log')
    $memory = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1MB
    $disk = (Get-PSDrive -Name C).Free / 1GB
    Write-FlamehornRecord ('{0} 可用内存 {1:N2} GiB，C 盘剩余 {2:N2} GiB' -f $Label,$memory,$disk)
    if ($memory -lt 1 -and $Label -in @('33_entry','33_verify','33_restart')) {
        throw '可用内存低于 1 GiB，本次只保留前面已完成的轻量核验。'
    }
    $lines = @(& $Program @Arguments 2>&1 | ForEach-Object { $_.ToString() } | Tee-Object -FilePath $file)
    $result = $LASTEXITCODE
    $bad = @($lines | Where-Object { $_ -match 'SCRIPT ERROR|SHADER ERROR|ERROR:|WARNING:|ObjectDB instances leaked|^33_(提示)?不符' })
    $missing = @($Markers | Where-Object { -not (($lines -join "`n").Contains($_)) })
    Write-FlamehornRecord "$Label 退出码 $result，异常行 $($bad.Count)，缺少结束标记 $($missing.Count)"
    if ($result -ne 0 -or $bad.Count -or $missing.Count) {
        throw "$Label 未通过。请查看 $file。$($bad | Select-Object -First 2) $missing"
    }
    return $lines
}

function Get-FlamehornInputs {
    $list = @('R5_START.md','R5_RESUME_PROMPT.md','project/project.godot','proof/33_mesh_audit.json','proof/33_audio_audit.json')
    foreach ($dir in @('sources','licenses','research','project/districts/glass_deep/33_flamehorn','project/tests')) {
        foreach ($f in (Get-ChildItem -File -LiteralPath (Join-Path $Job33 $dir))) {
            $list += ($dir+'/'+$f.Name)
        }
    }
    foreach ($name in ($list | Sort-Object -Unique)) {
        $hash = (Get-FileHash -LiteralPath (Join-Path $Job33 $name) -Algorithm SHA256).Hash.ToLowerInvariant()
        "$hash  $name"
    }
}

Write-FlamehornRecord "33 组独立串行复跑，UTC $stamp33"
$before33 = @(Get-FlamehornInputs)
Set-Content -LiteralPath (Join-Path $run33 '33_inputs.sha256') -Encoding utf8NoBOM -Value $before33
$raw33 = Invoke-FlamehornCheck '33_existing' $Python33 @('-B','sources/33_check_existing.py') @(
    '33_原件比对 网格 98 顶点 107792 三角形 154658','33_原件比对 声音 39 循环 4 总采样帧 2050920',
    '33_mesh_audit.json e8d89527debd86db781f2645dc15bd4071b55abc229470165ec0b86365ea1eb1',
    '33_audio_audit.json c819c47a7f531a98ec1c94dbbfbdeb6ed6c5075025818f4c16f3548d26ebd53c')
$headless33 = @('--headless','--path','project')
$entry33 = Invoke-FlamehornCheck '33_entry' $Godot33 ($headless33+@('--quit-after','300','--','--guest','--33-check')) @(
    '33_开场 res://districts/glass_deep/33_flamehorn/33_guest.tscn','读档=false 隔离=true','33_正常退出 已存隔离档=true 音频已停止=true')
$log33 = @(Invoke-FlamehornCheck '33_verify' $Godot33 ($headless33+@('--script','res://tests/verify.gd','--quit-after','900','--','--33-trace')) @(
    '33_时序合计 检查=1656 失败=0','33_入口契约 接口=9 地址=256 冻结口=3','33_审计实载 网格=98',
    '33_声画联核 组合=72 动作音事件=216','33_写入冲突 同名未完成文件=2 写入尝试=3 读回持炭=true 发炭=1',
    '33_路线 meal','33_路线 skill','33_验收结束','失败=0 独立场景=13 重进=11 写档=15 关键档恢复=4'))
$samples33 = @($log33 | ForEach-Object {
    if ($_ -match '^33_重启样本 (33_验收_(?:meal|skill)_\d+_\d+) (33_\d{16}_\d{6}\.json)$') { $Matches[1]; $Matches[2] }
})
if ($samples33.Count -ne 4) { throw '未能提取两份本轮隔离档名，停止重开。' }
$restart33 = Invoke-FlamehornCheck '33_restart' $Godot33 ($headless33+@('--script','res://tests/33_test_restart.gd','--quit-after','300','--')+$samples33) @(
    '33_跨进程 meal','33_跨进程 skill','33_重启结束','失败=0 重进=2 写档=0')
$rows33 = @($log33 | ForEach-Object {
    if ($_ -match '^33_明细 (.+)$') {
        $v = ConvertFrom-Json -InputObject $Matches[1]
        if ($v.Count -ne 8) { throw '时序明细字段不符。' }
        [pscustomobject][ordered]@{
            '输入帧率'=$v[0]; '招式'=$v[1]; '危险起拍'=$v[2]; '首伤拍'=$v[3]; '外帧序号'=$v[4]
            '本帧结束拍'=$v[5]; '扣除体力'=$v[6]; '动作音次数'=$v[7]
        }
    }
})
if ($rows33.Count -ne 72 -or @($rows33 | Group-Object -Property 输入帧率,招式).Count -ne 72) {
    throw '时序明细缺失或重复。'
}
$rows33 | Export-Csv -LiteralPath (Join-Path $run33 '33_windows.csv') -NoTypeInformation -Encoding utf8BOM
$after33 = @(Get-FlamehornInputs)
if (Compare-Object -ReferenceObject $before33 -DifferenceObject $after33) { throw '验收期间输入文件发生变化，保留日志供核对。' }
Write-FlamehornRecord ($log33 | Where-Object { $_ -like '33_验收结束*' })
Write-FlamehornRecord ($restart33 | Where-Object { $_ -like '33_重启结束*' })
Write-FlamehornRecord "核验输入 $($after33.Count) 份，执行前后内容一致。时序实测 $($rows33.Count) 行。"
Write-FlamehornRecord '已完成本组无窗口检查。未运行导入、GPU、总装、外部联机或发布。'
Write-Output $run33
