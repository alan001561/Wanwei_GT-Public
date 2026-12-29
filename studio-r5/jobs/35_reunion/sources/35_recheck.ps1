<#
串行、无窗口、只用本机。原始日志按时间留新目录，既有验证与存档不覆盖。
入口与作用范围在本组 R5_HANDOFF.md。
#>
[CmdletBinding()]
param()
. (Join-Path $PSScriptRoot '35_env.ps1')
$stamp35 = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$evidence35 = Join-Path $Job35 "proof\35_resume_$stamp35"
[System.IO.Directory]::CreateDirectory($evidence35) | Out-Null
$utf35 = [System.Text.UTF8Encoding]::new($false)
$results35 = [System.Collections.Generic.List[object]]::new()

function Get-ScopedHashes35 {
    $entries = [System.Collections.Generic.List[object]]::new()
    foreach ($area in @('project\districts\glass_deep\35_reunion','project\tests','project\project.godot','sources\35_env.ps1','sources\35_recheck.ps1','R5_续作提示词.md')) {
        $items = Get-ChildItem -LiteralPath (Join-Path $Job35 $area) -File -Recurse | Sort-Object -Property FullName
        foreach ($item in $items) {
            $relative35 = [System.IO.Path]::GetRelativePath($Job35,$item.FullName).Replace('\','/')
            $entries.Add([ordered]@{
                path=$relative35
                bytes=$item.Length
                sha256=(Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
            })
        }
    }
    return $entries
}

function Invoke-LocalCase35 {
    param([string]$Case,[string[]]$Flags,[string]$Expected)
    $log35 = Join-Path $evidence35 ($Case+'.log')
    $mem35 = (Get-CimInstance -ClassName Win32_OperatingSystem).FreePhysicalMemory / 1MB
    $free35 = (Get-PSDrive -Name 'C').Free / 1GB
    if (($free35 -lt 110 -or $mem35 -lt 1) -and $Case -in @('35_entry','35_verify')) {
        Write-Warning "本轮只读和轻量核验，保留 $Case 待验。"
        $results35.Add([ordered]@{case=$Case;status='pending';free_gib=[Math]::Round($free35,2);memory_gib=[Math]::Round($mem35,2)})
        return
    }
    $argv35=@('--headless','--path',$Project35,'--log-file',(Join-Path $Job35 ".sandbox\logs\$stamp35-$Case.log"))+$Flags
    $watch35=[System.Diagnostics.Stopwatch]::StartNew()
    $out35 = & $Godot35 @argv35 2>&1
    $code35 = $LASTEXITCODE
    $watch35.Stop()
    $text35 = (($out35 | ForEach-Object { $_.ToString() }) -join "`n")+"`n"
    [System.IO.File]::WriteAllText($log35,$text35,$utf35)
    $ok35 = $code35 -eq 0 -and $text35 -match $Expected -and $text35 -notmatch '(?im)^(SCRIPT ERROR:|ERROR:|WARNING:|未满足|异常　|四端失败|错　)'
    $results35.Add([ordered]@{case=$Case;status=$(if($ok35){'passed'}else{'failed'});exit=$code35;ms=$watch35.ElapsedMilliseconds;free_gib=[Math]::Round($free35,2);memory_gib=[Math]::Round($mem35,2);log=$Case+'.log';sha256=(Get-FileHash -LiteralPath $log35).Hash.ToLowerInvariant()})
    if (-not $ok35) {
        Write-Output $text35
        throw "$Case 未达到本次核验条件，退出码 $code35"
    }
    Write-Output (($text35.TrimEnd() -split "`n")[-1])
}

$before35 = @(Get-ScopedHashes35)
$version35 = (& $Godot35 --headless --version).Trim()
$consistent35 = $false
try {
    Invoke-LocalCase35 '35_replay' @('--script','res://tests/35_replay.gd','--quit-after','80') '35 重放边界　断言 \d+　错误 0'
    Invoke-LocalCase35 '35_ledger' @('--script','res://tests/35_ledger.gd','--quit-after','80') '35 宴簿　断言 \d+　错误 0'
    Invoke-LocalCase35 '35_loopback' @('--script','res://tests/35_loopback.gd','--quit-after','4200') '35 ENet 回环　断言 \d+　错误 0　四端收到回执 \d+　守恒 true'
    Invoke-LocalCase35 '35_entry' @('--fixed-fps','60','--quit-after','18','--','--guest') '35 主场景就绪　独立访客'
    Invoke-LocalCase35 '35_verify' @('--script','res://tests/verify.gd','--quit-after','8200') '35 主场景回席　断言 \d+　错误 0'
    $after35 = @(Get-ScopedHashes35)
    $consistent35 = (ConvertTo-Json -InputObject $before35 -Depth 8 -Compress) -ceq (ConvertTo-Json -InputObject $after35 -Depth 8 -Compress)
    if (-not $consistent35) {throw '验证期间工程输入发生变化。本次结果保留供核对，不作通过结论。'}
}
finally {
    $summary35 = [ordered]@{owner='35_reunion';scope='主场景、掉线回席与结算';engine=$version35;utc=[System.DateTime]::UtcNow.ToString('o');input_unchanged=$consistent35;tests=$results35;inputs=$before35}
    [System.IO.File]::WriteAllText((Join-Path $evidence35 '35_results.json'),(ConvertTo-Json -InputObject $summary35 -Depth 9)+"`n",$utf35)
    Write-Output ("本轮证据 "+[System.IO.Path]::GetRelativePath($Job35,$evidence35))
}
if ($results35.status -contains 'pending') {throw '有未执行的场景项，未给出完整通过结论。'}
