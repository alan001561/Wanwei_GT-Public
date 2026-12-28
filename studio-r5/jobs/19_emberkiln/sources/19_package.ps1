param(
    [ValidateSet('Plan','Body','Seal')][string]$Step='Plan',
    [string]$Expected=''
)
# 本组工作区专用，只能创建本轮固定版，不能替换现有版本。
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '19_files.ps1')
$job = [IO.DirectoryInfo]::new($PSScriptRoot).Parent
if ($job.Name -cne '19_emberkiln') {throw '仅在 19_emberkiln 工作根制卷'}
$root = $job.FullName
$version = 'R5.19.1'
$folder = "proof/$version"
$base = Join-Path $root "handoff/$version"
$indexFile = 'sources/19_parts/19_index.json'
$readyPath = Join-Path $base 'ready.json'
$utf8 = [Text.UTF8Encoding]::new($false,$true)
function Assert-KilnContent([string]$Rel,[byte[]]$Data) {
    $text = $utf8.GetString($Data)
    if ($text -match '(?i)(?<![A-Za-z])[a-z]:[\\/](?!/)|(?:/|\\)Users(?:/|\\)|/home/|/mnt/|file://|BEGIN [A-Z ]*PRIVATE KEY|\.worktrees[\\/]|[\w.-]+@[\w.-]+\.[a-z]{2,}' -or
          $text.Contains($env:USERPROFILE,[StringComparison]::OrdinalIgnoreCase)) {throw "内容路径或隐私复核 $Rel"}
}
function Assert-KilnFolder([string]$Path) {
    if ((Test-Path -LiteralPath $Path) -and ([IO.File]::GetAttributes($Path) -band [IO.FileAttributes]::ReparsePoint)) {throw '路径包含链接'}
}
function Set-KilnNewPayload([string]$RootPath,[string]$Rel,[byte[]]$Data) {
    $dest = [IO.Path]::GetFullPath((Join-Path $RootPath $Rel))
    if (!$dest.StartsWith($RootPath+[IO.Path]::DirectorySeparatorChar,[StringComparison]::Ordinal)) {throw "写入越界 $Rel"}
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
    Write-KilnNewFile $dest $Data
    if ((Get-KilnFileDigest ([IO.File]::ReadAllBytes($dest))) -cne (Get-KilnFileDigest $Data)) {throw "写后摘要错误 $Rel"}
}
foreach ($dir in @('handoff',"handoff/$version",'proof',$folder,'sources','licenses','scratch')) { Assert-KilnFolder (Join-Path $root $dir) }
if (Test-Path -LiteralPath $readyPath) {throw '已有固定版，拒绝改写'}
if ($Step -eq 'Body' -and (Test-Path -LiteralPath $base)) {throw '已有同版目录，停止创建'}
if ($Step -eq 'Seal' -and !(Test-Path -LiteralPath (Join-Path $base $indexFile))) {throw '未见本次分卷'}
if ((Get-FileHash -LiteralPath (Join-Path $root 'R5_HANDOFF.md') -Algorithm SHA256).Hash -ne '018e114a2c02f70022dd650e1a3f301bfe676165c29fc66a9d3247ea88776086' -or
    (Get-FileHash -LiteralPath (Join-Path $root 'R5_START.md') -Algorithm SHA256).Hash -ne 'f47c27fa66428f178ae70ae3f7135e6d97702bf35370d0c5e8ba67c80708f9c6') {throw '本组前序开工或交接已有变动，保留断点'}
$audit = & (Join-Path $root 'sources/19_audit.ps1')
$auditText = [IO.File]::ReadAllText((Join-Path $root "$folder/19_audit.log"),$utf8)
if ($audit[-1] -cne '19_AUDIT_OK' -or $auditText -cne (($audit -join "`n")+"`n")) {throw '工作区审计结果与定稿不符'}
$modes = Get-KilnModes
$lookup = @{}
foreach ($row in (Get-KilnProject $root)) { $lookup[$row.path]=$row.path }
$names = @(
    'sources/19_files.ps1','sources/19_verify.ps1','sources/19_run.ps1','sources/19_audit.ps1','sources/19_restore.ps1',
    'sources/19_接入与复验.md','sources/19_全区续作委托.md','sources/19_方法与取舍.md',
    'licenses/19_来源与授权.md','proof/19_验收.md',"$folder/19_runs.json","$folder/19_audit.log"
)
foreach ($mode in $modes) { $names += "$folder/19_$mode.log" }
foreach ($n in $names) { $lookup[$n]=$n }
foreach ($case in 'survey_first','survey_cull_before','tour_first_load','objects_rim','audio_pcm','smoke_audio_join','framing_eyes','replay_first') {
    $lookup["proof/history/19_$case.log"]="$folder/19_$case.log"
}
[string[]]$files = $lookup.Keys
[array]::Sort($files,[StringComparer]::Ordinal)
$raw = [IO.MemoryStream]::new()
$rows = @()
$material = @{}
foreach ($name in $files) {
    $src = Join-Path $root $lookup[$name]
    Assert-KilnFolder $src
    $data = [IO.File]::ReadAllBytes($src)
    Assert-KilnContent $name $data
    $material[$name]=$data
    $rows += [ordered]@{path=$name;offset=$raw.Length;bytes=$data.Length;sha256=(Get-KilnFileDigest $data)}
    $raw.Write($data,0,$data.Length)
}
$body = $raw.ToArray()
$raw.Dispose()
$digest = Get-KilnFileDigest $body
$setDigest = Get-KilnSetDigest $rows
$parts = @()
$span = 96*1024
for ($n=0; $n -lt $body.Length; $n+=$span) {
    $rel = 'sources/19_parts/19_{0:D3}.part' -f ($parts.Count+1)
    $length = [Math]::Min($span,$body.Length-$n)
    $slice = [byte[]]::new($length)
    [array]::Copy($body,$n,$slice,0,$length)
    $parts += [ordered]@{path=$rel;offset=$n;bytes=$length;sha256=(Get-KilnFileDigest $slice)}
    $material[$rel]=$slice
}
$index = [ordered]@{
    contract='GT-D1.0';owner='19_emberkiln';version=$version;format='raw-concat-v1';maximum_bytes=$span
    scope='按原始字节拼接。偏移从零开始。排除卷本身、索引、空目录复测新增证据和最终清单。'
    payload=[ordered]@{bytes=$body.Length;sha256=$digest};files_sha256=$setDigest;files=$rows;parts=$parts
}
$material[$indexFile]=$utf8.GetBytes((ConvertTo-Json -InputObject $index -Depth 10)+"`n")
Write-Output "原件 $($rows.Count) 项，$($body.Length) 字节，$($parts.Count) 卷。文件集 $setDigest"
Write-Output "分卷总流 $digest"
if ($Step -eq 'Plan') {return}
if ($Expected -cne $setDigest) {throw '原件与先行复核的文件集不符'}
if ((Get-PSDrive -Name C).Free -lt 110GB) {throw '本机当前只做轻量核验，保留已完成源件'}
if ($Step -eq 'Body') {
    foreach ($entry in $rows) { Set-KilnNewPayload $base $entry.path $material[$entry.path] }
    foreach ($part in $parts) { Set-KilnNewPayload $base $part.path $material[$part.path] }
    Set-KilnNewPayload $base $indexFile $material[$indexFile]
    Write-Output '原件已逐一写后核验，先回读和复测再封清单'
    return
}

# 仅处理经过空目录完整还原且第二轮测试已通过的同版本。
$echoRoot = Join-Path $root 'scratch/19_recheck_r5191'
Assert-KilnFolder $echoRoot
foreach ($row in $rows) {
    $copy = Get-KilnEntry $echoRoot $row.path
    if ($copy.bytes -ne $row.bytes -or $copy.sha256 -cne $row.sha256) {throw "还原件已变 $($row.path)"}
}
$stageFiles = @(Get-ChildItem -LiteralPath $base -File -Recurse -Force)
if ($stageFiles.Count -ne $material.Count) {throw '暂存版本出现额外文件或缺项'}
foreach ($node in $stageFiles) {
    $rel = [IO.Path]::GetRelativePath($base,$node.FullName).Replace('\','/')
    if (!$material.ContainsKey($rel) -or (Get-KilnFileDigest ([IO.File]::ReadAllBytes($node.FullName))) -cne (Get-KilnFileDigest $material[$rel])) {throw "版本内容变化 $rel"}
}
$again = & (Join-Path $echoRoot 'sources/19_audit.ps1') -Tag round
if ($again[-1] -cne '19_AUDIT_OK') {throw '还原件二测未完成'}
$first = [IO.File]::ReadAllText((Join-Path $root "$folder/19_runs.json"),$utf8) | ConvertFrom-Json
$second = [IO.File]::ReadAllText((Join-Path $echoRoot "$folder/19_runs_round.json"),$utf8) | ConvertFrom-Json
if ($first.project_sha256 -cne $second.project_sha256 -or $first.engine -cne $second.engine) {throw '两轮来源或引擎不符'}
$extra = @{}
foreach ($mode in $modes) {
    $log = "$folder/19_${mode}_round.log"
    $extra[$log] = [IO.File]::ReadAllBytes((Join-Path $echoRoot $log))
}
$extra["$folder/19_runs_round.json"] = [IO.File]::ReadAllBytes((Join-Path $echoRoot "$folder/19_runs_round.json"))
$extra["$folder/19_roundtrip.log"] = [IO.File]::ReadAllBytes((Join-Path $root "$folder/19_roundtrip.log"))
if ($utf8.GetString($extra["$folder/19_roundtrip.log"]) -notmatch '空目录还原并回读完成 scratch/19_recheck_r5191/') {throw '缺实际还原输出'}
$extra["$folder/19_audit_round.log"] = $utf8.GetBytes(($again -join "`n")+"`n")
foreach ($key in $extra.Keys) { Assert-KilnContent $key $extra[$key] }
foreach ($key in $extra.Keys) {
    Set-KilnNewPayload $base $key $extra[$key]
    $material[$key]=$extra[$key]
}
$out = @()
[string[]]$keys = $material.Keys
[array]::Sort($keys,[StringComparer]::Ordinal)
foreach ($key in $keys) {
    $entry = Get-KilnEntry $base $key
    if ($entry.sha256 -cne (Get-KilnFileDigest $material[$key])) {throw "封版前内容改变 $key"}
    $out += $entry
}
if (@(Get-ChildItem -LiteralPath $base -File -Force -Recurse).Count -ne $out.Count) {throw '封版前出现未登记内容'}
$proof = @()
foreach ($name in $modes) {
    $proof += [ordered]@{name=$name;scope='独立无窗口';status='passed';marker=(Get-KilnMarker $name);proof="$folder/19_$name.log";restored_proof="$folder/19_${name}_round.log"}
}
$proof += [ordered]@{name='audit';scope='引用、工程与日志摘要';status='passed';proof="$folder/19_audit.log";restored_proof="$folder/19_audit_round.log"}
$proof += [ordered]@{name='restore';scope='分卷核对及空目录还原';status='passed';proof="$folder/19_roundtrip.log"}
$ready = [ordered]@{
    contract='GT-D1.0';owner='19_emberkiln';version=$version;entry='res://districts/glass_deep/19_emberkiln/module.tscn';depends_on=@()
    title='赤瓮火庭 · 千灶地海';demo='res://19_demo/19_demo.tscn';engine=$first.engine
    scope='独立可运行源件与无窗口实测，待总控接验';project_sha256=$first.project_sha256
    files=$out;tests=$proof;pending=@(
        '总控排期执行重型导入、Compatibility 图形后端着色器编译及实际窗口试玩。',
        '远中近、明暗、高低档、逆光、急转的真实渲染与人工复核，检查轮廓、色调、材质和遮挡。',
        '获准的外部角色、骨骼、握持动作、手碗接触和面部可读性。当前仅托盘、接触几何与挂点矩阵。',
        '实体触屏、手柄、目标设备字体与小屏可读性，扬声器及手机外放听感、循环和延迟。',
        'GPU 长测、真实帧时间、显存、全进程峰值和设备性能结论。',
        '邻区双侧实接、正式世界变换、存档层接入、收件与总装均待总控。未上传或发布。'
    )
    volumes=$indexFile;guide='sources/19_接入与复验.md';evidence='proof/19_验收.md';licenses='licenses/19_来源与授权.md'
    external_assets=[ordered]@{acquired=0;instantiated=0;integrated=0}
}
$readyBytes = $utf8.GetBytes((ConvertTo-Json -InputObject $ready -Depth 15)+"`n")
Assert-KilnContent 'ready.json' $readyBytes
Write-KilnNewFile $readyPath $readyBytes
Write-Output "最后写入 ready.json · $($out.Count) 项，$($readyBytes.Length) 字节，SHA-256 $(Get-KilnFileDigest $readyBytes)"
