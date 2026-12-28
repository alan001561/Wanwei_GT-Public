#requires -Version 7.3
param(
    [switch] $Prepare,
    [string] $Recover = '',
    [switch] $AsData
)
# 大库和地景索引直接用原始文件作实体卷。其余源文、证据按字节顺序分卷，不压缩。
# 默认只读。在内存里逐段回读并拆还原件。-Recover 只向调用者返回单个字节数组。
$ErrorActionPreference='Stop'
$version='R5.23.1'
$work=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$sealed=Test-Path -LiteralPath (Join-Path $work 'ready.json')
$base=if ($sealed) {$work} else {Join-Path $work "handoff/$version"}
if (!(Test-Path -LiteralPath $base -PathType Container)) {throw '固定版本目录不存在'}
$indexPath=Join-Path $base 'proof/23_volumes.json'
$reportPath=Join-Path $base 'proof/23_readback.json'
$direct=@('project/districts/glass_deep/23_hearth/23_hearth.meshbin',
          'project/districts/glass_deep/23_hearth/23_hearth.mix23',
          'project/districts/glass_deep/23_hearth/23_hearth.atlas23')
$memberLimit=256KB
$sliceSize=1MB

function Resolve-HearthMember([string]$relative) {
    if ($relative -cnotmatch '^(project|sources|licenses|proof)/([a-zA-Z0-9_][a-zA-Z0-9_.-]*/)*[a-zA-Z0-9_][a-zA-Z0-9_.-]*$' -or
        $relative -match '(\.save23|\.index23|\.next|\.engine\.log|\.uid|\.import)$') {throw "卷内路径无效 $relative"}
    $full=$base
    foreach ($part in $relative.Split('/')) {
        $full=Join-Path $full $part
        if ((Test-Path -LiteralPath $full) -and ((Get-Item -LiteralPath $full -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "拒绝跟随重解析点 $relative"
        }
    }
    return $full
}

function Get-HearthBlockHash([byte[]]$buffer,[int]$offset,[int]$size) {
    $part=[IO.MemoryStream]::new($buffer,$offset,$size,$false)
    try { [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($part)).ToLowerInvariant() }
    finally { $part.Dispose() }
}

function Write-HearthNewFile([string]$path,[byte[]]$content) {
    $file=[IO.File]::Open($path,'CreateNew','Write','None')
    try {$file.Write($content,0,$content.Length)} finally {$file.Dispose()}
}

function New-HearthVolume([int]$number,[array]$members,[bool]$standalone) {
    $id='23_{0:d2}' -f $number
    $source=if ($standalone) {$members[0].path} else {"proof/volumes/$id.vol23"}
    $length=0
    foreach ($m in $members) {$m.offset=$length; $length+=$m.bytes}
    if ((!$standalone -and $length -gt $memberLimit) -or !$length) {throw "小卷超长或空卷 $id"}
    $raw=[byte[]]::new($length)
    foreach ($m in $members) {
        $file=[IO.File]::Open((Resolve-HearthMember $m.path),'Open','Read','Read')
        try {
            if ($file.Length -ne $m.bytes) {throw "原件长度发生变化 $($m.path)"}
            $file.ReadExactly($raw,$m.offset,$m.bytes)
        } finally { $file.Dispose() }
        $m.sha256=Get-HearthBlockHash $raw $m.offset $m.bytes
    }
    $slices=for ($off=0;$off -lt $length;$off+=$sliceSize) {
        $n=[Math]::Min($sliceSize,$length-$off)
        [ordered]@{offset=$off;bytes=$n;sha256=Get-HearthBlockHash $raw $off $n}
    }
    if (!$standalone) { Write-HearthNewFile (Resolve-HearthMember $source) $raw }
    return [ordered]@{id=$id;source=$source;bytes=$length;sha256=Get-HearthBlockHash $raw 0 $length;slices=@($slices);members=$members}
}

if ($Prepare) {
    if ($sealed -or $Recover -or (Split-Path -Leaf $work) -ne '23_hearth' -or (Test-Path -LiteralPath (Join-Path $base 'ready.json')) -or
        (Test-Path -LiteralPath $indexPath) -or (Test-Path -LiteralPath $reportPath) -or (Test-Path -LiteralPath (Join-Path $base 'proof/volumes'))) {
        throw '现有固定版和分卷不允许覆盖'
    }
    foreach ($prefix in @('handoff',"handoff/$version","handoff/$version/proof")) {
        if ((Get-Item -LiteralPath (Join-Path $work $prefix) -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {throw '目录含重解析点'}
    }
    $members=@{}
    foreach ($f in Get-ChildItem -LiteralPath $base -Recurse -Force -File) {
        $name=[IO.Path]::GetRelativePath($base,$f.FullName).Replace('\','/')
        $null=Resolve-HearthMember $name
        if ($f.Length -lt 1 -or ($name -notin $direct -and $f.Length -gt $memberLimit)) {throw "请核对原件长度 $name"}
        $members[$name]=[ordered]@{path=$name;offset=0;bytes=$f.Length;sha256=''}
    }
    $null=New-Item -Path (Join-Path $base 'proof/volumes') -ItemType Directory
    $volumes=@()
    foreach ($name in $direct) {
        if (!$members.ContainsKey($name)) {throw "原卷缺少 $name"}
        $volumes+=New-HearthVolume ($volumes.Count+1) @($members[$name]) $true
    }
    $batch=@()
    $size=0
    foreach ($name in ($members.Keys | Sort-Object -CaseSensitive)) {
        if ($name -in $direct) {continue}
        $m=$members[$name]
        if ($size+$m.bytes -gt $memberLimit) {
            $volumes+=New-HearthVolume ($volumes.Count+1) $batch $false
            $batch=@()
            $size=0
        }
        $size+=$m.bytes
        $batch+=$m
    }
    if ($batch.Count) { $volumes+=New-HearthVolume ($volumes.Count+1) $batch $false }
    $index=[ordered]@{
        contract='GT-D1.0'; owner='23_hearth'; version=$version; slice_bytes=$sliceSize
        layout='三份原文件各自成卷，后续小卷按 offset 从零顺排，全部为原始字节。只排除卷容器、卷索引、回读报告和 ready.json。'
        total_members=$members.Count; volumes=$volumes
    }
    Write-HearthNewFile $indexPath ([Text.Encoding]::UTF8.GetBytes(($index|ConvertTo-Json -Depth 12)+"`n"))
}

$index=Get-Content -LiteralPath $indexPath -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
if ($index.contract -cne 'GT-D1.0' -or $index.owner -cne '23_hearth' -or $index.version -cne $version -or
    $index.slice_bytes -ne $sliceSize -or $index.volumes.Count -lt 4) {throw '卷索引归属、分段或版本不符'}
$streamHash=[Security.Cryptography.IncrementalHash]::CreateHash([Security.Cryptography.HashAlgorithmName]::SHA256)
$seen=@{}
$count=0
$bytes=0
$chunks=0
$recovered=$null
foreach ($vol in $index.volumes) {
    $id='23_{0:d2}' -f ($count+1)
    $expected=if ($count -lt 3) {$direct[$count]} else {"proof/volumes/$id.vol23"}
    if ($vol.id -cne $id -or $vol.source -cne $expected -or $vol.bytes -le 0 -or $vol.bytes -gt 16MB -or
        ($count -ge 3 -and $vol.bytes -gt $memberLimit)) {throw "卷名、位置或长度不符 $id"}
    $file=[IO.File]::Open((Resolve-HearthMember $expected),'Open','Read','Read')
    try {
        if ($file.Length -ne $vol.bytes) {throw "卷长度不符 $id"}
        $raw=[byte[]]::new($vol.bytes)
        $cursor=0
        foreach ($part in $vol.slices) {
            if ($cursor -ne $part.offset -or $part.bytes -ne [Math]::Min([long]$sliceSize,$file.Length-$cursor) -or $part.bytes -le 0) {
                throw "分段有空洞或重叠 $id $cursor"
            }
            $file.ReadExactly($raw,$cursor,$part.bytes)
            if ((Get-HearthBlockHash $raw $cursor $part.bytes) -cne $part.sha256) {throw "段摘要不符 $id $cursor"}
            $cursor+=$part.bytes
            $chunks++
        }
        if ($cursor -ne $file.Length -or (Get-HearthBlockHash $raw 0 $cursor) -cne $vol.sha256) {throw "未完整重组 $id"}
    } finally { $file.Dispose() }
    $cursor=0
    foreach ($m in $vol.members) {
        $target=Resolve-HearthMember $m.path
        if ($seen.ContainsKey($m.path) -or $cursor -ne $m.offset -or $m.bytes -le 0 -or $cursor+$m.bytes -gt $raw.Length -or
            ($count -lt 3 -and $m.path -cne $expected) -or $m.path -match '^proof/(volumes/|23_(volumes|readback)\.json)') {
            throw "拆还边界不符或重复 $($m.path)"
        }
        $hash=Get-HearthBlockHash $raw $cursor $m.bytes
        if ($hash -cne $m.sha256) {throw "拆还摘要不符 $($m.path)"}
        if (!$Recover) {
            if ((Get-Item -LiteralPath $target).Length -ne $m.bytes -or (Get-FileHash -LiteralPath $target).Hash.ToLowerInvariant() -cne $hash) {
                throw "与独立原件不符 $($m.path)"
            }
        } elseif ($Recover -ceq $m.path) {
            $recovered=[byte[]]::new($m.bytes)
            [Array]::Copy($raw,$cursor,$recovered,0,$m.bytes)
        }
        $streamHash.AppendData($raw,$cursor,$m.bytes)
        $seen[$m.path]=$hash
        $cursor+=$m.bytes
    }
    if ($cursor -ne $raw.Length) {throw "卷尾多余字节 $id"}
    $bytes+=$cursor
    $count++
}
$combined=[Convert]::ToHexString($streamHash.GetHashAndReset()).ToLowerInvariant()
$streamHash.Dispose()
if ($seen.Count -ne $index.total_members) {throw '拆还件数不符'}
$result=[ordered]@{
    contract='GT-D1.0'; owner='23_hearth'; version=$version
    index_sha256=(Get-FileHash -LiteralPath $indexPath).Hash.ToLowerInvariant()
    volumes=$count; slices=$chunks; recovered_files=$seen.Count; recovered_bytes=$bytes; ordered_bytes_sha256=$combined
    method='按卷号和分段偏移顺序回读，在内存中逐件还原并对照实际原件，不产生展开副本。'
}
if ($Prepare) { Write-HearthNewFile $reportPath ([Text.Encoding]::UTF8.GetBytes(($result | ConvertTo-Json -Depth 5)+"`n")) }
$record=Get-Content -LiteralPath $reportPath -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
foreach ($key in $result.Keys) {
    if ($record[$key] -cne $result[$key]) {throw "回读记录不符 $key"}
}
if ($Recover) {
    if ($null -eq $recovered) {throw '找不到指定成员，控制清单不参与递归打包'}
    Write-Output -NoEnumerate $recovered
} elseif ($AsData) {
    [ordered]@{summary=$result;members=$seen}
} else {
    Write-Output "23 分卷回读完成　$count 卷　$chunks 段　$($seen.Count) 件　$bytes 字节　$combined"
}
