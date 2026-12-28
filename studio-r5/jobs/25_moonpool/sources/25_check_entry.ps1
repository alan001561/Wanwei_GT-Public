#requires -Version 7.0
param([string]$Godot = "")

# 只编排本组现有的无窗口脚本。工程直启不传 --script，不启动导入或渲染。
$ErrorActionPreference = 'Stop'
$home25 = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$runner25 = Join-Path $PSScriptRoot '25_headless.ps1'
$project25 = Join-Path $home25 'project'
$guest25 = Join-Path $project25 '.25_guest'
$run25 = '25_launch_' + [DateTimeOffset]::UtcNow.ToString("yyyyMMdd'T'HHmmssfff'Z'")
$proof25 = Join-Path $home25 'proof'
$cache25 = Join-Path $home25 '.local'
foreach ($dir25 in @($project25, $proof25, $cache25)) {
    if (Test-Path -LiteralPath $dir25) {
        if ((Get-Item -Force -LiteralPath $dir25).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw '不在重定向目录中执行本组入口核验'
        }
    } else {
        if ($dir25 -eq $project25) { throw '本组 project 缺失' }
        [IO.Directory]::CreateDirectory($dir25) | Out-Null
    }
}

function Get-MoonpoolInputs {
    # 按明确的运行目录取证，不遍历测试档、试玩档或用户目录。
    $list25 = @(Get-Item -LiteralPath (Join-Path $project25 'project.godot'),$runner25,$PSCommandPath)
    foreach ($sub25 in @('demo','tests','districts/glass_deep/25_moonpool')) {
        $list25 += Get-ChildItem -LiteralPath (Join-Path $project25 $sub25) -File |
            Where-Object { $_.Extension -in '.gd','.gdshader','.tscn','.w25' }
    }
    foreach ($file25 in ($list25 | Sort-Object FullName)) {
        [ordered]@{
            path = [IO.Path]::GetRelativePath($home25,$file25.FullName).Replace('\','/')
            bytes = $file25.Length
            sha256 = (Get-FileHash -LiteralPath $file25.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        }
    }
}

function Get-MoonpoolCapacity {
    $disk25 = (Get-Item -LiteralPath $home25).PSDrive
    $data25 = [ordered]@{
        '工作盘' = $disk25.Name
        '剩余GiB' = [math]::Round($disk25.Free/1GB,2)
        '试玩档目录存在' = Test-Path -LiteralPath $guest25
        '导入缓存目录存在' = Test-Path -LiteralPath (Join-Path $project25 '.godot')
    }
    if ($IsWindows) {
        $data25['可用内存GiB'] = [math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB,2)
    }
    $data25
}

function Get-MoonpoolTestDigests([string]$Slot) {
    if ($Slot -cnotmatch '^entry_[0-9]+_[0-9]+_[0-9]+$') { throw '没有可供复核的隔离槽' }
    $test25 = Join-Path $project25 ".25_test/$Slot"
    foreach ($side25 in @('a','b')) {
        $file25 = Join-Path $test25 "25_tide_$side25.json"
        (Get-FileHash -LiteralPath $file25 -Algorithm SHA256).Hash.ToLowerInvariant()
    }
}

# 独占本次运行，退出时仅释放本脚本刚建立的临时标记。
$claim25 = [IO.FileStream]::new((Join-Path $cache25 '25_entry.run'),[IO.FileMode]::CreateNew,
    [IO.FileAccess]::Write,[IO.FileShare]::None,1,[IO.FileOptions]::DeleteOnClose)
try {
    $inputs25 = @(Get-MoonpoolInputs)
    $before25 = Get-MoonpoolCapacity
    $runs25 = @()
    $status25 = 0
    foreach ($case25 in @('default','guest','verify','resume')) {
        $part25 = @{ '项目'=$case25 }
        $options25 = @{ Godot=$Godot; Record="${run25}_${case25}.log"; Receipt=$part25 }
        if ($case25 -ne 'verify') { $options25['Scene']=$true }
        if ($case25 -in 'guest','resume') { $options25['Arguments']=@('--guest') }
        if ($case25 -eq 'resume') {
            $slot25 = $runs25[2]['隔离槽']
            $options25['RevisitSlot'] = $slot25
            $part25['直启前双槽摘要'] = @(Get-MoonpoolTestDigests $slot25)
        }
        & $runner25 @options25
        $result25 = $LASTEXITCODE
        $runs25 += $part25
        if ($result25 -ne 0) { $status25 = $result25; break }
        if (!$part25['引擎'] -or !$part25['日志SHA256']) { $status25=5; break }
        if ($case25 -eq 'resume') {
            $part25['直启后双槽摘要'] = @(Get-MoonpoolTestDigests $slot25)
            $part25['归点一致'] = $part25['落脚'] -ceq $runs25[2]['归点']
            $part25['只读续档'] = ($part25['直启前双槽摘要'] -join ',') -ceq ($part25['直启后双槽摘要'] -join ',')
            if (!$part25['归点一致'] -or !$part25['只读续档']) { $status25=8 }
        }
    }
    $after25 = Get-MoonpoolCapacity
    $same25 = ($inputs25 | ConvertTo-Json -Depth 4 -Compress) -ceq (@(Get-MoonpoolInputs) | ConvertTo-Json -Depth 4 -Compress)
    if (!$same25 -or $after25['试玩档目录存在'] -ne $before25['试玩档目录存在']) { $status25=6 }
    $record25 = [ordered]@{
        '归属'='25_moonpool'
        '范围'='GT-D1.0 独立入口，无窗口串行轻量核验'
        '时间基准'='UTC'
        '复跑'='& ./sources/25_check_entry.ps1'
        '开始前'=$before25
        '结束后'=$after25
        '运行'=$runs25
        '运行文件前后相同'=$same25
        '总退出码'=$status25
        '运行文件'=$inputs25
    }
    $json25 = $record25 | ConvertTo-Json -Depth 7
    [IO.File]::WriteAllText((Join-Path $proof25 "$run25.json"),$json25,[Text.UTF8Encoding]::new($false))
    Write-Output "串行核验记录 proof/$run25.json  总退出码 $status25"
} finally {
    $claim25.Dispose()
}
exit $status25
