# 任务书两条无窗口命令。只在全新本组试玩副本运行，先对照正式送测输入。
param([switch]$Record)
. (Join-Path $PSScriptRoot '40_env.ps1')
if ($Record -and [IO.File]::Exists((Join-Path $Root40 'ready.json'))) { throw '固定版禁止回写复测记录' }
$stage40 = New-BlueclothTestCopy
$program40 = Get-BlueclothPortableGodot
$manifest40 = @(Get-Content -LiteralPath (Join-Path $Root40 'proof\40_tested_files.json') -Encoding UTF8 -Raw | ConvertFrom-Json)
$input40 = @(Get-ChildItem -LiteralPath (Join-Path $stage40 'project') -File -Recurse -Force)
if ($manifest40.Count -ne $input40.Count) { throw '独立复跑的工程文件数量与送测时不同' }
$total40 = [int64]0
foreach ($file in $input40) {
    $name40 = $file.FullName.Substring($stage40.Length+1).Replace('\','/')
    $row40 = @($manifest40 | Where-Object { $_.path -ceq $name40 })
    if ($row40.Count -ne 1 -or $row40[0].bytes -ne $file.Length -or
        $row40[0].sha256 -ne (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash) {
        throw "独立复跑时输入不一致 $name40"
    }
    if ($file.Extension -eq '.wav') { $total40 += $file.Length }
    if ($file.Extension -notin @('.wav','.tscn','.gd','.gdshader','.godot','.res')) { throw "出现不在轻量范围的输入 $name40" }
}
if (@($input40 | Where-Object Extension -eq '.wav').Count -ne 11 -or $total40 -gt 2100000) { throw '仅复测本组十一段小型声音' }
Write-Host ('40 原命令复测根 ' + $stage40.Substring($Owner40.Length+1))
Push-Location -LiteralPath $stage40
try {
    if (Test-Path -LiteralPath '.\project\.godot') { throw '复跑前工程已有缓存' }
    $import40 = @(& $program40 --headless --path project --import 2>&1 | ForEach-Object { ([string]$_).Replace($stage40,'.') -replace '\x1B\[[0-?]*[ -/]*[@-~]','' })
    $code40 = $LASTEXITCODE
    $samples40 = @(Get-ChildItem -LiteralPath '.\project\.godot\imported' -File -Filter '*.sample' -ErrorAction SilentlyContinue)
    $import40 += "40 原命令导入返回 $code40，生成 $($samples40.Count) 份声音资源"
    [IO.File]::WriteAllLines((Join-Path $stage40 'proof\logs\40_direct_import.log'),[string[]]$import40,[Text.UTF8Encoding]::new($false))
    $import40 | ForEach-Object { Write-Host $_ }
    $bad40 = 'SCRIPT ERROR:|^ERROR:|^WARNING:|^SHADER ERROR:|^FATAL:'
    if ($code40 -ne 0 -or $samples40.Count -ne 11 -or ($import40 -match $bad40)) { throw '原命令导入失败' }
    $verify40 = @(& $program40 --headless --path project --script res://tests/verify.gd 2>&1 | ForEach-Object { ([string]$_).Replace($stage40,'.') -replace '\x1B\[[0-?]*[ -/]*[@-~]','' })
    $code40 = $LASTEXITCODE
    $verify40 += "40 原命令独立复验退出 $code40，初始送测项目对照 $($input40.Count) 份"
    [IO.File]::WriteAllLines((Join-Path $stage40 'proof\logs\40_direct_verify.log'),[string[]]$verify40,[Text.UTF8Encoding]::new($false))
    $verify40 | ForEach-Object { Write-Host $_ }
    if ($code40 -ne 0 -or ($verify40 -match $bad40) -or $verify40 -notcontains '40_BLUECLOTH_VERIFY_OK' -or $verify40 -notcontains '40 验收缺陷 []') { throw '原命令复验失败' }
    if ($Record) {
        foreach ($name40 in @('40_direct_import.log','40_direct_verify.log')) {
            $relative40 = 'proof\logs\'+$name40
            [IO.File]::Copy((Join-Path $stage40 $relative40),(Join-Path $Root40 $relative40),$true)
        }
    }
} finally {
    Pop-Location
}
