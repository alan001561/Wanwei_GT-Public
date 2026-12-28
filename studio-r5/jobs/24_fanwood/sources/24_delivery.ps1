param([ValidateSet('Inspect','Stage','Probe','Index','Seal')][string]$Step='Inspect')
# 仅在本组制作根组卷。固定版已经存在时只允许只读复核。
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$base=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if ((Split-Path $base -Leaf) -cne '24_fanwood' -or !(Test-Path -LiteralPath (Join-Path $base 'R5_START.md'))) {
    throw '需要本组已有的制作根'
}
$version='1.0.0'
$dest=Join-Path $base "handoff/$version"
$utf8=[Text.UTF8Encoding]::new($false,$true)
$directories=@('project','sources','licenses','proof')
$slot='sources/24_workshop.blend'
$output='ready.json'
$indexName='proof/24_volumes.json'
$reportName='proof/24_reassembly.log'
$probeName='proof/24_candidate.log'
$readyPath=Join-Path $dest $output
$check=Join-Path $dest 'sources/24_verify_delivery.ps1'
$tests=[ordered]@{
    'smoke'='默认主场景独立启动'
    'entry'='原入口验证、采穗存退、缺字段恢复'
    'geometry'='几何路网与格数反例，不计实走'
    'surface'='实物地坪、原失测点和路心射线'
    'seams'='九接口、冻结边口及读数副本错缝一毫米'
    'walk'='同场连续四口八程，桥上桥下双向，去重实走'
    'audit'='离线逐区间复算和七项反例'
    'loops'='四条回路与七条支路、制饼留席、十一屋、十四处手迹及重进'
    'drafts'='六风口八工况与步行退路'
    'save'='磨蒸存档、空中重进、坏页、守恒和层高'
    'inputs'='三指与手柄模拟、失焦、分层路签'
    'sound'='单声道 PCM、分组、事件、Dummy 播放器'
    'sight'='同机位视锥、急转、包围与可见档切换，无图像输出'
    'clearance'='岩面判交、交互可达与重复采集'
    'art'='建景和路心挡道抽查'
    'sources'='母件净化比对与运行库回读'
    'captureparse'='总控图形脚本只做语法检查'
}
$expected=[Collections.Generic.List[string]]::new()
function Get-FanwoodDigest([string]$File) {
    (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash.ToLowerInvariant()
}
function Get-FanwoodFileMap([string]$Dir) {
    $map=[ordered]@{}
    $paths=[Collections.Generic.List[string]]::new()
    $queue=[Collections.Generic.Queue[string]]::new()
    $queue.Enqueue($Dir)
    while ($queue.Count) {
        $next=$queue.Dequeue()
        foreach ($f in Get-ChildItem -LiteralPath $next -Force) {
            if ($f.Attributes -band [IO.FileAttributes]::ReparsePoint -or $f.Name.StartsWith('.')) { throw '交件含隐藏路径或链接' }
            if ($f.PSIsContainer) { $queue.Enqueue($f.FullName); continue }
            $rel=[IO.Path]::GetRelativePath($Dir,$f.FullName).Replace('\','/')
            $paths.Add($rel)
        }
    }
    $paths.Sort([StringComparer]::Ordinal)
    foreach ($rel in $paths) {
        $f=Get-Item -LiteralPath (Join-Path $Dir $rel)
        if ($map.Contains($rel)) { throw "重复路径 $rel" }
        $map[$rel]=[ordered]@{path=$rel;bytes=$f.Length;sha256=(Get-FanwoodDigest $f.FullName)}
    }
    $map
}
function Write-FanwoodNew([string]$Rel,[byte[]]$Data) {
    if (Test-Path -LiteralPath $readyPath) { throw '固定版已封存' }
    $full=[IO.Path]::GetFullPath((Join-Path $dest $Rel))
    if (!$full.StartsWith($dest+[IO.Path]::DirectorySeparatorChar,[StringComparison]::Ordinal) -or $Rel -eq $slot) { throw '组卷目标异常' }
    if (Test-Path -LiteralPath $full) {
        if ((Get-FanwoodDigest $full) -cne [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Data)).ToLowerInvariant()) {
            throw "已有交件内容不同，停止写入 $Rel"
        }
        return
    }
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($full))
    $fs=[IO.File]::Open($full,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try { $fs.Write($Data,0,$Data.Length); $fs.Flush($true) } finally { $fs.Dispose() }
}
function Assert-FanwoodText([string]$Rel,[string]$Text) {
    $clean=$Text -replace '(?:res|user|https?)://',''
    $personalName = [Environment]::UserName
    $localId = '(?i)\b[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}\b'
    $location = '(?i)[a-z]:[\\/]|\\\\[^\\\s]+\\|(?:^|\s)/(?:root|home|users|mnt|tmp|var)/|\.worktrees|\.codex|Users[\\/]|ChatGPT|BEGIN [A-Z ]*PRIVATE KEY'
    if ($clean -match $location -or $clean -match $localId -or ($personalName -and $clean -match [regex]::Escape($personalName))) {
        throw "文件有本机记录，请核对 $Rel"
    }
}
function Get-FanwoodSource([string]$Rel) {
    $path=Join-Path $base $Rel
    if ($Rel -ceq 'sources/24_brief.md') { $path=Join-Path $base 'R5_DISTRICT_IMPROVEMENT.md' }
    if ($Rel -ceq 'proof/24_delivery.md') { $path=Join-Path $base 'proof/24_delivery.md' }
    $info=Get-Item -LiteralPath $path
    if ($info.Attributes -band [IO.FileAttributes]::ReparsePoint -or $info.Length -le 0 -or $info.Length -gt 2097152) { throw "源件异常 $Rel" }
    if ($Rel.EndsWith('.res')) { return ,([IO.File]::ReadAllBytes($path)) }
    $text=[IO.File]::ReadAllText($path,$utf8)
    if ($Rel -in 'proof/24_pad_gap.log','proof/24_centerline_before.log') {
        $text=$text.Replace('/root/24_fanwood/','')
    }
    Assert-FanwoodText $Rel $text
    if ($Rel -like 'proof/24_final_*.log') {
        if ($Rel -eq 'proof/24_final_audit.log') {
            if (!$text.Contains('离线复算通过') -or [regex]::Matches($text,'(?m)^拒绝 ').Count -ne 7) { throw '里程反例缺项' }
        } elseif ($text -notmatch '(?m)^exit=0\s*$' -or $text -match '(?m)^失败  |ERROR:|^WARNING:|SCRIPT ERROR|Parse Error') { throw "缺少通过依据 $Rel" }
    }
    if ($Rel -in 'proof/24_pad_gap.log','proof/24_centerline_before.log') { return ,($utf8.GetBytes($text)) }
    return ,([IO.File]::ReadAllBytes($path))
}
function Test-FanwoodCandidate {
    # 测试期间不在版本路径内建临时目录、写槽或触发导入。
    $temp=Join-Path $base '.scratch'
    $engine=Join-Path $temp 'engine'
    $runner=Join-Path $engine 'Godot_v4.8-stable_win64_console.exe'
    if (!(Test-Path -LiteralPath (Join-Path $engine '_sc_'))) { throw '缺少本组原便携标志' }
    if (Get-Process -Name 'Godot*' -ErrorAction SilentlyContinue | Where-Object {$_.Path -and (Split-Path $_.Path -Parent) -eq $engine}) { throw '本组引擎仍在使用' }
    $previous=@{}
    $oldEncoding=[Console]::OutputEncoding
    foreach ($v in 'TMP','TEMP','APPDATA','LOCALAPPDATA') { $previous[$v]=[Environment]::GetEnvironmentVariable($v,'Process') }
    $lines=[Collections.Generic.List[string]]::new()
    $start=(Get-FanwoodFileMap $dest).Values | ConvertTo-Json -Depth 6 -Compress
    try {
        [Console]::OutputEncoding=$utf8
        $env:TEMP=Join-Path $temp 'temp'
        $env:TMP=$env:TEMP
        $env:APPDATA=Join-Path $temp 'roaming'
        $env:LOCALAPPDATA=Join-Path $temp 'local'
        foreach ($task in 'boot','library') {
            $opts=@('--headless','--path',(Join-Path $dest 'project'),'--log-file',(Join-Path $temp "logs/24_candidate_$task.log"))
            if ($task -eq 'boot') {
                $opts+=@('--quit-after','18','--','--guest','--24-test')
                $mark='独立启动就绪'
            } else {
                $opts+=@('--script','res://tests/24_sources.gd')
                $mark='24_fanwood 原件通过'
            }
            $raw=(& $runner @opts 2>&1 | ForEach-Object { "$_" }) -join "`n"
            $code=$LASTEXITCODE
            if ($code -ne 0 -or !$raw.Contains($mark) -or $raw -match 'ERROR:|WARNING:|Parse Error|(?m)^失败  ') { throw "验收副本 $task 失败，详见隔离日志" }
            if ($task -eq 'library' -and !$raw.Contains('当前母件  25afbaea239b35db7e98305b5179d3d73224ad8f9e19fee8e1e3d94865cc57c4')) { throw '核对的母件不是交付母件' }
            Assert-FanwoodText $task $raw
            $lines.Add("交付文件直接复验  $task`n$raw`nexit=$code")
        }
    } finally {
        foreach ($v in $previous.Keys) { [Environment]::SetEnvironmentVariable($v,$previous[$v],'Process') }
        [Console]::OutputEncoding=$oldEncoding
    }
    $finish=(Get-FanwoodFileMap $dest).Values | ConvertTo-Json -Depth 6 -Compress
    if ($start -cne $finish) { throw '验收过程中文件有变动' }
    $lines.Add('无槽冷启动与原件复读均通过，启动前后版本目录文件集合和摘要不变。')
    Write-FanwoodNew $probeName ($utf8.GetBytes(($lines -join "`n")+"`n"))
    $lines[-1]
}
if (Test-Path -LiteralPath $readyPath) {
    if ($Step -ne 'Inspect') { throw '禁止改动固定版本' }
    & $check -SelfTest
    return
}
if ($Step -ne 'Inspect') {
    Add-Type -AssemblyName Microsoft.VisualBasic
    if ((Get-PSDrive -Name C).Free -lt 110GB -or [Microsoft.VisualBasic.Devices.ComputerInfo]::new().AvailablePhysicalMemory -lt 1408MB) {
        throw '目前只做轻量只读检查'
    }
}
foreach ($dir in @('handoff',"handoff/$version")) {
    if ((Get-Item -LiteralPath (Join-Path $base $dir)).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw '交付父目录含链接' }
}
if ((Get-FanwoodDigest (Join-Path $dest $slot)) -cne '25afbaea239b35db7e98305b5179d3d73224ad8f9e19fee8e1e3d94865cc57c4') { throw '已有净化母件摘要不符' }
$expected.Add('project/project.godot')
foreach ($dir in 'demo','tests','districts/glass_deep/24_fanwood') {
    foreach ($file in Get-ChildItem -File -LiteralPath (Join-Path $base "project/$dir")) {
        if ($file.Name -cmatch '^(?:24_[a-z0-9_]+\.(?:gd|tscn|gdshader)|24_workshop\.res|verify\.gd|module\.tscn)$') { $expected.Add("project/$dir/$($file.Name)") }
    }
}
foreach ($file in '24_forms.py','24_check.ps1','24_route_audit.ps1','24_verify_delivery.ps1','24_play.md','24_references.md','24_brief.md') { $expected.Add("sources/$file") }
$expected.Add('licenses/24_rights.md')
foreach ($key in $tests.Keys) { $expected.Add("proof/24_final_$key.log") }
foreach ($item in 'entry_before','route_before','supper_gap','pad_gap','draft_before','draft_side','sight_before','clearance_before','south_before','centerline_before','pack') { $expected.Add("proof/24_$item.log") }
$expected.Add('proof/24_delivery.md')
$current=Get-FanwoodFileMap $dest
foreach ($key in $current.Keys) {
    if (!$expected.Contains($key) -and $key -cnotin $slot,$indexName,$reportName,$probeName) { throw "版本目录有其他写入 $key" }
}
foreach ($key in $expected) {
    $data=Get-FanwoodSource $key
    if ($current.Contains($key)) {
        if ([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($data)).ToLowerInvariant() -cne $current[$key].sha256) { throw "入卷版本与原件不一致 $key" }
    } elseif ($Step -notin 'Inspect','Stage') { throw "尚未组卷 $key" }
}
if ($Step -eq 'Inspect') { "预检 $($expected.Count) 个输入及净化母件，当前卷内 $($current.Count) 项"; return }
if ($Step -eq 'Stage') {
    foreach ($key in $expected) { Write-FanwoodNew $key (Get-FanwoodSource $key) }
    "组卷已回读输入，固定版暂有 $((Get-FanwoodFileMap $dest).Count) 文件。"
    return
}
if ($Step -eq 'Probe') { Test-FanwoodCandidate; return }
if (!$current.Contains($probeName)) { throw '尚缺交付目录直接启动证据' }
if ($Step -eq 'Index') {
    $track=[Security.Cryptography.IncrementalHash]::CreateHash([Security.Cryptography.HashAlgorithmName]::SHA256)
    $total=0L
    $volumes=@()
    try {
        foreach ($folder in $directories) {
            $v=[Security.Cryptography.IncrementalHash]::CreateHash([Security.Cryptography.HashAlgorithmName]::SHA256)
            $count=0L
            $members=@()
            try {
                foreach ($k in $current.Keys) {
                    if ($k -cin $indexName,$reportName -or !$k.StartsWith($folder+'/')) { continue }
                    $bytes=[IO.File]::ReadAllBytes((Join-Path $dest $k))
                    $v.AppendData($bytes)
                    $track.AppendData($bytes)
                    $members+=[ordered]@{path=$k;offset=$count;bytes=$bytes.Length;sha256=$current[$k].sha256}
                    $count+=$bytes.Length
                }
                $volumes+=[ordered]@{folder=$folder;bytes=$count;sha256=[Convert]::ToHexString($v.GetHashAndReset()).ToLowerInvariant();files=$members}
                $total+=$count
            } finally { $v.Dispose() }
        }
        $idx=[ordered]@{version=$version;owner='24_fanwood';layout='按目录分卷。各卷按 files 顺序拼合原字节，offset 相对卷首。索引与回读日志由最终清单单列。';bytes=$total;sha256=[Convert]::ToHexString($track.GetHashAndReset()).ToLowerInvariant();volumes=$volumes}
    } finally { $track.Dispose() }
    Write-FanwoodNew $indexName ($utf8.GetBytes(($idx | ConvertTo-Json -Depth 10)+"`n"))
    $report=& $check -SelfTest -CheckUnsealed
    if ($report[-1] -notmatch '封版前四卷回读通过') { throw '预检未完成' }
    $report
    Write-FanwoodNew $reportName ($utf8.GetBytes(($report -join "`n")+"`n"))
    return
}
if (!$current.Contains($indexName) -or !$current.Contains($reportName)) { throw '缺分卷或复读证据' }
$recheck=& $check -SelfTest -CheckUnsealed
if ([IO.File]::ReadAllText((Join-Path $dest $reportName)) -cne (($recheck -join "`n")+"`n")) { throw '分卷复读发生变化' }
& (Join-Path $dest 'sources/24_route_audit.ps1') -SelfTest
$records=@()
foreach ($key in $tests.Keys) {
    $scope=if ($key -eq 'captureparse') {'仅语法通过'} elseif ($key -eq 'audit') {'只读复算通过'} else {'无窗口通过'}
    $records+=[ordered]@{name=$tests[$key];status=$scope;proof="proof/24_final_$key.log"}
}
$records+=[ordered]@{name='版本内默认入口与净化母件复验';status='无窗口通过';proof=$probeName}
$records+=[ordered]@{name='分卷回读、按偏移重组及四项反例';status='只读复算通过';proof=$reportName}
$pending=@(
    '总控错峰重导入、目标平台导出与图形兼容性。仅用 Godot 4.8 实测，无 4.7.2 兼容结论。',
    '总控在图形副本实拍十二机位日夜与高低档，复核叶幕、逆光、最差转角、中文和小屏。显示帧时、显存、GPU 长测均待实机。',
    '外部授权角色、骨骼、动作与持物接入，人物面部和灯光、脚下、桥索、门檐及桌边接触。',
    '真机键鼠、触控与手柄，声卡、耳机和手机外放试听。合成事件和 Dummy 音频不代表设备结果。',
    '净化后的可编辑母件用原生 Blender 4.5.16 LTS 重新打开及人工核对。',
    '宿主唯一平移、相邻区开口穿越、正式存档接线、总装可体验数、收件与发布由总控验收。未上传或对外分发。'
)
$manifest=[ordered]@{
    contract='GT-D1.0';owner='24_fanwood';version=$version;entry='res://districts/glass_deep/24_fanwood/module.tscn'
    depends_on=@();demo='res://demo/24_walk.tscn';engine='4.8.stable.official.6b1d9928d'
    status='独立版已完成本组无窗口复验，待总控实机与集成'
    files=@($current.Values);tests=$records;pending=$pending
}
$json=($manifest | ConvertTo-Json -Depth 12)+"`n"
Assert-FanwoodText $output $json
if (($json | ConvertFrom-Json).files.Count -ne $current.Count) { throw '最终清单未通过回读预检' }
Write-FanwoodNew $output ($utf8.GetBytes($json))
& $check -SelfTest
