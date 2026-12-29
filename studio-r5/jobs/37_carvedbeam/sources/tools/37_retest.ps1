param([switch]$WithSources)
$ErrorActionPreference='Stop'
$base=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
if(Test-Path -LiteralPath (Join-Path $base 'ready.json')){throw '请在独立还原的副本中复跑，交件保持只读。'}
$tool=Join-Path $PSScriptRoot '37_local.ps1'
$logFolder=Join-Path $base 'proof\logs'
$outputs=Join-Path $base 'project\tests\.37_output'
$private=Join-Path $base '_local'
foreach($folder in @($logFolder,$private)){
    $null=New-Item -Path $folder -ItemType Directory -Force
}

function Invoke-CarvedBeamCheck {
    param([string]$Name,[string]$Type,[string[]]$CommandArgs,[string]$Success='')
    $fileName="37_$Name.log"
    $log=Join-Path $logFolder $fileName
    $raw=Join-Path $private $fileName
    Write-Output "37 正在核验 $Name"
    $timer=[Diagnostics.Stopwatch]::StartNew()
    $before=Get-Location
    $cmdOutput=@(& $tool $Type @CommandArgs 2>&1 | ForEach-Object { $_.ToString() })
    $status=$LASTEXITCODE
    $timer.Stop()
    if((Get-Location).Path -ne $before.Path){throw "工作目录未还原 $Name"}
    $cmdOutput | Set-Content -LiteralPath $raw -Encoding utf8
    $clean=@($cmdOutput | ForEach-Object { $_.Replace($base,'.') -replace '[A-Za-z]:\\Users\\blender\\git\\blender-v450\\blender.git\\','[编译目录]\' })
    $clean | Set-Content -LiteralPath $log -Encoding utf8
    $text=$clean -join "`n"
    if($status -ne 0 -or $text -match 'SCRIPT ERROR|ERROR:|Traceback|✘|Parse Error|Error in sitecustomize' -or ($Success -and $text -notmatch $Success)){
        $clean | Select-Object -First 15
        throw "第 37 组复跑在 $Name 中断。退出码 $status"
    }
    $script:runs+=[ordered]@{id=$Name;exit=$status;seconds=[math]::Round($timer.Elapsed.TotalSeconds,3);log="logs/$fileName"}
    $clean | Select-Object -Last 2
}

$script:runs=@()
if($WithSources){
    Invoke-CarvedBeamCheck 'versions' 'version' @() 'Blender'
    Invoke-CarvedBeamCheck 'blender_read' 'blender' @('--python','sources/craft/37_blender.py','--','--check37') '37_READBACK 294'
    Invoke-CarvedBeamCheck 'exchange' 'blender' @('--python','sources/tools/37_exchange.py') '回转比对'
    Invoke-CarvedBeamCheck 'geometry' 'python' @('sources/tools/37_geometry_check.py') 'protrusions \[\]'
    Invoke-CarvedBeamCheck 'assembly' 'python' @('sources/tools/37_assembly_check.py') '装配问题 0'
    Invoke-CarvedBeamCheck 'shadow' 'python' @('sources/tools/37_shadow_check.py') '墙面探针'
}
Invoke-CarvedBeamCheck 'import_raw' 'godot' @('--import') 'Godot Engine'
Invoke-CarvedBeamCheck 'probe' 'godot' @('--script','res://tests/37_probe.gd') '模块加载'
Invoke-CarvedBeamCheck 'verify_raw' 'godot' @('--script','res://tests/verify.gd') '37 结果 30/30'
Invoke-CarvedBeamCheck 'live' 'godot' @('--fixed-fps','60','--script','res://tests/37_live.gd') '通过 true'
Invoke-CarvedBeamCheck 'edges' 'godot' @('--script','res://tests/37_edges.gd') '临界检查 15/15'
Invoke-CarvedBeamCheck 'cameras' 'godot' @('--script','res://tests/37_capture.gd') '实际图片 0'
Invoke-CarvedBeamCheck 'guest_headless' 'godot' @('--quit-after','15','--','--guest') 'Godot Engine'
Invoke-CarvedBeamCheck 'track' 'python' @('sources/tools/37_track_check.py','--fresh') '实到轨迹复算'
if($WithSources){
    Invoke-CarvedBeamCheck 'route' 'godot' @('--script','res://tests/37_route.gd') '实走 true'
    Invoke-CarvedBeamCheck 'thresholds' 'godot' @('--script','res://tests/37_thresholds.gd') '门槛测试 true'
    Invoke-CarvedBeamCheck 'optional' 'godot' @('--script','res://tests/37_optional.gd') '六坊往返 true'
    Invoke-CarvedBeamCheck 'seams' 'godot' @('--script','res://tests/37_seamprobe.gd') '"restored":true'
}
foreach($name in @('report.json','checkpoints.json','path_trace.csv','track_readback.json','live.json','edges.json','cameras.json')){
    $out=Join-Path $outputs "37_$name"
    if(!(Test-Path -LiteralPath $out -PathType Leaf)){throw "缺少本轮证据 $name"}
    Copy-Item -LiteralPath $out -Destination (Join-Path $base "proof\37_$name") -Force
}
$summary=[ordered]@{owner='37_carvedbeam';headless=$true;source_checks=[bool]$WithSources;tests=$script:runs}
ConvertTo-Json -InputObject $summary -Depth 8 | Set-Content -LiteralPath (Join-Path $base 'proof\37_retest.json') -Encoding utf8
Write-Output ("37 无窗口命令全部结束，共 "+$script:runs.Count+" 组。没有采集 GPU 帧或真实图片。")
