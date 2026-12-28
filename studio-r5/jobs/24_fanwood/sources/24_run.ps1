param(
    [ValidateSet('probe','verify','import','smoke','pack','walk','audio','check','input','bench','schema','art','sight','motor','map','proof','reload','night')]
    [string]$Step = 'verify',
    [string]$ToolsRoot = '',
    [string]$Runner = '',
    [string]$Target = '',
    [switch]$Record
)
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new($false)
$group = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if ($ToolsRoot -eq '') { $ToolsRoot=Join-Path $group '../../../../../.tools' }
if ($Runner -eq '') { $Runner=Join-Path $ToolsRoot 'godot-4.8/Godot_v4.8-stable_win64_console.exe' }
$Runner=(Resolve-Path -LiteralPath $Runner).Path
$scratch=Join-Path $group '.scratch'
$project=Join-Path $group 'project'
foreach($d in @('local','roaming','temp','engine','logs')) {
    [void][System.IO.Directory]::CreateDirectory((Join-Path $scratch $d))
}
$env:TEMP=Join-Path $scratch 'temp'
$env:TMP=$env:TEMP
$env:APPDATA=Join-Path $scratch 'roaming'
$env:LOCALAPPDATA=Join-Path $scratch 'local'
# 独立便携模式只在本组暂存运行副本，禁止碰原工具目录和用户编辑器环境。
$portable=Join-Path $scratch 'engine'
$exe=Join-Path $portable ([System.IO.Path]::GetFileName($Runner))
$bin=$Runner.Replace('_console.exe','.exe')
foreach ($path in @($Runner,$bin) | Select-Object -Unique) {
    $to=Join-Path $portable ([System.IO.Path]::GetFileName($path))
    if (!(Test-Path -LiteralPath $to) -or (Get-Item -LiteralPath $to).Length -ne (Get-Item -LiteralPath $path).Length) {
        Copy-Item -LiteralPath $path -Destination $to
    }
}
if (!(Test-Path -LiteralPath (Join-Path $portable '_sc_'))) {
    [void](New-Item -ItemType File -Path (Join-Path $portable '_sc_'))
}
$arguments=@('--headless','--path',$project,'--log-file',(Join-Path $scratch "logs/24_$Step.log"))
switch($Step) {
    'import' { $arguments+='--import' }
    'smoke'  { $arguments+=@('--quit-after','18','--','--guest','--24-test') }
    'check'  { $arguments+=@('--check-only','--script',$Target) }
    'verify' { $arguments+=@('--script','res://tests/verify.gd') }
    default  { $arguments+=@('--script',"res://tests/24_$Step.gd") }
}
$data=& $exe @arguments 2>&1
$exit=$LASTEXITCODE
$report=($data | ForEach-Object { "$_".Replace($group,'[24_fanwood]').Replace($env:USERPROFILE,'[local]') }) -join "`n"
if ($Record) {
    [void][System.IO.Directory]::CreateDirectory((Join-Path $group 'proof'))
    [System.IO.File]::WriteAllText((Join-Path $group "proof/24_$Step.log"),$report+"`n",[Text.UTF8Encoding]::new($false))
}
Write-Output $report
if ($report -match '(?m)(SCRIPT ERROR:|ERROR:|Parse Error:|Failed to load script)') { exit 1 }
exit $exit
