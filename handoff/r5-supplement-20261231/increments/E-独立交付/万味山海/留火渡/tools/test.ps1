param([Parameter(Mandatory=$true,Position=0)][string]$Case,[string]$Tag='', [switch]$Draw,[switch]$NormalStep,[string]$Size='1280x720',[int]$Limit=0,[string[]]$Options=@())
$ErrorActionPreference='Stop'
$base=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if ($Case -notmatch '^[a-z0-9_/]+$' -or $Tag -notmatch '^[a-zA-Z0-9_.-]*$') {throw '用例名或标签有误'}
$exe=Join-Path $base 'engine\Godot_v4.8-stable_win64_console.exe'
$env:APPDATA=Join-Path $base 'build\runtime';$env:LOCALAPPDATA=$env:APPDATA;$env:TEMP=Join-Path $base 'build\temp';$env:TMP=$env:TEMP
$env:PYTHONDONTWRITEBYTECODE='1'
$log=Join-Path $base ('验收\'+$Case.Replace('/','-')+$Tag+'.log')
$opts=@('--path',(Join-Path $base 'play'),'--log-file',$log,'--audio-driver','Dummy')
if ($Draw) { $opts+=@('--resolution',$Size,'--position','-13000,-13000','--disable-vsync') } else { $opts+='--headless' }
if ($Case -eq 'import') { $opts+=@('--import') } else {
 if ($Case -eq 'sound_check') { $opts+=@('--max-fps','120') } elseif (-not $NormalStep) { $opts+=@('--fixed-fps','60') }
 if ($Case -eq 'whole_story') { $opts+=@('--script',(Join-Path $PSScriptRoot 'whole_story.gd')) } elseif ($Case -ne 'play') { $opts+=@('--script',('res://voyage/'+$Case+'.gd')) }
}
if ($Limit -gt 0) { $opts+=@('--quit-after',[string]$Limit) }
if ($Options.Count) { $opts+='--';$opts+=$Options }
& $exe @opts
$code=$LASTEXITCODE
if ($code -ne 0) {exit $code}
if (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|ERROR:|^FATAL|ObjectDB instances leaked' -Quiet) {exit 1}
