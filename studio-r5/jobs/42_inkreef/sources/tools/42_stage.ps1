# 从工作根串行核验待交的工程。只读待交 project，证据写回本组工作根。
. (Join-Path $PSScriptRoot '42_env.ps1')
if ((Split-Path -Leaf $Work42) -ne '42_inkreef' -or (Test-Path -LiteralPath 'ready.json')) { throw '仅用于本组封版前验证' }
$ver42=(& node -e "process.stdout.write(require('./sources/tools/42_freeze.cjs').version)")
if ($LASTEXITCODE -ne 0 -or $ver42 -ne 'GT-D1.1-N-42-r5.1') { throw '版本不一致' }
$project42="handoff/$ver42/project"
$output42=Join-Path $Work42 'proof/42_final'
if ((Test-Path -LiteralPath "handoff/$ver42/ready.json") -or (Test-Path -LiteralPath (Join-Path $output42 '42_stage.json'))) {throw '已有本版验证或清单，不覆盖'}
& node .\sources\tools\42_freeze.cjs --prepare42
if ($LASTEXITCODE -ne 0) {throw '制件核对未完成'}
$engine42=(& $Godot42 --version|Out-String).Trim()
$list42=@()
function Invoke-InkreefStage {
    param([string]$name42,[string[]]$flags42,[string]$pattern42)
    $target42=Join-Path $output42 ($name42+'.txt')
    if (Test-Path -LiteralPath $target42) {throw "保留 $name42 的原证据"}
    $parts42=@('--headless','--path',$project42,'--fixed-fps','60')+$flags42
    $lines42=@(& $Godot42 @parts42 2>&1 | ForEach-Object {$_.ToString()})
    $code42=$LASTEXITCODE
    $fault42=@($lines42 | Where-Object { $_ -match 'ERROR:|WARNING:|^失败|^行走中止|FATAL:' })
    if ($code42 -ne 0 -or $fault42.Count -ne 0 -or @($lines42 | Where-Object { $_ -match $pattern42 }).Count -ne 1) {
        $fault42 | Select-Object -First 4 | ForEach-Object { Write-Host $_ }
        throw "待交件入口 $name42 未通过"
    }
    $lines42 | Set-Content -LiteralPath $target42 -Encoding utf8
    Write-Host "$name42 验证通过"
    return [ordered]@{test=$name42;command='godot '+($parts42 -join ' ');code=$code42;complete=$true;diagnostics=$fault42.Count;proof=$name42+'.txt';sha256=(Get-FileHash -LiteralPath $target42 -Algorithm SHA256).Hash.ToLowerInvariant()}
}
$list42+=Invoke-InkreefStage -name42 '42_stage_module' -flags42 @('--scene','res://districts/glass_deep/42_inkreef/module.tscn','--quit-after','6') -pattern42 '^Godot Engine v'
$list42+=Invoke-InkreefStage -name42 '42_stage_guest' -flags42 @('--quit-after','18','--','--guest') -pattern42 '^Godot Engine v'
$list42+=Invoke-InkreefStage -name42 '42_stage_assets' -flags42 @('--script','res://tests/42_assets.gd','--quit-after','250') -pattern42 '^异常 \[\]'
$list42+=Invoke-InkreefStage -name42 '42_stage_life' -flags42 @('--script','res://tests/42_local.gd','--quit-after','20000') -pattern42 '^42 庭访汇总　.*"errors":\[\]'
$files42=(& node -e "const f=require('./sources/tools/42_freeze.cjs'),r=require('node:path').resolve('handoff',f.version);console.log(JSON.stringify(f.paths(r,['project']).map(k=>f.inspectFile(r,k))))" | ConvertFrom-Json)
if ($LASTEXITCODE -ne 0 -or $files42.Count -lt 30) {throw '待交工程回读不完整'}
[ordered]@{owner='42_inkreef';version=$ver42;engine=$engine42;utc=[DateTime]::UtcNow.ToString('o');tests=$list42;project_files=$files42} | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $output42 '42_stage.json') -Encoding utf8
