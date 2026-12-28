# 本组只读复核。先读已有入口审计，再核归灯专项和它实际留下的两册。
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$work = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$utf8 = [Text.UTF8Encoding]::new($false,$true)
$base = & (Join-Path $PSScriptRoot '19_entry_audit.ps1')
if ($base[-1] -ne '异常总数 0') { $base; throw '原入口审计失败' }
$base[0..($base.Length-2)]
$proof = Join-Path $work 'proof/19_lamp.log'
$stamp = (Get-Item -LiteralPath $proof).LastWriteTimeUtc
$log = [IO.File]::ReadAllText($proof,$utf8)
if ($log -match '(?m)^(SCRIPT ERROR|ERROR|未通过)' -or
    $log -notmatch '(?m)^归灯近景 · 核验 [1-9]\d* 项 · 失败 0 · \[\]\s*$' -or
    $log -notmatch '(?m)^19_LAMP_OK\s*$') { throw '归灯专项没有正常结束' }
$dir = 'project/districts/glass_deep/19_emberkiln'
$list = @(
    "$dir/19_home_lamp.gd","$dir/19_module.gd","$dir/19_batch.gd","$dir/19_plan.gd",
    "$dir/19_joinery.gd","$dir/19_pottery.gd","$dir/19_materials.gd","$dir/19_mesh.gd",
    "$dir/19_surface.gdshader",'project/tests/19_lamp.gd','project/tests/19_lamp_v1/19_fire_1.json',
    'sources/19_归灯近景提示词.md','sources/19_lamp_audit.ps1','proof/19_before_lamp_verify.log',
    'proof/19_lamp_before.log','proof/19_lamp_frame_failure.log','proof/19_lamp_test_parse.log',
    'proof/19_lamp.log','R5_HANDOFF.md'
)
$sample = Join-Path $work 'project/tests/19_lamp_v1/19_fire_1.json'
if ((Get-FileHash -LiteralPath $sample -Algorithm SHA256).Hash -ne 'a0022741e3ca056e02e4a24d94bbf10c18aa14ca1f1e643915029d1734ccacad') {
    throw '第一版隔离册样本发生变化'
}
$old = [IO.File]::ReadAllText((Join-Path $work 'proof/19_entry_audit.log'),$utf8)
if (!$old.Contains((Get-FileHash -LiteralPath (Join-Path $work 'proof/19_before_lamp_verify.log') -Algorithm SHA256).Hash.ToLowerInvariant())) {
    throw '上一版入口证据摘要不符'
}
foreach ($relative in @('project/19_demo/19_demo.gd','project/19_demo/19_panel.gd','project/tests/verify.gd') + $list) {
    $path = Join-Path $work $relative
    if ($relative.StartsWith('project/') -and (Get-Item -LiteralPath $path).LastWriteTimeUtc -gt $stamp) {
        throw "专项日志早于源码或样本 $relative"
    }
    if ($relative.EndsWith('.gd') -or $relative.EndsWith('.md')) { [void][IO.File]::ReadAllText($path,$utf8) }
}
if ($log -notmatch '最终读档 · 第 (\d+) 册，res://\.19_local/proof/(19_entry_\d+)/') { throw '未定位归灯隔离册' }
$generation = [int]$Matches[1]
$folder = "project/.19_local/proof/$($Matches[2])"
foreach ($n in @(($generation-1),$generation)) {
    $rel = "$folder/19_fire_$($n % 2).json"
    $record = [IO.File]::ReadAllText((Join-Path $work $rel),$utf8) | ConvertFrom-Json
    if ([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($utf8.GetBytes($record.data))) -ne $record.sha256) {
        throw "测试册摘要错误 $rel"
    }
    $book = $record.data | ConvertFrom-Json
    $s = $book.state
    $served = if ($n -eq $generation) { 2 } else { 1 }
    $last = if ($n -eq $generation) { 4 } else { 3 }
    if ($book.n -ne $n -or $s.schema -ne 1 -or $s.owner -ne '19_emberkiln' -or $s.phase -ne 0 -or
        $s.seen -ne 2064 -or $s.last -ne $last -or $s.issued -ne $served -or $s.served -ne $served -or
        $s.shelf.Count -ne 24 -or ($s.shelf | Measure-Object -Sum).Sum -ne $served -or $s.shelf[$last] -ne 1) {
        throw "归灯测试册回读不符 $rel"
    }
    "第 $n 册回读 · 原版本 $($s.schema)，记忆 $($s.seen)，已领 $($s.issued)，落席 $($s.served)，末件 $($s.last)"
    $list += $rel
}
"归灯近景摘要 · 相对路径 | 字节 | SHA-256"
foreach ($rel in $list) {
    $file = Get-Item -LiteralPath (Join-Path $work $rel)
    "$rel | $($file.Length) | $((Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant())"
}
"异常总数 0"
