# 本组制作根专用。逐项补齐固定版，不覆盖已有内容。散件索引和总清单均由磁盘实际数据计算。
param([Parameter(Mandatory)][ValidateSet('stage','evidence','volumes','seal')][string]$Phase,[string]$Run='')
$ErrorActionPreference='Stop'
$job=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if ((Split-Path $job -Leaf) -ne '41_cedarpiazza') {throw '仅可从本组制作根执行'}
$version='R5.41.2'
$root=Join-Path $job "handoff/$version"
$seal=Join-Path $root 'ready.json'
if (Test-Path -LiteralPath $seal) {throw '固定版已经封存'}
$master=Join-Path $root 'sources/masters/41_桂柱白石城.blend'
if ((Get-FileHash -LiteralPath $master -Algorithm SHA256).Hash -ne '02da5c4e6181807587214b2c2b055fb58eed80d0b212b6ada2a52aed2a634583') {throw '可移植母件未通过已知哈希核对'}
$utf8=[Text.UTF8Encoding]::new($false,$true)
$binary=@('.m41','.s41','.png','.p41')
function Assert-Cedar41Name {
    param([string]$Name)
    if ($Name -notmatch '^(project|sources|proof|licenses)/' -or $Name -match '(?i)(^|/)(\.|\.\.|\.git|\.godot|\.codex|scratch|__pycache__|user_data)(/|$)|[:\\]|//|\.(tmp|pyc|bak|import|uid|blend1|zip|7z|exe)$') {
        throw "无效路径 $Name"
    }
}
function Write-Cedar41Document {
    param([string]$Name,$Data)
    Assert-Cedar41Name $Name
    $file=Join-Path $root $Name
    if (Test-Path -LiteralPath $file) {throw "不覆盖已有索引 $Name"}
    [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file))|Out-Null
    [IO.File]::WriteAllText($file,(ConvertTo-Json -InputObject $Data -Depth 24)+"`n",$utf8)
}
function Add-Cedar41Item {
    param([string]$File,[string]$Name)
    Assert-Cedar41Name $Name
    $item=Get-Item -LiteralPath $File -Force
    if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or -not $item.FullName.StartsWith($job+[IO.Path]::DirectorySeparatorChar)) {throw "源件异常 $Name"}
    $destination=Join-Path $root $Name
    if (-not (Test-Path -LiteralPath $destination)) {
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))|Out-Null
        if ($item.Extension -in $binary) {
            New-Item -ItemType HardLink -Path $destination -Target $item.FullName -ErrorAction Stop|Out-Null
        } else {
            if ($item.Length -gt 1MB){throw "超出小文本上限 $Name"}
            [IO.File]::Copy($item.FullName,$destination,$false)
        }
    }
    if ((Get-FileHash -LiteralPath $item.FullName).Hash -ne (Get-FileHash -LiteralPath $destination).Hash) {throw "已有内容不同，停止 $Name"}
}
function Get-Cedar41Manifest {
    $paths=[Collections.Generic.List[string]]::new()
    foreach ($item in (Get-ChildItem -LiteralPath $root -Recurse -Force)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {throw '交件中有重解析点'}
        if ($item.PSIsContainer) {continue}
        $rel=[IO.Path]::GetRelativePath($root,$item.FullName).Replace('\','/')
        Assert-Cedar41Name $rel
        if ($item.Extension -notin ($binary+@('.blend'))) {
            $text=[IO.File]::ReadAllText($item.FullName,$utf8)
            if ($text -match '(?i)(?<![a-z])[a-z]:[\\/]|[\\/]users[\\/]|[\\/]appdata[\\/]|[\\/]home[\\/]|[\\/]mnt[\\/]|[\\/]documents[\\/]|\.codex[\\/]|file:/+' -or $text.Contains([Environment]::UserName) -or $text.Contains($job)) {
                throw "资料含本机路径或用户名 $rel"
            }
        }
        $paths.Add($rel)
    }
    $paths.Sort([StringComparer]::Ordinal)
    foreach ($p in $paths) {
        $file=Get-Item -LiteralPath (Join-Path $root $p)
        [ordered]@{path=$p;bytes=$file.Length;sha256=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant()}
    }
}
function Get-Cedar41Volume {
    param([string]$Name)
    if ($Name -like 'project/*/meshes/*'){return 1}
    if ($Name -like 'project/*/materials/*'){return 2}
    if ($Name -like 'project/*/sound/*'){return 3}
    if ($Name -like 'sources/surfaces/*'){return 4}
    if ($Name -like 'sources/masters/*'){return 5}
    return 6
}
function Get-Cedar41Evidence {
    param([string]$Directory)
    $result=@([IO.File]::ReadAllText((Join-Path $Directory '41_进程.json'),$utf8)|ConvertFrom-Json -Depth 24)
    if (($result.test -join ',') -ne 'boot,guest,verify,exit,reopen,streets,recall,pointer,keys,zone,reframe,replay,portable') {throw '进程记录缺失'}
    foreach ($case in $result) {
        if ($case.exit -ne 0 -or -not $case.found -or -not $case.clean) {throw "测试未通过 $($case.test)"}
        foreach ($suffix in '.log','_console.log') {
            $log=[IO.File]::ReadAllText((Join-Path $Directory ("41_"+$case.test+$suffix)),$utf8)
            if (-not $log.Contains($case.marker) -or $log -match '(?im)^\s*(SCRIPT ERROR|ERROR|FATAL|WARNING|USER ERROR|USER WARNING)\s*:') {throw "原始证据不符 $($case.test)"}
        }
        [ordered]@{name=$case.test;engine=$case.engine;mode='headless';exit=$case.exit;passed=$true;marker=$case.marker;log="proof/41_r5_2/41_$($case.test)_console.log";command=$case.command}
    }
}
if ($Phase -eq 'stage') {
    foreach ($area in @('project','sources','licenses')) {
        foreach ($file in (Get-ChildItem -File -Force -Recurse -LiteralPath (Join-Path $job $area))) {
            $rel=[IO.Path]::GetRelativePath($job,$file.FullName).Replace('\','/')
            if ($rel -in 'sources/masters/41_桂柱白石城.blend','sources/41_freeze.ps1','sources/41_check_proof.ps1') {continue}
            if ($rel -match '(^|/)(\.godot|__pycache__)/|\.(import|uid|pyc)$') {continue}
            Add-Cedar41Item $file.FullName $rel
        }
    }
    foreach ($file in '41_blender.json','41_kit_build.log','41_city_build.log') {Add-Cedar41Item (Join-Path $job "proof/$file") "proof/$file"}
    foreach ($file in 'R5_START.md','R5_续作提示词.md') {Add-Cedar41Item (Join-Path $job $file) "proof/41_r5_2/$file"}
    foreach ($file in '41_score.log','41_portable_prepare.log','41_portable_check.log') {
        Add-Cedar41Item (Join-Path $job "scratch/reports/$file") "proof/41_r5_2/$file"
    }
    foreach ($file in '41_street_probe1.log','41_street_probe2.log','41_street_probe3.log','41_street_1798334466687.log','41_contract_console_1798336020328.log') {
        Add-Cedar41Item (Join-Path $job "scratch/reports/$file") "proof/41_r5_2/before/$file"
    }
    $initial=@(Get-Cedar41Manifest)
    Write-Output "41_STAGE_OK  已核对 $($initial.Count) 件。"
    return
}
if ($Phase -eq 'evidence') {
    if ($Run -notmatch '^run_[0-9]{13}$') {throw '需要已完成的固定版运行编号'}
    $runSource=Join-Path $job "scratch/reports/$Run"
    $tests=@(Get-Cedar41Evidence $runSource)
    foreach ($file in (Get-ChildItem -File -LiteralPath $runSource)) {
        if ($file.Name -notmatch '^41_[^/\\]+\.(log|json|csv)$') {throw '出现非复验输出'}
        Add-Cedar41Item $file.FullName "proof/41_r5_2/$($file.Name)"
    }
    foreach ($file in (Get-ChildItem -File -Recurse -LiteralPath (Join-Path $job 'proof/41_r5_2'))) {
        Add-Cedar41Item $file.FullName ([IO.Path]::GetRelativePath($job,$file.FullName).Replace('\','/'))
    }
    Write-Output "41_EVIDENCE_OK  完成 $($tests.Count) 个串行测试。"
    return
}
$rows=@(Get-Cedar41Manifest)
$tests=@(Get-Cedar41Evidence (Join-Path $root 'proof/41_r5_2'))
if ($Phase -eq 'volumes') {
    $titles=@('','运行网格','运行图集','单声道声音','表面母件','可编辑母件与挂点','工程、生成脚本、授权与证据')
    $chunk=[byte[]]::new(65536)
    foreach ($index in 1..6) {
        $id='41_V{0:D2}' -f $index
        $list=@($rows|Where-Object {(-not $_.path.StartsWith('proof/41_parts/')) -and (Get-Cedar41Volume $_.path) -eq $index})
        if (-not $list.Count){throw '空卷'}
        $hasher=[Security.Cryptography.IncrementalHash]::CreateHash([Security.Cryptography.HashAlgorithmName]::SHA256)
        $length=[long]0
        try {
            foreach ($record in $list) {
                $handle=[IO.File]::OpenRead((Join-Path $root $record.path))
                try {
                    while (($size=$handle.Read($chunk,0,$chunk.Length)) -gt 0) { $hasher.AppendData($chunk,0,$size);$length+=$size }
                } finally {$handle.Dispose()}
            }
            $digest=[Convert]::ToHexString($hasher.GetHashAndReset()).ToLowerInvariant()
        } finally { $hasher.Dispose() }
        Write-Cedar41Document "proof/41_parts/$id.json" ([ordered]@{id=$id;version=$version;title=$titles[$index];order='按 files 数组次序直接串接文件字节';bytes=$length;sha256=$digest;files=$list})
        Write-Output "$id  $($list.Count) 件  $length 字节"
    }
    return
}
if ($Phase -eq 'seal') {
    $trial=Join-Path $root 'proof/41_parts/41_复原核验.json'
    if (-not (Test-Path -LiteralPath $trial)) {throw '尚未完成重组核验'}
    $restore=[IO.File]::ReadAllText($trial,$utf8)|ConvertFrom-Json -AsHashtable -Depth 64
    if ($restore.count -ne $rows.Count-7 -or $restore.volumes.Count -ne 6 -or -not $restore.before_ready) {throw '重组卷数或总件数不同'}
    & (Join-Path $root 'sources/41_receipt.ps1') -BeforeReady
    $entry='res://districts/glass_deep/41_cedarpiazza/module.tscn'
    $pending=@(
        '总控独占的重型导入、烘焙与实际 Compatibility 图形着色器编译。',
        '正逆光、晴雨、薄暮、月色同机位像素，远中近、转角与上下路线全程录像。',
        '真实设备内存、帧间隔与 GPU 长测，手机小屏、外放与系统字体回退。',
        '混音实听、真实键鼠、手柄、多指与失焦操作。',
        '合规外部角色、动作与物件接触、面部光照和人物遮挡。',
        'Blender 对交件版母件的后台重开与编辑、生成脚本改动的独立复跑，Godot 4.7.2 兼容性。',
        '总控邻区实际拼接、正式收件与整合、发布。'
    )
    $manifest=[ordered]@{
        contract='GT-D1.1-N';owner='41_cedarpiazza';version=$version;entry=$entry;depends_on=@()
        files=$rows;tests=$tests;pending=$pending
        status='独立版无窗口核验完成，待总控实机复验'
        engine=$tests[0].engine;renderer='gl_compatibility'
        main_scene='res://districts/glass_deep/41_cedarpiazza/41_walk.tscn'
        folder="Wanwei_GT/jobs/41_cedarpiazza/handoff/$version/"
        volumes=@($restore.volumes|ForEach-Object {[ordered]@{id=$_.id;index="proof/41_parts/$($_.id).json";bytes=$_.bytes;sha256=$_.sha256}})
        payload_bytes=[long](($rows | ForEach-Object {$_.bytes}) | Measure-Object -Sum).Sum
    }
    $json=(ConvertTo-Json -InputObject $manifest -Depth 24)+"`n"
    $roundtrip=ConvertFrom-Json -InputObject $json -AsHashtable -Depth 64
    if ($roundtrip.files.Count -ne $rows.Count -or $json -match '(?i)(?<![a-z])[a-z]:[\\/]|[\\/]users[\\/]' -or $json.Contains($job) -or $json.Contains([Environment]::UserName)) {throw '清单回读或隐私检查失败'}
    $handle=[IO.File]::Open($seal,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try { $data=$utf8.GetBytes($json);$handle.Write($data,0,$data.Length);$handle.Flush($true) } finally { $handle.Dispose() }
    Write-Output "41_READY_OK  固定版 $version  清单 $($rows.Count) 件，$($manifest.payload_bytes) 字节。"
}
