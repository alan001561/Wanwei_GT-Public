param(
    [switch]$SelfTest,
    [switch]$CheckUnsealed
)
# 只读，使用 PowerShell 7。在四个目录内逐卷复读，保持文件原字节，不展开到磁盘。
$ErrorActionPreference='Stop'
$base=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$dirs=@('project','sources','licenses','proof')
$indexFile='proof/24_volumes.json'
$reportFile='proof/24_reassembly.log'
$topFile='ready.json'
$utf8=[Text.UTF8Encoding]::new($false,$true)

function Get-FanwoodHash([byte[]]$Buffer) {
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Buffer)).ToLowerInvariant()
}
function Assert-FanwoodItem([string]$Name) {
    if ($Name -cnotmatch '^(project|sources|licenses|proof)/[a-zA-Z0-9_./-]+$' -or
        $Name -match '(?:^|/)\.|//|/$|[.](?:/|$)' -or $Name.Contains('\')) {
        throw "非法或非交件相对路径 $Name"
    }
}
function Test-FanwoodReadback([object[]]$Volumes,[hashtable]$Catalogue,[string]$Fault='') {
    if ($Volumes.Count -ne $dirs.Count) { throw '分卷数不符' }
    $found=@{}
    $all=[Security.Cryptography.IncrementalHash]::CreateHash([Security.Cryptography.HashAlgorithmName]::SHA256)
    $sum=0L
    $messages=[Collections.Generic.List[string]]::new()
    try {
        for ($i=0;$i -lt $dirs.Count;$i++) {
            $v=$Volumes[$i]
            if ($v.folder -cne $dirs[$i] -or !$v.files.Count -or $v.bytes -le 0 -or $v.bytes -gt 16777216) {
                throw '卷名、次序或容量不符'
            }
            $mem=[IO.MemoryStream]::new()
            try {
                foreach ($f in $v.files) {
                    $key=[string]$f.path
                    Assert-FanwoodItem $key
                    if (!$key.StartsWith($v.folder+'/',[StringComparison]::Ordinal) -or
                        $found.ContainsKey($key) -or !$Catalogue.ContainsKey($key) -or
                        $Catalogue[$key].path -cne $key) { throw "卷内重名、越卷或缺件 $key" }
                    $found[$key]=$true
                    if ($f.offset -ne $mem.Length -or $f.bytes -ne $Catalogue[$key].bytes -or
                        $f.sha256 -cne $Catalogue[$key].sha256 -or $mem.Length+$f.bytes -gt $v.bytes) {
                        throw "偏移、字节数或摘要不符 $key"
                    }
                    $src=[IO.File]::OpenRead((Join-Path $base $key))
                    try { $src.CopyTo($mem) } finally { $src.Dispose() }
                }
                if ($mem.Length -ne $v.bytes) { throw "分卷长度不符 $($v.folder)" }
                $bytes=$mem.ToArray()
                if ($Fault -eq 'bit' -and $i -eq 0) { $bytes[0]=$bytes[0] -bxor 1 }
                if ((Get-FanwoodHash $bytes) -cne $v.sha256) { throw "分卷摘要不符 $($v.folder)" }
                $all.AppendData($bytes)
                foreach ($f in $v.files) {
                    $copy=[byte[]]::new([int]$f.bytes)
                    [Buffer]::BlockCopy($bytes,[int]$f.offset,$copy,0,$copy.Length)
                    if ((Get-FanwoodHash $copy) -cne $f.sha256) { throw "切回原件摘要不符 $($f.path)" }
                }
                $sum+=$mem.Length
                $messages.Add("卷 $($i+1)  $($v.folder)  $($v.files.Count) 件  $($mem.Length) 字节  $($v.sha256)")
            } finally { $mem.Dispose() }
        }
        if ($found.Count -ne $Catalogue.Count) { throw '分卷缺少文件' }
        $merged=[Convert]::ToHexString($all.GetHashAndReset()).ToLowerInvariant()
        if ($index.bytes -ne $sum -or $index.sha256 -cne $merged) { throw '四卷顺序拼合不符' }
        $messages
        "原件复读  $($found.Count) 件  $sum 字节  四卷拼合 $merged  逐件切回摘要全部相符"
    } finally { $all.Dispose() }
}

$seen=@{}
$payload=@{}
$rootItems=Get-ChildItem -LiteralPath $base -Force
foreach ($item in $rootItems) {
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw '根含链接' }
    if ($item.PSIsContainer -and $item.Name -cin $dirs) { continue }
    if (!$item.PSIsContainer -and $item.Name -ceq $topFile) { continue }
    throw "版本根含额外项目 $($item.Name)"
}
foreach ($folder in $dirs) {
    $pending=[Collections.Generic.Queue[string]]::new()
    $pending.Enqueue((Join-Path $base $folder))
    while ($pending.Count) {
        $dir=$pending.Dequeue()
        foreach ($entry in Get-ChildItem -Force -LiteralPath $dir) {
            $key=[IO.Path]::GetRelativePath($base,$entry.FullName).Replace('\','/')
            Assert-FanwoodItem $key
            if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "卷中含链接 $key" }
            if ($entry.PSIsContainer) { $pending.Enqueue($entry.FullName); continue }
            if ($seen.ContainsKey($key) -or $entry.Length -le 0 -or $entry.Length -gt 16777216) {
                throw "重复、空文件或异常尺寸 $key"
            }
            $hash=(Get-FileHash -LiteralPath $entry.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
            $seen[$key]=@{path=$key; bytes=$entry.Length; sha256=$hash}
            if ($key -cnotin $indexFile,$reportFile) { $payload[$key]=$seen[$key] }
        }
    }
}
if (!$seen.ContainsKey($indexFile)) { throw '缺少分卷索引' }
$index=[IO.File]::ReadAllText((Join-Path $base $indexFile),$utf8) | ConvertFrom-Json
if ($index.version -cne '1.0.0' -or $index.owner -cne '24_fanwood') { throw '分卷版本或作者不符' }
$isReady=Test-Path -LiteralPath (Join-Path $base $topFile) -PathType Leaf
if (!$isReady -and !$CheckUnsealed) { throw '缺少 ready.json，不能认定为固定版' }
if ($isReady) {
    $manifest=[IO.File]::ReadAllText((Join-Path $base $topFile),$utf8) | ConvertFrom-Json
    if ($manifest.contract -cne 'GT-D1.0' -or $manifest.version -cne $index.version -or
        $manifest.owner -cne $index.owner -or $manifest.entry -cne 'res://districts/glass_deep/24_fanwood/module.tscn' -or
        $manifest.depends_on -isnot [array] -or $manifest.depends_on.Count -ne 0 -or
        !$manifest.tests.Count -or !$manifest.pending.Count -or !$seen.ContainsKey($reportFile)) { throw '固定版契约不符' }
    $declared=@{}
    $count=0L
    foreach ($f in $manifest.files) {
        $key=[string]$f.path
        Assert-FanwoodItem $key
        if ($declared.ContainsKey($key) -or !$seen.ContainsKey($key) -or $seen[$key].path -cne $key -or
            $seen[$key].sha256 -cne $f.sha256 -or $seen[$key].bytes -ne $f.bytes) { throw "清单与实物不符 $key" }
        $declared[$key]=$true
        $count+=$f.bytes
    }
    if ($declared.Count -ne $seen.Count) { throw '实际文件集合与清单不同' }
    foreach ($test in $manifest.tests) {
        if (!$declared.ContainsKey([string]$test.proof)) { throw "缺少验收证据 $($test.proof)" }
    }
    "清单复算  $($declared.Count) 项  $count 字节  所有相对路径与摘要相符  清单自身不计"
}
Test-FanwoodReadback $index.volumes $payload
if ($SelfTest) {
    foreach ($case in '缺末卷','一位翻转','错偏移','越界路径') {
        $v=($index | ConvertTo-Json -Depth 12 | ConvertFrom-Json).volumes
        $fault=''
        switch ($case) {
            '缺末卷' { $v=$v[0..2]; $expected='分卷数不符' }
            '一位翻转' { $fault='bit'; $expected='分卷摘要不符' }
            '错偏移' { $v[0].files[0].offset=1; $expected='偏移、字节数或摘要不符' }
            '越界路径' { $v[0].files[0].path='project/../outside'; $expected='非法或非交件相对路径' }
        }
        $rejected=$false
        try { Test-FanwoodReadback $v $payload $fault | Out-Null }
        catch {
            if (!$_.Exception.Message.StartsWith($expected)) { throw }
            $rejected=$true
            "拒绝内存反例  $case  $expected"
        }
        if (!$rejected) { throw "反例未被拦下 $case" }
    }
}
if ($isReady) { '24_fanwood 固定版核验通过' } else { '24_fanwood 封版前四卷回读通过，索引与回读日志另列入最终清单。' }
