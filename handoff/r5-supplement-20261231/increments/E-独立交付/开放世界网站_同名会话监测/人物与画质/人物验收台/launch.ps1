param([ValidateSet('tanghulu_winter','tanghulu_spring','youtiao','hongshu','guokui','zongzi','lvdou','taohua','ciba','guihua','tangyuan','hetao','xueli','tuanzi','tangou')][string]$Actor='tangyuan',[ValidateSet('Model','Gaze','Light')][string]$Comparison='Model',[switch]$Check)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $PSScriptRoot).Path
$project=Join-Path $env:USERPROFILE 'Documents\ChatGPT\开放世界网站'
$engine=Join-Path $project '.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
$source=Join-Path $project '.worktrees\gt-candidate'
if ((-not (Test-Path -LiteralPath $engine -PathType Leaf)) -or (-not (Test-Path -LiteralPath (Join-Path $source 'jobs\17_characters') -PathType Container))) {throw '本机项目入口或 Godot 4.8 未就绪。'}
if (-not $root.StartsWith('E:\') -or (Get-Item -LiteralPath $root).LinkType) {throw '验收台仅在本机 E 盘的独立目录运行。'}
$volume=[IO.DriveInfo]::new('E')
$remaining=$volume.AvailableFreeSpace-[Math]::Max([double](50GB),.15*$volume.TotalSize)
if ($remaining -lt 4GB -or [IO.DriveInfo]::new('C').AvailableFreeSpace -lt 110GB) {throw '本机接近存储保护线，先保留当前记录。'}
$mem=Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Memory -Property AvailableMBytes,CommitLimit,CommittedBytes
if ($mem.AvailableMBytes -lt 1536 -or ([long]$mem.CommitLimit-[long]$mem.CommittedBytes) -lt 2GB) {throw '内存余量不足，稍后再试。'}
$private=Join-Path (Split-Path -Parent $root) '验收台记录'
$runtime=Join-Path $private 'runtime'
foreach ($dest in @($private,$runtime)) {
    if (-not (Test-Path -LiteralPath $dest)) {New-Item -Path $dest -ItemType Directory | Out-Null}
    if ((Get-Item -LiteralPath $dest).LinkType) {throw '验收台记录不能重定向。'}
}
foreach ($k in @('APPDATA','LOCALAPPDATA','TEMP','TMP','TMPDIR','XDG_CACHE_HOME','XDG_CONFIG_HOME','XDG_DATA_HOME')) { [Environment]::SetEnvironmentVariable($k,$runtime,'Process') }
$env:WANWEI_REVIEW_SOURCE=$source
$env:WANWEI_REVIEW_ACTOR=$Actor
$env:WANWEI_REVIEW_MODE=@{Model='0';Gaze='1';Light='2'}[$Comparison]
$env:__GL_SHADER_DISK_CACHE='0'
$env:CUDA_CACHE_DISABLE='1'
$reportPath=Join-Path $private ('review-'+$Actor+'-'+$Comparison+'.log')
$arguments=@('--path',$root,'--audio-driver','Dummy','--log-file',$reportPath)
if ($Check) {$arguments+=@('--headless','--fixed-fps','30','--quit-after','240','--','--audit')}
else {$arguments+=@('--resolution','1152x720')}
& $engine @arguments
$code=$LASTEXITCODE
if($Check -and $code -eq 0){
    if(-not (Test-Path -LiteralPath $reportPath -PathType Leaf)){throw '没有收到验收台的检查记录。'}
    $text=Get-Content -LiteralPath $reportPath -Raw -Encoding UTF8
    if(-not $text.Contains('REVIEW_PASS actor='+$Actor+' ') -or $text.Contains('ERROR:') -or $text.Contains('REVIEW_FAIL')){throw '验收台未能确认全部检查通过，请查看本机记录。'}
}
exit $code
