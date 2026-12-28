param(
    [string]$ProjectTools='',
    [string]$Worker='',
    [string]$Interpreter='',
    [string]$BlenderExe='',
    [switch]$Record,
    [switch]$ReadSource
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '26_env.ps1') -ProjectTools $ProjectTools -Worker $Worker
if ($Interpreter) { $Python=$Interpreter }
if ($BlenderExe) { $Blender=$BlenderExe }
if (!(Test-Path -LiteralPath $Godot -PathType Leaf)) { throw '缺少本地 Godot，可用 -Worker 指向隔离引擎。' }
if (!$Python -or !(Test-Path -LiteralPath $Python -PathType Leaf)) { throw '缺少带 NumPy 的 Python，可用 -Interpreter 指定。' }
$where = if ($Record) { Join-Path $Base 'proof/实测' } else { Join-Path $LocalArea ('validation/复测_'+[guid]::NewGuid().ToString('N').Substring(0,8)) }
New-Item -ItemType Directory -Force -Path $where | Out-Null
$utf8=[Text.UTF8Encoding]::new($false)
$outcomes=[Collections.Generic.List[object]]::new()
function Invoke-Salt26Check {
    param([string]$Label,[string]$Exe,[string[]]$Arguments,[string]$Finish,[string]$Suffix='txt')
    $watch=[Diagnostics.Stopwatch]::StartNew()
    $lines = @(& $Exe @Arguments 2>&1 | ForEach-Object { $_.ToString() })
    $code=$LASTEXITCODE
    $watch.Stop()
    $result=($lines -join "`n").Replace($Base+'\','').Replace($Base+'/','')
    $result=$result -replace '\x1b\[[0-9;]*[A-Za-z]',''
    if ($result -match '(?i)[a-z]:[\\/](users|windows|program files)[\\/]') { throw "$Label 需先移除机器路径，未写证据" }
    $name="26_$Label.$Suffix"
    [IO.File]::WriteAllText((Join-Path $where $name),$result+"`n",$utf8)
    if ($code -ne 0 -or $result -match 'SCRIPT ERROR|ERROR:|WARNING:|Traceback \(most recent|Exception:|WinError|ERROR \[' -or $result -notmatch $Finish) {
        Write-Output $result
        throw "$Label 未完成，退出码 $code"
    }
    $outcomes.Add([ordered]@{名称=$Label;工具=[IO.Path]::GetFileName($Exe);参数=$Arguments;退出码=$code;记录=$name;耗时毫秒=$watch.ElapsedMilliseconds})
    Write-Output ("核对完成 · "+$Label+" · "+$watch.ElapsedMilliseconds+" ms")
    if ($Label -in @('同机位','无窗口量测','跨页短程')) {
        if ($result -notmatch 'res://(\.salt26_tests/26_(?:views|profile|road_probe)_\d+_\d+/26_(?:views|cpu|road)\.json)') {throw '缺取景或量测记录'}
        $from=Join-Path (Join-Path $Base 'project') $Matches[1]
        $trace=Get-Content -LiteralPath $from -Encoding UTF8 -Raw | ConvertFrom-Json
        if ($trace.失败.Count -ne 0) { throw '记录中存在失败项' }
        Copy-Item -LiteralPath $from -Destination (Join-Path $where "26_$Label.json") -Force
    }
}
Push-Location -LiteralPath $Base
try {
    Invoke-Salt26Check '引擎版本' $Godot @('--version') '4\.[0-9]+'
    Invoke-Salt26Check '解释器版本' $Python @('-B','-c','import sys,numpy;print("Python",sys.version.split()[0],"NumPy",numpy.__version__)') 'NumPy'
    Invoke-Salt26Check '运行库反读' $Python @('-B','sources/vault26.py') '"异常": \[\]' 'json'
    Invoke-Salt26Check '承托接触' $Python @('-B','sources/26_contact.py') '"异常": \[\]' 'json'
    if ($ReadSource) {
        Invoke-Salt26Check '独立复建' $Python @('-B','sources/26_rebuild_check.py') '"整库字节一致": true' 'json'
        $open=@('--background','--factory-startup','--disable-autoexec','--threads','1','sources/26_雪盐曲廊.blend','--python-exit-code','12','--python','sources/26_blender.py','--','--inspect26')
        Invoke-Salt26Check '母件回读' $Blender $open '26_母件回读'
    }
    $plain=@('--headless','--path','project')
    Invoke-Salt26Check '项目扫描' $Godot ($plain+@('--import')) '\[\s*DONE\s*\]'
    Invoke-Salt26Check '独立启动' $Godot ($plain+@('--quit-after','42','--','--guest')) '26_saltchime 独立试玩就绪'
    Invoke-Salt26Check '轻装启动' $Godot ($plain+@('--quit-after','42','--','--guest','--low','--touch')) '轻装 true'
    Invoke-Salt26Check '主验收' $Godot ($plain+@('--script','res://tests/verify.gd')) '26_saltchime 结束 · 失败 0 · 全量无窗口'
    Invoke-Salt26Check '静默混音' $Godot ($plain+@('--script','res://tests/verify.gd','--','--short','--audio-probe')) '26_saltchime 结束 · 失败 0 · 短测'
    Invoke-Salt26Check '同机位' $Godot ($plain+@('--script','res://tests/26_sights.gd')) '同机位核对 · .+ · 失败 0'
    Invoke-Salt26Check '跨页短程' $Godot ($plain+@('--script','res://tests/26_journey.gd')) '跨页无窗口短程 · .+ · 失败 0'
    Invoke-Salt26Check '无窗口量测' $Godot ($plain+@('--script','res://tests/26_profile.gd')) '26_saltchime 无窗口量测结束 · 失败 0'
    [IO.File]::WriteAllText((Join-Path $where '26_执行记录.json'),(ConvertTo-Json -InputObject $outcomes -Depth 6)+"`n",$utf8)
    Write-Output ("26 复测完成 · "+$outcomes.Count+" 项 · "+$where.Substring($Base.Length+1))
} finally {
    Pop-Location
}
