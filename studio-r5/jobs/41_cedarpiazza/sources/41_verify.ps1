# 只运行独立主场景和无窗口检查。每个引擎进程结束后才启动下一个。
param([string]$ToolRoot = "")
$ErrorActionPreference = 'Stop'
$original41 = Get-Location
$saved41 = @{}
foreach ($name41 in @("TEMP","TMP","APPDATA","LOCALAPPDATA","BLENDER_USER_RESOURCES","PYTHONDONTWRITEBYTECODE","PYTHONUTF8","OPENBLAS_NUM_THREADS","OMP_NUM_THREADS","CEDAR41_HOME")) {
    $saved41[$name41] = [Environment]::GetEnvironmentVariable($name41,'Process')
}
try {
    . (Join-Path $PSScriptRoot '41_env.ps1') -ToolRoot $ToolRoot
    if (-not (Test-Path -LiteralPath $Godot41 -PathType Leaf)) { throw "未找到本机 Godot，请指定工具根或 CEDAR41_ENGINE。" }
    $serial41 = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds().ToString()
    $out41 = Join-Path $Job41 "scratch/reports/run_$serial41"
    [IO.Directory]::CreateDirectory($out41) | Out-Null
    $status41 = [Collections.Generic.List[object]]::new()
    $version41 = (& $Godot41 --headless --version | Out-String).Trim()
    Write-Output "无窗口复测 $version41"
    function Invoke-Cedar41Check {
        param([string]$Tag,[string]$Marker,[string[]]$Arguments)
        $result41 = Join-Path $out41 "41_$Tag.log"
        $transcript41 = Join-Path $out41 "41_${Tag}_console.log"
        $flags41 = @('--headless','--path','project','--log-file',$result41) + $Arguments
        $begin41 = [DateTimeOffset]::UtcNow
        & $Godot41 @flags41 2>&1 | Tee-Object -LiteralPath $transcript41
        $exit41 = $LASTEXITCODE
        $elapsed41 = [long]([DateTimeOffset]::UtcNow - $begin41).TotalMilliseconds
        if (-not (Test-Path -LiteralPath $result41 -PathType Leaf) -or -not (Test-Path -LiteralPath $transcript41 -PathType Leaf)) { throw "没有取得运行日志 $Tag" }
        $content41 = [IO.File]::ReadAllText($result41,[Text.Encoding]::UTF8)
        $console41 = [IO.File]::ReadAllText($transcript41,[Text.Encoding]::UTF8)
        $complete41 = $content41.Contains($Marker) -and $console41.Contains($Marker)
        if ($Tag -in 'boot','guest') { $complete41 = $complete41 -and $console41.Contains('41_BOOT_CLOSED') }
        $clean41 = ($content41 + "`n" + $console41) -notmatch '(?im)^\s*(?:SCRIPT ERROR|ERROR|USER ERROR|FATAL|WARNING|USER WARNING)\s*:'
        $cmdText41 = ((@('godot','--headless','--path','project')+$Arguments) -join ' ').Replace('\','/').Replace($Content41.Replace('\','/')+'/','../')
        if ($cmdText41 -match '(?i)((?<![a-z])[a-z]:[\\/]|[\\/]Users[\\/])') { throw "复跑命令包含绝对路径 $Tag" }
        $status41.Add([ordered]@{test=$Tag;engine=$version41;started_utc=$begin41.UtcDateTime.ToString('o');wall_ms=$elapsed41;exit=$exit41;marker=$Marker;found=$complete41;clean=$clean41;command=$cmdText41})
        [IO.File]::WriteAllText((Join-Path $out41 '41_进程.json'),(ConvertTo-Json -InputObject $status41.ToArray() -Depth 5),[Text.UTF8Encoding]::new($false))
        if ($exit41 -ne 0 -or -not $complete41 -or -not $clean41) {
            throw "复验未通过 $Tag。退出码 $exit41，完成标记 $complete41，日志无异常 $clean41。"
        }
    }
    Invoke-Cedar41Check 'boot' '独立入口已就绪 · 独立' @('--quit-after','240','--','--check_boot41')
    Invoke-Cedar41Check 'guest' '独立入口已就绪 · 访客' @('--quit-after','240','--','--guest','--check_boot41')
    Invoke-Cedar41Check 'verify' '41_ENTRY_VERIFIED' @('--script','res://tests/verify.gd','--quit-after','600')
    foreach ($name41 in @('41_走线.csv','41_机位.json','41_前向视线.json','41_双向净空.json','41_入口复验.json')) {
        $source41 = Join-Path $Job41 "scratch/reports/$name41"
        Copy-Item -LiteralPath $source41 -Destination (Join-Path $out41 $name41)
    }
    Invoke-Cedar41Check 'exit' '41_SAVE_EXIT_OK' @('--script','res://tests/41_follow.gd','--quit-after','240','--','--guest',"--check41=$serial41")
    Invoke-Cedar41Check 'reopen' '41_REOPEN_OK' @('--script','res://tests/41_follow.gd','--quit-after','240','--','--guest',"--check41=$serial41",'--resume41')
    Invoke-Cedar41Check 'streets' '41_NOTE_EXIT_OK' @('--script','res://tests/41_neighborhood.gd','--quit-after','420','--','--guest',"--check41=$serial41")
    Copy-Item -LiteralPath (Join-Path $Job41 'scratch/reports/41_街坊实走.json') -Destination $out41
    Invoke-Cedar41Check 'recall' '41_NOTE_REOPEN_OK' @('--script','res://tests/41_neighborhood.gd','--quit-after','240','--','--guest',"--check41=$serial41",'--resume41')
    Invoke-Cedar41Check 'pointer' '41_STREET_GUIDE_OK' @('--script','res://tests/41_follow.gd','--quit-after','320','--','--guest',"--check41=$serial41",'--streets41')
    Invoke-Cedar41Check 'keys' '41_KEYS_OK' @('--script','res://tests/41_keys.gd','--fixed-fps','60','--quit-after','120000','--','--guest')
    Copy-Item -LiteralPath (Join-Path $Job41 'scratch/reports/41_现场按键.json') -Destination $out41
    Invoke-Cedar41Check 'zone' '41_ZONE_OK' @('--script','res://tests/41_contract.gd','--quit-after','320','--','--guest')
    Copy-Item -LiteralPath (Join-Path $Job41 'scratch/reports/41_全区核验.json') -Destination $out41
    Invoke-Cedar41Check 'reframe' '41_FRAME_PLAN_OK' @('--script','res://tests/41_reframe.gd','--quit-after','240','--','--guest')
    Invoke-Cedar41Check 'replay' '41_REPLAY_OK' @('--script','res://tests/41_replay.gd','--quit-after','360','--','--guest')
    Copy-Item -LiteralPath (Join-Path $Job41 'scratch/reports/41_跟拍排演.json') -Destination $out41
    $auditArgs41=@('--script','../sources/41_blend_audit.gd','--quit-after','60')
    if (Test-Path -LiteralPath (Join-Path $Content41 'handoff/R5.41.2/sources/masters/41_桂柱白石城.blend')) {
        $auditArgs41+=@('--','--portable41')
    }
    Invoke-Cedar41Check 'portable' '41_BLEND_PATHS_OK' $auditArgs41
    Write-Output "全部串行复验完成。证据目录为 scratch/reports/run_$serial41"
}
finally {
    foreach ($name41 in $saved41.Keys) {
        [Environment]::SetEnvironmentVariable($name41,$saved41[$name41],'Process')
    }
    Set-Location -LiteralPath $original41.Path
}
