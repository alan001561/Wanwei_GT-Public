param()
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
if((Split-Path -Leaf $root) -ne '37_carvedbeam'){throw '仅从本组工作根验证备卷副本。'}
$stage=Get-Content -LiteralPath (Join-Path $root '_local\37_delivery_stage.json') -Raw -Encoding utf8 | ConvertFrom-Json
if($stage.group -notmatch '^37_work_R5\.37\.1_\d{3}$'){throw '分卷批次错误'}
$dir=Join-Path $root ('_local\'+$stage.group)
$copy=Join-Path $dir 'copy'
$parts=Join-Path $dir 'parts'
foreach($location in @($dir,$copy,$parts)){
    $p=(Resolve-Path -LiteralPath $location).Path
    if(!$p.StartsWith($root+'\_local\',[StringComparison]::OrdinalIgnoreCase)){throw '还原目录越界'}
    if((Get-Item -LiteralPath $location).Attributes -band [IO.FileAttributes]::ReparsePoint){throw '还原目录不能是链接'}
}
if((Test-Path -LiteralPath (Join-Path $copy 'project\.godot')) -or (Test-Path -LiteralPath (Join-Path $copy 'project\tests\.37_output'))){throw '本次需使用刚从分卷重组的干净副本。'}
$launcher=Join-Path $copy 'sources\tools\37_local.ps1'
if((Get-FileHash -LiteralPath $launcher -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath (Join-Path $PSScriptRoot '37_local.ps1') -Algorithm SHA256).Hash){throw '还原的本地启动器摘要与原件不符'}
$script:data=@()
function Invoke-CarvedBeamRestoredTest {
    param([string]$Id,[string[]]$Options,[string]$Expected)
    Write-Output "37 还原复验 $Id"
    $log="37_clean_$Id.log"
    $raw=@(& $launcher godot @Options 2>&1 | ForEach-Object { $_.ToString().Replace($copy,'.') })
    $code=$LASTEXITCODE
    $raw | Set-Content -LiteralPath (Join-Path $parts $log) -Encoding utf8
    $text=$raw -join "`n"
    $raw | Select-Object -Last 2
    if($code -ne 0 -or $text -match 'SCRIPT ERROR|ERROR:|Traceback|✘|Parse Error' -or $text -notmatch $Expected){
        throw "还原复跑失败 $Id"
    }
    $script:data+=[ordered]@{id=$Id;exit=$code;arguments=$Options;log=$log}
}
Invoke-CarvedBeamRestoredTest 'import' @('--import') 'Godot Engine'
Invoke-CarvedBeamRestoredTest 'verify' @('--script','res://tests/verify.gd') '37 结果 30/30'
Invoke-CarvedBeamRestoredTest 'live' @('--fixed-fps','60','--script','res://tests/37_live.gd') '通过 true'
Invoke-CarvedBeamRestoredTest 'edges' @('--script','res://tests/37_edges.gd') '临界检查 15/15'
Invoke-CarvedBeamRestoredTest 'cameras' @('--script','res://tests/37_capture.gd') '实际图片 0'
Invoke-CarvedBeamRestoredTest 'guest' @('--quit-after','15','--','--guest') 'Godot Engine'
$report=Get-Content -LiteralPath (Join-Path $copy 'project\tests\.37_output\37_report.json') -Encoding utf8 -Raw | ConvertFrom-Json
$proof=[ordered]@{owner='37_carvedbeam';source='分卷逐项重组到空目录';headless=$true;index_sha256=$stage.index_sha256;runs=$script:data;
    engine=$report.engine;discrete_metres=$report.details.paths.distinct_m;input=$report.input_events;fixed_steps=$report.fixed_steps;floor_mismatch=$report.floor_mismatch}
$proof | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $parts '37_clean.json') -Encoding utf8
Write-Output '37 分卷的独立还原复验全部通过。'
