param([string]$Blender='', [switch]$SaveMother)
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$base=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if(-not $Blender) {
    $Blender=(Resolve-Path -LiteralPath (Join-Path $base '../../../../../.tools/blender-4.5.16/blender-4.5.16-windows-x64/blender.exe')).Path
}
$tmp=Join-Path $base '.run21/blender'
[void][IO.Directory]::CreateDirectory($tmp)
$start=[Diagnostics.ProcessStartInfo]::new()
$start.FileName=$Blender
$start.WorkingDirectory=$base
$start.UseShellExecute=$false
$start.CreateNoWindow=$true
$start.RedirectStandardOutput=$true
$start.RedirectStandardError=$true
$start.StandardOutputEncoding=[Text.UTF8Encoding]::new($false)
$start.StandardErrorEncoding=$start.StandardOutputEncoding
foreach($key in @('TEMP','TMP','HOME','APPDATA','LOCALAPPDATA','BLENDER_USER_CONFIG','BLENDER_USER_SCRIPTS','BLENDER_USER_DATAFILES','BLENDER_USER_RESOURCES','XDG_CACHE_HOME')){
    $start.Environment[$key]=$tmp
}
$start.Environment['PYTHONDONTWRITEBYTECODE']='1'
$start.Environment['PYTHONIOENCODING']='utf-8'
foreach($arg in @('--background','--factory-startup','--disable-autoexec','--threads','1','--python-exit-code','1','--python','sources/21_workshop.py','--')){ $start.ArgumentList.Add($arg) }
if($SaveMother) {$start.ArgumentList.Add('--save21')}
$child=[Diagnostics.Process]::Start($start)
$out=$child.StandardOutput.ReadToEndAsync()
$err=$child.StandardError.ReadToEndAsync()
$child.WaitForExit()
$log=($out.Result+$err.Result).Replace($base,'<21_mossdelta>')
Write-Output $log
if ($child.ExitCode -ne 0 -or $log -notmatch "21_WORKSHOP_OK"){exit 1}
