#requires -Version 7.3
[CmdletBinding(DefaultParameterSetName='ReadOnly')]
param(
    [Parameter(ParameterSetName='Preflight')][switch] $Preflight,
    [Parameter(ParameterSetName='Seal')][switch] $Seal
)
# 常规执行只读。仅本组工作目录可以为尚无清单的固定版执行一次 -Seal。
$ErrorActionPreference='Stop'
$version='R5.23.1'
$work=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$inside=Test-Path -LiteralPath (Join-Path $work 'ready.json')
$base=if ($inside) {$work} else {Join-Path $work "handoff/$version"}
$entry='res://districts/glass_deep/23_hearth/module.tscn'
$suitePath='proof/23_suite_R5_cut01.json'
$readyPath=Join-Path $base 'ready.json'
if (!(Test-Path -LiteralPath $base -PathType Container)) {throw '没有固定版本'}
if (($Seal -or $Preflight) -and ($inside -or (Split-Path $work -Leaf) -ne '23_hearth' -or (Test-Path -LiteralPath $readyPath))) {
    throw '该目录已经封版或不属于本组工作根，禁止写入'
}
if (!$inside -and ((Get-Item -LiteralPath (Join-Path $work 'handoff') -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw '交接目录是重解析点'
}
if ((Get-Item -LiteralPath $base -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {throw '版本根是重解析点'}
$strictUTF8=[Text.UTF8Encoding]::new($false,$true)

function Get-HearthRelative([string]$fullName) {
    [IO.Path]::GetRelativePath($base,$fullName).Replace('\','/')
}

function Test-HearthText([string]$relative,[string]$text) {
    if ($text -match '(?i)(?<![a-z0-9_])(?:[a-z]:[\\/]|\\\\[a-z0-9_-]+\\|/(?:users|home|private|mnt)/)' -or
        $text -match '(?i)(?:[a-z0-9._-]+@[a-z0-9_.-]+\.[a-z]{2,}|-----BEGIN [A-Z ]+PRIVATE KEY-----)' -or $text.Contains([char]0)) {
        throw "正文中存在本机路径、个人标识或二进制数据 $relative"
    }
    if ($relative -like 'project/*' -and $text -match '(?im)^\s*(?:class_name\s|\[autoload\])|user://|res://\.\./') {
        throw "运行域或全局注册越界 $relative"
    }
}

function Get-HearthFiles {
    $rows=@()
    foreach ($item in Get-ChildItem -LiteralPath $base -Force -Recurse) {
        $path=Get-HearthRelative $item.FullName
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {throw "不跟随重解析点 $path"}
        if ($path -ceq 'ready.json' -and !$item.PSIsContainer) {continue}
        if ($path -cnotmatch '^(project|proof|licenses|sources)(/[A-Za-z0-9_][A-Za-z0-9_.-]*)*$' -or
            $path -match '(?i)(?:^|/)(?:isolation|__pycache__|cache|23_licensed_guest)(?:/|$)|\.(?:save23|index23|next|import|uid|pck|exe|dll|tmp|pyc|engine\.log)$') {
            throw "检测到非交付路径 $path"
        }
        if ($item.PSIsContainer) {continue}
        if ($path -cnotmatch '^(?:project/(?:project\.godot|(?:demo|tests|districts/glass_deep/23_hearth)/[A-Za-z0-9_]+\.(?:gd|gdshader|tscn|meshbin|atlas23|mix23|score23))|sources/(?:23_\w+\.(?:md|ps1)|art/h23_\w+\.py|research/23_\w+\.md)|proof/(?:23_\w+\.(?:json|md)|logs/23_\w+\.log|volumes/23_\d+\.vol23)|licenses/23_\w+\.(?:md|json))$') {
            throw "文件类型或名称不在清单范围 $path"
        }
        if ($item.Length -lt 1) {throw "空文件 $path"}
        if ($item.Extension -notin '.meshbin','.mix23','.vol23') {
            Test-HearthText $path ([IO.File]::ReadAllText($item.FullName,$strictUTF8))
        }
        $stream=[IO.File]::Open($item.FullName,'Open','Read','Read')
        try {
            $hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream)).ToLowerInvariant()
            $rows += [ordered]@{path=$path;bytes=$stream.Length;sha256=$hash}
        } finally {$stream.Dispose()}
    }
    $rows | Sort-Object -Property {$_.path} -CaseSensitive
}

function Read-HearthJson([string]$name) {
    Get-Content -LiteralPath (Join-Path $base $name) -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
}

function Confirm-HearthSource([string]$key,[string]$sha,[long]$length=-1) {
    if (!$registry.ContainsKey($key) -or $registry[$key].path -cne $key -or $registry[$key].sha256 -cne $sha -or
        ($length -ge 0 -and $registry[$key].bytes -ne $length)) {throw "与指定原始记录不符 $key"}
}

function Confirm-HearthClip([string]$library,[long]$offset,[int]$compressed,[long]$size,[string]$sha) {
    $stream=[IO.File]::OpenRead((Join-Path $base $library))
    $slice=[IO.MemoryStream]::new()
    $decoded=[IO.MemoryStream]::new()
    try {
        if ($offset -lt 8 -or $compressed -le 0 -or $size -gt 2MB -or $offset+$compressed -gt $stream.Length) {throw '单件索引长度不符'}
        $stream.Position=$offset
        $bytes=[byte[]]::new($compressed)
        $stream.ReadExactly($bytes,0,$compressed)
        $slice.Write($bytes)
        $slice.Position=0
        $decoder=[IO.Compression.ZLibStream]::new($slice,[IO.Compression.CompressionMode]::Decompress,$true)
        try {
            $buf=[byte[]]::new(16KB)
            while (($n=$decoder.Read($buf,0,$buf.Length)) -gt 0) {
                if ($decoded.Length+$n -gt $size) {throw '单件解码超出记录长度'}
                $decoded.Write($buf,0,$n)
            }
        } finally { $decoder.Dispose() }
        $decoded.Position=0
        $hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($decoded)).ToLowerInvariant()
        if ($decoded.Length -ne $size -or $hash -cne $sha) {throw "单件解压摘要不匹配 $library $offset"}
    } finally { $decoded.Dispose();$slice.Dispose();$stream.Dispose() }
}

$files=@(Get-HearthFiles)
$registry=@{}
$total=0L
foreach ($f in $files) {
    if ($registry.ContainsKey($f.path)) {throw "重复路径 $($f.path)"}
    $registry[$f.path]=$f
    $total+=$f.bytes
}
foreach ($name in @("project/$($entry.Substring(6))",'project/project.godot','project/tests/verify.gd','project/demo/23_visit.tscn',
                    'sources/23_readme.md','sources/research/23_methods.md','sources/research/23_R5_finish.md',
                    'sources/23_volumes.ps1','sources/23_verify_delivery.ps1','proof/23_acceptance.md','licenses/23_rights.md','licenses/23_inventory.json',$suitePath)) {
    if (!$registry.ContainsKey($name)) {throw "指定文件缺失 $name"}
}
foreach ($file in $files) {
    if ($file.path -notmatch '\.(?:gd|tscn|godot|md)$') {continue}
    $raw=[IO.File]::ReadAllText((Join-Path $base $file.path),$strictUTF8)
    if ($file.path -like 'project/*') {
        foreach ($m in [regex]::Matches($raw,'"(res://[^"]+\.(?:gd|tscn|gdshader))"')) {
            $ref=$m.Groups[1].Value
            if ($file.path -ceq 'project/tests/23_capture.gd' -and $ref -ceq 'res://tests/23_licensed_guest/23_guest.tscn') {continue}
            $key='project/'+$ref.Substring(6)
            if (!$registry.ContainsKey($key) -or $registry[$key].path -cne $key) {throw "场景依赖缺失 $key"}
            if ($file.path -like 'project/districts/*' -and !$key.StartsWith('project/districts/glass_deep/23_hearth/')) {throw "模块引用外部路径 $key"}
        }
    } else {
        foreach ($m in [regex]::Matches($raw,'\]\((?!https?://)([^)]+)\)')) {
            $full=[IO.Path]::GetFullPath((Join-Path (Join-Path $base (Split-Path $file.path -Parent)) $m.Groups[1].Value))
            $key=Get-HearthRelative $full
            if (!$registry.ContainsKey($key) -or $registry[$key].path -cne $key) {throw "交接资料链接失效 $key"}
        }
    }
}

$suite=Read-HearthJson $suitePath
if (!$suite.complete -or !$suite.inputs_unchanged -or $suite.inputs.Count -ne 48 -or $suite.tests.Count -ne 25 -or
    $suite.engine -cne '4.8.stable.official.6b1d9928d' -or $suite.owner -cne '23_hearth') {throw '测试记录非本轮完整数据'}
foreach ($inputFile in $suite.inputs) { Confirm-HearthSource $inputFile.path $inputFile.sha256 $inputFile.bytes }
$expectedModes='check guard scene demo assets contacts sound input controls panels sample pilgrim simmer feast pack share resume city west east north south views test shortfall'
if (($suite.tests.mode -join ' ') -cne $expectedModes) {throw '测试次序或阶段有遗漏'}
foreach ($row in $suite.tests) {
    Confirm-HearthSource $row.log $row.sha256
    $exitCode=switch ($row.mode) {'guard'{2} 'shortfall'{1} default{0}}
    $class=if ($exitCode) {'预期阻断'} elseif ($row.mode -eq 'check') {'仅解析'} else {'通过'}
    if ($row.outcome -cne $class -or $null -eq $row.exit -or $row.exit -ne $exitCode -or $row.expected_exit -ne $exitCode -or $row.elapsed_ms -le 0) {
        throw "测试状态不符 $($row.mode)"
    }
    $capture=[IO.File]::ReadAllText((Join-Path $base $row.log),$strictUTF8)
    if (!$capture.Contains($suite.engine) -or !$capture.Contains($row.summary) -or $capture -match '(?im)SCRIPT ERROR:|^ERROR:|^SHADER ERROR:|Traceback ') {
        throw "引擎原始输出不符 $($row.mode)"
    }
}

$book=Read-HearthJson 'licenses/23_inventory.json'
$dir='project/districts/glass_deep/23_hearth/23_hearth'
$atlas=Read-HearthJson "$dir.atlas23"
$score=Read-HearthJson "$dir.score23"
Confirm-HearthSource "$dir.meshbin" $atlas.mesh_sha256
if ($book.version -cne $version -or $book.owner -cne '23_hearth' -or ($book.external.Values | Where-Object {$_ -ne 0}) -or
    $book.local.objects.Count -ne 18 -or $book.local.clips.Count -ne 11 -or $atlas.groups.Count -ne 244 -or $score.Count -ne 11) {throw '授权与去重登记不符'}
$unique=@{}
foreach ($item in $book.local.objects) {
    $q=@($atlas.groups | Where-Object kind -CEQ $item.id)
    if ($q.Count -ne 1 -or $q[0].digest -cne $item.sha256 -or $q[0].bytes -ne $item.bytes -or $q[0].k -ne $item.triangles*3) {throw "物件不符 $($item.id)"}
    Confirm-HearthClip "$dir.meshbin" $q[0].offset $q[0].packed $item.bytes $item.sha256
    $unique[$item.sha256]=$item.id
}
foreach ($item in $book.local.clips) {
    $q=$score[$item.id]
    if ($q.sha256 -cne $item.sha256 -or $q.bytes -ne $item.bytes -or $q.rate -ne $item.rate_hz -or $q.loop -ne $item.loop) {throw "音频不符 $($item.id)"}
    Confirm-HearthClip "$dir.mix23" $q.offset $q.size $item.bytes $item.sha256
    $unique[$item.sha256]=$item.id
}
if ($unique.Count -ne 29) {throw '物件和原声重复'}
Write-Output "23 内容核对　执行输入 $($suite.inputs.Count)　原始输出 $($suite.tests.Count)　单独解压去重 $($unique.Count)　相对路径及静态依赖已核对"
if ($Preflight) {return}

$restore=& (Join-Path $PSScriptRoot '23_volumes.ps1') -AsData
$payload=@($files|Where-Object {$_.path -notmatch '^proof/(volumes/|23_(volumes|readback)\.json$)'})
if ($restore.members.Count -ne $payload.Count -or $files.Count -ne $payload.Count+$restore.summary.volumes-3+2) {throw '卷、控制文件或有效载荷数量不符'}
foreach ($member in $payload) {
    if ($restore.members[$member.path] -cne $member.sha256) {throw "未还原 $($member.path)"}
}
$pending=@(
    '总控错峰重导入、导出非资源数据、封装后的宿主存储与其他引擎小版本兼容。',
    '实际图形驱动下的远中近、昼夜、首菜一镜、最差转角、下层漏光、字体及明暗可读性。',
    '获授权外部骨骼角色、脸部与动作、坐姿和实物接触。此次未创建、取得或放置人物。',
    '获准 32 人食堂拥挤对照、剔除开关、最低帧、逐帧时长、显存与 GPU 长测。',
    '真实键鼠、手柄、多指和手机、目标硬件外放、声部听感与延迟。',
    '现版 Python 可编辑母件重编及重新比对。此次复核现有网格库和声库，没有重编。',
    '宿主接缝激活、总装、正式游戏收件及发布均由总控独占。'
)
if ($Seal) {
    $manifest=[ordered]@{
        contract='GT-D1.0'; owner='23_hearth'; version=$version; entry=$entry; depends_on=@()
        title='万灶地京 · 千灶地海'; district='glass_deep'; engine=$suite.engine; sealed_at=[DateTimeOffset]::Now.ToString('o')
        status='本组独立无窗口复验完成，实机、角色、总装与收件待验'
        total_files=$files.Count; total_bytes=$total; files=$files; tests=$suite.tests; pending=$pending
        evidence=$suitePath; report='proof/23_acceptance.md'; inventory='licenses/23_inventory.json'
        volume_index='proof/23_volumes.json'; recovery='proof/23_readback.json'
        local_storage='同卷网格库和声库使用硬链接，禁止直接覆写。传送时按清单读取完整原文件。'
    }
    $json=($manifest | ConvertTo-Json -Depth 12)+"`n"
} else {
    $json=[IO.File]::ReadAllText($readyPath,$strictUTF8)
}
Test-HearthText 'ready.json' $json
$ready=$json | ConvertFrom-Json -AsHashtable
if ($ready.contract -cne 'GT-D1.0' -or $ready.owner -cne '23_hearth' -or $ready.version -cne $version -or $ready.entry -cne $entry -or
    $ready.depends_on -isnot [array] -or $ready.depends_on.Count -or $ready.files.Count -ne $files.Count -or $ready.total_files -ne $files.Count -or
    $ready.total_bytes -ne $total -or $ready.engine -cne $suite.engine -or $ready.evidence -cne $suitePath -or
    ($ready.tests | ConvertTo-Json -Depth 10 -Compress) -cne ($suite.tests | ConvertTo-Json -Depth 10 -Compress) -or
    ($ready.pending -join '|') -cne ($pending -join '|')) {throw '清单契约、计数、状态或待验项不符'}
$recorded=@{}
foreach ($record in $ready.files) {
    if ($recorded.ContainsKey($record.path) -or $record.bytes -le 0 -or $record.sha256 -cnotmatch '^[a-f0-9]{64}$') {throw "重复或非法清单项 $($record.path)"}
    Confirm-HearthSource $record.path $record.sha256 $record.bytes
    $recorded[$record.path]=$true
}
if ($Seal) {
    $again=@(Get-HearthFiles)
    if (($files|ConvertTo-Json -Compress) -cne ($again|ConvertTo-Json -Compress)) {throw '封版前文件变动，已停写'}
    $bytes=$strictUTF8.GetBytes($json)
    $output=[IO.File]::Open($readyPath,'CreateNew','Write','None')
    try { $output.Write($bytes,0,$bytes.Length) } finally { $output.Dispose() }
}
$fingerprint=(Get-FileHash -LiteralPath $readyPath -Algorithm SHA256).Hash.ToLowerInvariant()
Write-Output "23 固定版 $version　清单 $($files.Count) 件　$total 字节　$($restore.summary.volumes) 卷　回读 $($restore.summary.recovered_files) 件　待验 $($pending.Count) 类"
Write-Output "ready.json SHA-256 $fingerprint"
