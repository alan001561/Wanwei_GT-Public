# PowerShell 7。默认只核验。-Trial 在本组 scratch 新建散件分卷和重组树，原卷与原档不动。
param([switch]$Trial,[switch]$BeforeReady)
$ErrorActionPreference = 'Stop'
$v41 = 'R5.41.2'
$job41 = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$folder41 = $job41
if ((Split-Path $folder41 -Leaf) -eq '41_cedarpiazza' -and (Test-Path -LiteralPath (Join-Path $folder41 "handoff/$v41"))) {
    $folder41 = Join-Path $job41 "handoff/$v41"
}
$anchor41 = [IO.DirectoryInfo]::new($folder41)
if ($anchor41.Name -eq $v41 -and $anchor41.Parent.Name -eq 'handoff' -and $anchor41.Parent.Parent.Name -eq '41_cedarpiazza') {
    $job41 = $anchor41.Parent.Parent.FullName
}
function Get-Cedar41File {
    param([string]$Base,[string]$Name)
    if ($Name -notmatch '^(project|sources|proof|licenses)/[^\\:]+$' -or $Name -match '(^|/)(\.|\.\.|\.godot|\.git|scratch|__pycache__)(/|$)|//') {
        throw "无效相对路径 $Name"
    }
    $candidate = [IO.Path]::GetFullPath((Join-Path $Base $Name))
    if (-not $candidate.StartsWith([IO.Path]::GetFullPath($Base)+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) {
        throw "越过本卷 $Name"
    }
    return $candidate
}
function Test-Cedar41File {
    param([string]$Base,$Item)
    $path = Get-Cedar41File $Base $Item.path
    $target = Get-Item -LiteralPath $path -Force
    if ($target.PSIsContainer -or ($target.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $target.Length -ne $Item.bytes -or
        $Item.sha256 -notmatch '^[a-f0-9]{64}$' -or (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $Item.sha256) {
        throw "文件大小、摘要或类型错误 $($Item.path)"
    }
    return $path
}
function New-Cedar41Link {
    param([string]$Original,[string]$Target)
    if (Test-Path -LiteralPath $Target) {throw "目标已存在，停止重组"}
    [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Target)) | Out-Null
    New-Item -ItemType HardLink -Path $Target -Target $Original -ErrorAction Stop | Out-Null
}
function Read-Cedar41Json {
    param([string]$Path)
    [IO.File]::ReadAllText($Path,[Text.UTF8Encoding]::new($false,$true)) | ConvertFrom-Json -Depth 64 -AsHashtable
}
$fileList41 = @{}
$ready41 = Join-Path $folder41 'ready.json'
if (-not $BeforeReady) {
    $meta41 = Read-Cedar41Json $ready41
    if ($meta41.version -ne $v41 -or $meta41.contract -ne 'GT-D1.1-N' -or $meta41.owner -ne '41_cedarpiazza' -or
        $meta41.entry -ne 'res://districts/glass_deep/41_cedarpiazza/module.tscn' -or $meta41.depends_on.Count -ne 0 -or
        -not $meta41.ContainsKey('depends_on') -or $meta41.tests.Count -ne 13 -or $meta41.pending.Count -eq 0) {throw '固定版头部不符'}
    if (($meta41.tests.name -join ',') -ne 'boot,guest,verify,exit,reopen,streets,recall,pointer,keys,zone,reframe,replay,portable') {throw '固定版自测条目不符'}
    foreach ($test41 in $meta41.tests) {
        $record41=Get-Cedar41File $folder41 $test41.log
        if (-not $test41.passed -or $test41.exit -ne 0 -or $test41.mode -ne 'headless' -or -not [IO.File]::ReadAllText($record41).Contains($test41.marker)) {throw "自测与控制台不符 $($test41.name)"}
    }
    foreach ($row41 in $meta41.files) {
        if ($fileList41.ContainsKey($row41.path)) {throw "清单重复 $($row41.path)"}
        $fileList41[$row41.path]=$row41
        $null=Test-Cedar41File $folder41 $row41
    }
    $disk41 = Get-ChildItem -LiteralPath $folder41 -File -Recurse -Force
    foreach ($file41 in $disk41) {
        $rel41=[IO.Path]::GetRelativePath($folder41,$file41.FullName).Replace('\','/')
        if ($rel41 -ne 'ready.json' -and -not $fileList41.ContainsKey($rel41)) {throw "存在清单外文件 $rel41"}
    }
    if ($disk41.Count -ne $fileList41.Count+1 -or ($disk41|Measure-Object Length -Sum).Sum-(Get-Item -LiteralPath $ready41).Length -ne $meta41.payload_bytes) {throw '清单行数或字节总量不符'}
} elseif (Test-Path -LiteralPath $ready41) {throw '已封版，请进行完整核验'}
$indexDir41 = Join-Path $folder41 'proof/41_parts'
$indices41 = @(Get-ChildItem -LiteralPath $indexDir41 -File -Filter '41_V??.json' | Sort-Object Name)
if ($indices41.Count -ne 6) {throw '要求六个散件卷索引'}
$seen41 = @{}
$status41 = [Collections.Generic.List[object]]::new()
$bytes41 = [long]0
$buffer41 = [byte[]]::new(65536)
if ($Trial) {
    if ((Split-Path $job41 -Leaf) -ne '41_cedarpiazza') {throw '重组演练仅在本组工作根内执行'}
    $home41 = Join-Path $job41 ('scratch/41_parts_'+[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())
    if (Test-Path -LiteralPath $home41) {throw '重组目录已存在，原记录保留'}
    [IO.Directory]::CreateDirectory($home41) | Out-Null
    $rebuilt41 = Join-Path $home41 'rebuilt'
}
foreach ($index41 in $indices41) {
    $part41 = Read-Cedar41Json $index41.FullName
    if ($part41.id -ne $index41.BaseName -or $part41.version -ne $v41 -or $part41.files.Count -lt 1) {throw '散件卷标异常'}
    if (-not $BeforeReady) {
        $expected41=@($meta41.volumes|Where-Object {$_.id -eq $part41.id})
        if ($meta41.volumes.Count -ne 6 -or $expected41.Count -ne 1 -or $expected41[0].sha256 -ne $part41.sha256 -or
            $expected41[0].bytes -ne $part41.bytes -or $expected41[0].index -ne "proof/41_parts/$($part41.id).json") {throw "总清单分卷声明不符 $($part41.id)"}
    }
    $hasher41 = [Security.Cryptography.IncrementalHash]::CreateHash([Security.Cryptography.HashAlgorithmName]::SHA256)
    $size41 = [long]0
    try {
        foreach ($row41 in $part41.files) {
            $rel41=$row41.path
            if ($seen41.ContainsKey($rel41) -or $rel41.StartsWith('proof/41_parts/')) {throw "分卷重复或嵌套 $rel41"}
            if (-not $BeforeReady -and (-not $fileList41.ContainsKey($rel41) -or $row41.sha256 -ne $fileList41[$rel41].sha256 -or $row41.bytes -ne $fileList41[$rel41].bytes)) {throw "卷与总清单不符 $rel41"}
            $seen41[$rel41]=$true
            $source41=Test-Cedar41File $folder41 $row41
            if ($Trial) {
                $volume41=Join-Path $home41 $part41.id
                $partFile41=Get-Cedar41File $volume41 $rel41
                New-Cedar41Link $source41 $partFile41
                $source41=Test-Cedar41File $volume41 $row41
                New-Cedar41Link $source41 (Get-Cedar41File $rebuilt41 $rel41)
                $source41=Test-Cedar41File $rebuilt41 $row41
            }
            $stream41=[IO.File]::OpenRead($source41)
            try {
                while (($n41=$stream41.Read($buffer41,0,$buffer41.Length)) -gt 0) {
                    $hasher41.AppendData($buffer41,0,$n41)
                    $size41 += $n41
                }
            } finally { $stream41.Dispose() }
        }
        $sha41=[Convert]::ToHexString($hasher41.GetHashAndReset()).ToLowerInvariant()
    } finally { $hasher41.Dispose() }
    if ($size41 -ne $part41.bytes -or $sha41 -ne $part41.sha256) {throw "整卷回读不符 $($part41.id)"}
    $bytes41+=$size41
    $status41.Add([ordered]@{id=$part41.id;files=$part41.files.Count;bytes=$size41;sha256=$sha41})
    Write-Output "$($part41.id) $($part41.files.Count) 件  $size41 字节  整卷核对通过"
}
$payload41 = @(Get-ChildItem -LiteralPath $folder41 -Recurse -Force -File | Where-Object {
    $rel41=[IO.Path]::GetRelativePath($folder41,$_.FullName).Replace('\','/')
    $rel41 -ne 'ready.json' -and -not $rel41.StartsWith('proof/41_parts/')
})
if ($seen41.Count -ne $payload41.Count) {throw '有内容未归卷'}
if ($Trial) {
    foreach ($index41 in (Get-ChildItem -LiteralPath $indexDir41 -File)) {
        $relative41='proof/41_parts/'+$index41.Name
        New-Cedar41Link $index41.FullName (Get-Cedar41File $rebuilt41 $relative41)
    }
    if (-not $BeforeReady) {
        foreach ($row41 in $fileList41.Values) {$null=Test-Cedar41File $rebuilt41 $row41}
        [IO.File]::Copy($ready41,(Join-Path $rebuilt41 'ready.json'),$false)
        if ((Get-FileHash -LiteralPath $ready41).Hash -ne (Get-FileHash -LiteralPath (Join-Path $rebuilt41 'ready.json')).Hash) {throw '清单重组失败'}
    }
    $report41=[ordered]@{version=$v41;format='六个目录卷，硬链接分装并逐件回读到新树';count=$seen41.Count;bytes=$bytes41;before_ready=[bool]$BeforeReady;volumes=$status41.ToArray()}
    $statPath41=Join-Path $home41 '41_复原核验.json'
    [IO.File]::WriteAllText($statPath41,($report41 | ConvertTo-Json -Depth 7)+"`n",[Text.UTF8Encoding]::new($false))
    Write-Output ('重组核验报告 '+[IO.Path]::GetRelativePath($job41,$statPath41).Replace('\','/'))
}
Write-Output "41_RECEIPT_OK  散件 $($seen41.Count) 份，$bytes41 字节。总清单 $($fileList41.Count) 份。"
