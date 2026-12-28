#requires -Version 7.2
param([ValidateSet('Preview','Build','Check','Readback')][string]$Mode='Check')
$ErrorActionPreference = 'Stop'
$Version16 = 'R5.16.1'
$Owner16 = '16_cloudwell'
$Source16 = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$Job16 = $Source16
if ((Split-Path $Source16 -Leaf) -eq $Version16 -and (Split-Path (Split-Path $Source16 -Parent) -Leaf) -eq 'handoff') {
    $Job16 = Split-Path (Split-Path $Source16 -Parent) -Parent
}
if ((Split-Path $Job16 -Leaf) -ne $Owner16) {throw '只可在第 16 组工作根或其固定交件中核验'}
$Release16 = Join-Path $Job16 "handoff/$Version16"
$Entry16 = 'res://districts/glass_deep/16_cloudwell/module.tscn'
$Encoding16 = [System.Text.UTF8Encoding]::new($false,$true)
$Prefix16 = "project/districts/glass_deep/$Owner16"
$Volume16 = 'proof/volumes/'
$Manifest16 = 'proof/volumes/16_parts.json'
$Cases16 = [ordered]@{
    guest='试玩入口就绪.*主相机 true'
    live='经过 .*"finish".*失败 0'
    route='经过 .*"finish".*失败 0'
    fresh='经过 .*"harvest".*失败 0'
    resume='经过 .*"finish".*失败 0'
    reopen='第三次进入.*留茬 true'
    recovery='重试回读.*失败 0'
    input='输入事件 .*失败 0'
    map='路图逻辑布局.*失败 0'
    walk='不修水的回环.*失败 0'
    distance='长路检查 .*失败 0'
    camera='镜头几何.*失败 0'
    views='机位记录 22，真绘 0.*失败 0'
    verify='总校验 .*失败 0'
    water='水序与读写.*失败 0'
    audio='无窗口虚拟音频驱动.*失败 0'
    probe='700 个表面，未登记 0'
    geometry='桥面 0.0 · 桥下 -9.0'
    module='^Godot Engine v4\.8\.stable'
}

function Get-Scoped16Path([string]$Parent,[string]$Relative) {
    if ($Relative -notmatch '^[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)*$' -or $Relative -match '(^|/)\.{1,2}($|/)') {
        throw "非法相对路径 $Relative"
    }
    $path = [System.IO.Path]::GetFullPath((Join-Path $Parent $Relative))
    if (!$path.StartsWith($Job16 + [System.IO.Path]::DirectorySeparatorChar,[System.StringComparison]::OrdinalIgnoreCase)) {
        throw '路径超出本组'
    }
    $cursor = $path
    while ($cursor -ne $Job16) {
        if ((Test-Path -LiteralPath $cursor) -and ((Get-Item -LiteralPath $cursor -Force).Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            throw "不收录重定向路径 $Relative"
        }
        $cursor = Split-Path -Parent $cursor
    }
    return $path
}
function Get-Digest16([byte[]]$Content) {
    return [System.Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData($Content)).ToLowerInvariant()
}
function Get-Record16([string]$Relative,[byte[]]$Content) {
    return [ordered]@{path=$Relative; bytes=$Content.LongLength; sha256=(Get-Digest16 $Content)}
}
function Write-Fresh16File([string]$Parent,[string]$Relative,[byte[]]$Bytes) {
    $path=Get-Scoped16Path $Parent $Relative
    [void][System.IO.Directory]::CreateDirectory((Split-Path -Parent $path))
    $stream=[System.IO.File]::Open($path,[System.IO.FileMode]::CreateNew,[System.IO.FileAccess]::Write)
    try { $stream.Write($Bytes,0,$Bytes.Length) } finally { $stream.Dispose() }
}
function Write-Fresh16Json([string]$Parent,[string]$Relative,$Data) {
    $bytes=$Encoding16.GetBytes((ConvertTo-Json -InputObject $Data -Depth 14)+"`n")
    Write-Fresh16File $Parent $Relative $bytes
}
function Assert-Bytes16([byte[]]$Bytes,$Record) {
    if ($Bytes.LongLength -ne $Record.bytes -or (Get-Digest16 $Bytes) -cne $Record.sha256) {
        throw "长度或摘要不符 $($Record.path)"
    }
}
function Get-Test16Results([string]$Parent) {
    foreach ($case in $Cases16.Keys) {
        $evidence="proof/headless/16_$case.txt"
        $log=[System.IO.File]::ReadAllText((Get-Scoped16Path $Parent $evidence),$Encoding16)
        if ($log -notmatch $Cases16[$case] -or $log -match 'ERROR:|WARNING:|失败 [1-9]|未过 ·|异常 ·' -or $log -notmatch 'Godot Engine v4\.8\.stable\.official\.6b1d9928d') {
            throw "检查原始记录 $evidence"
        }
        [ordered]@{task=$case; result='pass'; scope='headless'; evidence=$evidence; run="& '.\sources\16_headless.ps1' -Task $case"}
    }
}
function Get-Input16Files {
    $specs=[ordered]@{
        'project'='^project\.godot$'
        'project/demo'='^16_[a-z_]+\.(gd|tscn)$'
        'project/tests'='^(verify|16_[a-z_]+)\.gd$'
        $Prefix16='^(module\.tscn|16_[a-z_]+\.(gd|gdshader))$'
        "$Prefix16/audio"='^16_[a-z0-9_]+\.res$'
        "$Prefix16/models"='^16_[A-Za-z0-9_]+\.res$'
        'licenses'='^16_(inventory\.json|provenance\.md)$'
        'sources'='^16_[a-z_]+\.(ps1|md|mjs)$'
        'proof/headless'='^16_[a-z_]+\.txt$'
        'proof/structure'='^16_(audio|meshes|views)\.json$'
    }
    $list=[ordered]@{}
    foreach ($dir in $specs.Keys) {
        foreach ($f in (Get-ChildItem -LiteralPath (Get-Scoped16Path $Source16 $dir) -File | Sort-Object Name)) {
            if ($f.Name -notmatch $specs[$dir]) {continue}
            $relative=$dir+'/'+$f.Name
            $list[$relative]=Get-Scoped16Path $Source16 $relative
        }
    }
    foreach ($file in @('R5_START.md','R5_IMPROVEMENT.md','R5_HANDOFF.md')) {
        $list["sources/$file"]=Get-Scoped16Path $Source16 $file
    }
    foreach ($path in $list.Keys) {
        $file=$list[$path]
        if (!(Test-Path -LiteralPath $file -PathType Leaf)) {throw "缺文件 $path"}
        if ($path -notlike '*.res') {
            $content=[System.IO.File]::ReadAllText($file,$Encoding16)
            if ($content -match '(?i)(\b[a-z]:[\\/]|\\\\[\w.]+\\|/(?:users|home)/|-{5}BEGIN [^\r\n]{0,55}PRIVATE KEY-{5})') {
                throw "文本出现绝对位置或私密信息 $path"
            }
            if ($path -like 'project/*' -and $content -match 'res://districts/(?!glass_deep/16_cloudwell/)|user://|^class_name\s') {
                throw "外部运行依赖 $path"
            }
        }
    }
    $assets=Get-Content -Raw -LiteralPath $list['licenses/16_inventory.json'] -Encoding UTF8 | ConvertFrom-Json
    if ($assets.resources.Count -ne 143 -or $assets.local.models.families -ne 23) {throw '许可统计不齐'}
    foreach ($asset in $assets.resources) {
        if (!$list.Contains($asset.path) -or !$list.Contains($asset.source) -or (Get-FileHash -LiteralPath $list[$asset.path] -Algorithm SHA256).Hash -ne $asset.sha256) {
            throw "原件登记不符 $($asset.path)"
        }
    }
    return $list
}
function Test-Archive16([byte[]]$ZipBytes,$Records,[string]$RestoreTo='') {
    $map=@{}
    foreach ($r in $Records) {if (!$r.path.StartsWith($Volume16)) {$map[$r.path]=$r}}
    $memory=[System.IO.MemoryStream]::new($ZipBytes,$false)
    $zip=[System.IO.Compression.ZipArchive]::new($memory,[System.IO.Compression.ZipArchiveMode]::Read)
    try {
        $count=$zip.Entries.Count
        foreach ($e in $zip.Entries) {
            $key=$e.FullName
            if (!$map.ContainsKey($key) -or $map[$key].path -cne $key -or $e.Length -ne $map[$key].bytes) {throw "压缩项不符 $key"}
            $input16=$e.Open()
            $buffer=[System.IO.MemoryStream]::new()
            try { $input16.CopyTo($buffer); $bytes=$buffer.ToArray() } finally { $input16.Dispose(); $buffer.Dispose() }
            Assert-Bytes16 $bytes $map[$key]
            if ($RestoreTo) { Write-Fresh16File $RestoreTo $key $bytes }
            $map.Remove($key)
        }
        if ($map.Count -ne 0) {throw '重组后存在缺件'}
    } finally { $zip.Dispose(); $memory.Dispose() }
    return $count
}
function New-Release16([bool]$WriteRelease) {
    if ($Job16 -ne $Source16) {throw '请从工作根制作'}
    if ($WriteRelease -and (Test-Path -LiteralPath $Release16)) {throw '固定版已存在，禁止覆盖'}
    $tests=@(Get-Test16Results $Job16)
    $list=Get-Input16Files
    $manifest=[System.Collections.Generic.List[object]]::new()
    $stream=[System.IO.MemoryStream]::new()
    $zip=[System.IO.Compression.ZipArchive]::new($stream,[System.IO.Compression.ZipArchiveMode]::Create,$true)
    try {
        foreach ($path in ($list.Keys | Sort-Object)) {
            $file=$list[$path]
            $data=[System.IO.File]::ReadAllBytes($file)
            $manifest.Add((Get-Record16 $path $data))
            $entry=$zip.CreateEntry($path,[System.IO.Compression.CompressionLevel]::Optimal)
            $entry.LastWriteTime=[System.IO.File]::GetLastWriteTime($file)
            $writer=$entry.Open()
            try { $writer.Write($data,0,$data.Length) } finally { $writer.Dispose() }
        }
    } finally { $zip.Dispose() }
    $blob=$stream.ToArray()
    $stream.Dispose()
    $entries=Test-Archive16 $blob $manifest
    $parts=[System.Collections.Generic.List[object]]::new()
    $limit=2MB
    $joined=[System.IO.MemoryStream]::new()
    for ($start=0; $start -lt $blob.Length; $start+=$limit) {
        $length=[System.Math]::Min([int]$limit,[int]($blob.Length-$start))
        $slice=[byte[]]::new($length)
        [System.Array]::Copy($blob,$start,$slice,0,$length)
        $key=($Volume16+'16_cloudwell_'+$Version16+'.zip.{0:D3}') -f ($parts.Count+1)
        $piece=Get-Record16 $key $slice
        if ($WriteRelease) {
            Write-Fresh16File $Release16 $key $slice
            $slice=[System.IO.File]::ReadAllBytes((Get-Scoped16Path $Release16 $key))
            Assert-Bytes16 $slice $piece
        }
        $joined.Write($slice,0,$slice.Length)
        $parts.Add($piece)
    }
    $full=Get-Record16 "16_cloudwell_$Version16.zip" $blob
    $copy=$joined.ToArray()
    $joined.Dispose()
    Assert-Bytes16 $copy $full
    if (!$WriteRelease) {
        Write-Output "预核通过，$entries 项，$($tests.Count) 份复验，$($parts.Count) 卷，重组 $($full.bytes) 字节。未写入交件。"
        return
    }
    $recovered=Test-Archive16 $copy $manifest $Release16
    $volumes=[ordered]@{
        format='ZIP'; order='依 parts 顺序二进制拼接'; archive=$full; parts=$parts
        original_entries=$entries; verified_entries=$recovered
        excludes=@('proof/volumes/','ready.json')
        result='逐卷落盘回读，重组比对完整 SHA-256，每个 ZIP 条目解压后逐一比对长度与 SHA-256。'
    }
    Write-Fresh16Json $Release16 $Manifest16 $volumes
    foreach ($part in $parts) {$manifest.Add($part)}
    $manifest.Add((Get-Record16 $Manifest16 ([System.IO.File]::ReadAllBytes((Get-Scoped16Path $Release16 $Manifest16)))))
    foreach ($r in $manifest) {
        Assert-Bytes16 ([System.IO.File]::ReadAllBytes((Get-Scoped16Path $Release16 $r.path))) $r
    }
    $ready=[ordered]@{
        contract='GT-D1.0'; owner=$Owner16; version=$Version16; entry=$Entry16; depends_on=@()
        demo='res://demo/16_guest.tscn'; status='本组独立试玩无窗口复验通过，未总装，图形与外接人物待验'
        godot='4.8.stable.official.6b1d9928d'; files=@($manifest | Sort-Object path)
        tests=$tests; pending=@(
            '独立重导入与 Compatibility 真绘，22 个机位的材质、遮挡、明暗和文字表现'
            '经许可外接人物、动作、手部托盘与人物接触'
            'GPU 长测、帧时间、真机多指和手机外放，正式包写档接线'
            '前期资料原文核读记录补核，主控收件、总装、发布均未执行'
        )
        volumes=$Manifest16; licenses='licenses/16_inventory.json'; handoff='sources/R5_HANDOFF.md'
    }
    Write-Fresh16Json $Release16 'ready.json' $ready
    Write-Output "交件生成完毕，$($manifest.Count) 条文件记录，$entries 个归档条目，$($parts.Count) 卷。"
}
function Confirm-Release16([bool]$Restore) {
    $readyPath=Get-Scoped16Path $Release16 'ready.json'
    $ready=Get-Content -LiteralPath $readyPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($ready.contract -cne 'GT-D1.0' -or $ready.owner -cne $Owner16 -or $ready.entry -cne $Entry16 -or $ready.version -cne $Version16 -or $ready.depends_on.Count -ne 0) {throw '交件归属不符'}
    $names=@{}
    foreach ($r in $ready.files) {
        if ($names.ContainsKey($r.path) -or $r.path -notmatch '^(project|sources|proof|licenses)/' -or $r.path -match '/\.') {throw "路径不符 $($r.path)"}
        $names[$r.path]=$true
        Assert-Bytes16 ([System.IO.File]::ReadAllBytes((Get-Scoped16Path $Release16 $r.path))) $r
    }
    $actual=@(Get-ChildItem -LiteralPath $Release16 -File -Force -Recurse)
    if ($actual.Count -ne $names.Count+1) {throw '交件夹有清单外文件'}
    $checked=@(Get-Test16Results $Release16)
    if ($checked.Count -ne $ready.tests.Count) {throw '复验条目缺失'}
    $vol=Get-Content -LiteralPath (Get-Scoped16Path $Release16 $Manifest16) -Raw -Encoding UTF8 | ConvertFrom-Json
    $joined=[System.IO.MemoryStream]::new()
    foreach ($piece in $vol.parts) {
        $bytes=[System.IO.File]::ReadAllBytes((Get-Scoped16Path $Release16 $piece.path))
        Assert-Bytes16 $bytes $piece
        $joined.Write($bytes,0,$bytes.Length)
    }
    $all=$joined.ToArray()
    $joined.Dispose()
    Assert-Bytes16 $all $vol.archive
    $restoreDir=''
    if ($Restore) {
        $restoreDir=Get-Scoped16Path $Job16 ('.local16/readback_'+[System.Guid]::NewGuid().ToString('N').Substring(0,12))
        if (Test-Path -LiteralPath $restoreDir) {throw '回读目录已经存在'}
    }
    $n=Test-Archive16 $all $ready.files $restoreDir
    if ($n -ne $vol.verified_entries -or $n -ne $vol.original_entries) {throw '归档条目数变化'}
    if ($Restore) {
        foreach ($r in $ready.files) {
            if (!$r.path.StartsWith($Volume16)) { Assert-Bytes16 ([System.IO.File]::ReadAllBytes((Get-Scoped16Path $restoreDir $r.path))) $r }
        }
        Write-Output ('回读副本 '+[System.IO.Path]::GetRelativePath($Job16,$restoreDir))
    }
    Write-Output "核对通过 · $($names.Count) 份文件，$n 个归档项，$($vol.parts.Count) 卷，$($checked.Count) 份无窗口记录"
    Write-Output "ZIP SHA-256 $($vol.archive.sha256)"
    Write-Output "ready.json SHA-256 $((Get-FileHash -LiteralPath $readyPath).Hash.ToLowerInvariant())"
}
switch ($Mode) {
    Preview { New-Release16 $false }
    Build { New-Release16 $true; Confirm-Release16 $false }
    Check { Confirm-Release16 $false }
    Readback { Confirm-Release16 $true }
}
