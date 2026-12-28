param([ValidatePattern('^[a-z0-9_]{1,24}$')][string]$Name)
# 固定版自带的独立回读器。默认只读。指定短名后，所有卷和每一项均核对无误才新建隔离目录。
$ErrorActionPreference = 'Stop'
$base = [IO.DirectoryInfo]::new($PSScriptRoot).Parent
$root = $base.FullName
$utf8 = [Text.UTF8Encoding]::new($false,$true)
function Get-KilnVolumeHash([byte[]]$Block) {
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Block)).ToLowerInvariant()
}
function Test-KilnLocalFile([string]$Rel) {
    if ($Rel -cnotmatch '^(?:project|sources|licenses|proof)/(?:[0-9a-zA-Z_\-\p{IsCJKUnifiedIdeographs}][0-9a-zA-Z_\-.\p{IsCJKUnifiedIdeographs}]*/)*[0-9a-zA-Z_\-\p{IsCJKUnifiedIdeographs}][0-9a-zA-Z_\-.\p{IsCJKUnifiedIdeographs}]*$' -or
         $Rel -match '(?:^|/)(?:con|nul|aux|prn|com[0-9]|lpt[0-9])(?:\.|/|$)|\.(?:/|$)') { throw "分卷路径非法 $Rel" }
    $p = $root
    foreach ($piece in $Rel.Split('/')) {
        $p = Join-Path $p $piece
        if ((Test-Path -LiteralPath $p) -and ([IO.File]::GetAttributes($p) -band [IO.FileAttributes]::ReparsePoint)) { throw "跳过链接并停止 $Rel" }
    }
}
function Test-KilnBlock([byte[]]$Block,$Row) {
    if ($Block.Length -ne $Row.bytes -or (Get-KilnVolumeHash $Block) -cne $Row.sha256) { throw "长度或摘要错误 $($Row.path)" }
}
if ($base.Name -cne 'R5.19.1' -or $base.Parent.Name -cne 'handoff' -or $base.Parent.Parent.Name -cne '19_emberkiln') {
    throw '请从本组 handoff/R5.19.1/sources 运行回读器'
}
foreach ($dir in @($base,$base.Parent,$base.Parent.Parent)) {
    if ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) {throw '交件上级目录含链接'}
}
$indexPath = 'sources/19_parts/19_index.json'
Test-KilnLocalFile $indexPath
$indexBytes = [IO.File]::ReadAllBytes((Join-Path $root $indexPath))
$index = $utf8.GetString($indexBytes) | ConvertFrom-Json
if ($index.version -cne $base.Name -or $index.owner -cne '19_emberkiln' -or $index.contract -cne 'GT-D1.0' -or $index.format -cne 'raw-concat-v1') {throw '分卷索引版本错误'}
$readyPath = Join-Path $root 'ready.json'
$catalog = @{}
if ([IO.File]::Exists($readyPath)) {
    if ([IO.File]::GetAttributes($readyPath) -band [IO.FileAttributes]::ReparsePoint) {throw '清单是链接'}
    $ready = [IO.File]::ReadAllText($readyPath,$utf8) | ConvertFrom-Json
    if ($ready.owner -cne $index.owner -or $ready.contract -cne $index.contract -or $ready.version -cne $index.version -or
            $ready.entry -cne 'res://districts/glass_deep/19_emberkiln/module.tscn' -or $null -eq $ready.depends_on -or $ready.depends_on.Count) {throw '交件身份不符'}
    foreach ($row in $ready.files) {
        Test-KilnLocalFile $row.path
        if ($catalog.ContainsKey($row.path)) {throw "清单重复 $($row.path)"}
        $catalog[$row.path]=$row
        if (!$Name) { Test-KilnBlock ([IO.File]::ReadAllBytes((Join-Path $root $row.path))) $row }
    }
    if (!$catalog.ContainsKey($indexPath)) {throw '清单漏记索引'}
    Test-KilnBlock $indexBytes $catalog[$indexPath]
    if (!$Name) {
        $count = 0
        foreach ($node in (Get-ChildItem -LiteralPath $root -Force -Recurse)) {
            if ($node.Attributes -band [IO.FileAttributes]::ReparsePoint) {throw '版本内含链接'}
            $rel = [IO.Path]::GetRelativePath($root,$node.FullName).Replace('\','/')
            if ($rel -match '(^|/)\.(godot|19_local|git)(/|$)|^scratch(/|$)') {throw "版本内含缓存 $rel"}
            if ($node.PSIsContainer -or $rel -ceq 'ready.json') {continue}
            if (!$catalog.ContainsKey($rel) -or $catalog[$rel].path -cne $rel) { throw "清单漏项 $rel" }
            $count++
        }
        if ($count -ne $catalog.Count) {throw '清单与实际文件数不同'}
        Write-Output "清单双向核对 $count 项，ready.json 自身不计"
    }
} else {
    Write-Output '独立分卷回读，未核对最终清单'
}
$payload = [IO.MemoryStream]::new()
$i = 0
foreach ($part in $index.parts) {
    $i++
    $rel = 'sources/19_parts/19_{0:D3}.part' -f $i
    if ($part.path -cne $rel -or $part.offset -ne $payload.Length) {throw "分卷次序或偏移错误 $i"}
    Test-KilnLocalFile $rel
    $data = [IO.File]::ReadAllBytes((Join-Path $root $rel))
    Test-KilnBlock $data $part
    if ($catalog.Count) {
        if (!$catalog.ContainsKey($rel)) { throw "清单没有分卷 $rel" }
        Test-KilnBlock $data $catalog[$rel]
    }
    $payload.Write($data,0,$data.Length)
}
$bytes = $payload.ToArray()
$payload.Dispose()
Test-KilnBlock $bytes $index.payload
$position = 0
$body = @{}
foreach ($row in $index.files) {
    $rel = $row.path
    Test-KilnLocalFile $rel
    if ($body.ContainsKey($rel) -or $rel.StartsWith('sources/19_parts/') -or $row.offset -ne $position -or $row.bytes -le 0 -or $position+$row.bytes -gt $bytes.Length) {throw "分卷文件边界错误 $rel"}
    $data = [byte[]]::new($row.bytes)
    [array]::Copy($bytes,[int]$position,$data,0,[int]$row.bytes)
    Test-KilnBlock $data $row
    if ($catalog.Count) {
        if (!$catalog.ContainsKey($rel)) {throw "清单缺分卷原件 $rel"}
        Test-KilnBlock $data $catalog[$rel]
    }
    if (!$Name) { Test-KilnBlock ([IO.File]::ReadAllBytes((Join-Path $root $rel))) $row }
    $body[$rel] = $data
    $position += $row.bytes
}
if ($position -ne $bytes.Length -or !$body.ContainsKey('project/project.godot') -or !$body.ContainsKey('project/districts/glass_deep/19_emberkiln/module.tscn')) {throw '卷末不齐或入口缺失'}
Write-Output "按卷回读 $i 卷，$($body.Count) 个原件，$position 字节，SHA-256 $($index.payload.sha256)"
if ($Name) {
    $job = $base.Parent.Parent.FullName
    $scratch = Join-Path $job 'scratch'
    if ((Test-Path -LiteralPath $scratch) -and ([IO.File]::GetAttributes($scratch) -band [IO.FileAttributes]::ReparsePoint)) {throw '临时根为链接'}
    $out = [IO.Path]::GetFullPath((Join-Path $scratch "19_recheck_$Name"))
    if ([IO.Path]::GetDirectoryName($out) -cne $scratch -or (Test-Path -LiteralPath $out)) {throw '仅允许使用本组尚不存在的复测目录'}
    [void][IO.Directory]::CreateDirectory($out)
    foreach ($row in $index.files) {
        $dest = Join-Path $out $row.path
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
        $f = [IO.File]::Open($dest,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try { $f.Write($body[$row.path],0,$row.bytes) } finally { $f.Dispose() }
        Test-KilnBlock ([IO.File]::ReadAllBytes($dest)) $row
    }
    Write-Output "空目录还原并回读完成 scratch/19_recheck_$Name/"
}
Write-Output '19_RESTORE_OK'
