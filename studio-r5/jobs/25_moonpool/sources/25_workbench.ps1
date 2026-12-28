param([string]$Blender="")
$ErrorActionPreference='Stop'
$home25=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if (!$Blender) { $Blender=Join-Path $home25 '../../../../../.tools/blender-4.5.16/blender-4.5.16-windows-x64/blender.exe' }
$psi=[Diagnostics.ProcessStartInfo]::new()
$psi.FileName=(Resolve-Path -LiteralPath $Blender).Path
$psi.WorkingDirectory=$home25
$psi.UseShellExecute=$false
$psi.CreateNoWindow=$true
$psi.WindowStyle=[Diagnostics.ProcessWindowStyle]::Hidden
$psi.RedirectStandardOutput=$true
$psi.RedirectStandardError=$true
$utf=[Text.UTF8Encoding]::new($false)
$psi.StandardOutputEncoding=$utf
$psi.StandardErrorEncoding=$utf
foreach ($v in @('TEMP','TMP','APPDATA','LOCALAPPDATA','BLENDER_USER_CONFIG','BLENDER_USER_SCRIPTS','BLENDER_USER_DATAFILES','BLENDER_USER_EXTENSIONS')) {
    $box=Join-Path $home25 ".local/bench/$v"
    [IO.Directory]::CreateDirectory($box) | Out-Null
    $psi.Environment[$v]=$box
}
$psi.Environment['PYTHONDONTWRITEBYTECODE']='1'
$psi.Environment['PYTHONIOENCODING']='utf-8'
foreach($item in @('--background','--factory-startup','--disable-autoexec','-noaudio','--threads','1','--python-exit-code','1','--python',(Join-Path $PSScriptRoot '25_bench.py'))) { $psi.ArgumentList.Add($item) }
$task=[Diagnostics.Process]::Start($psi)
$main=$task.StandardOutput.ReadToEndAsync()
$err=$task.StandardError.ReadToEndAsync()
$task.WaitForExit()
$text=($main.Result+$err.Result).Replace($home25,'<25_moonpool>').Replace($home25.Replace('\','/'),'<25_moonpool>')
[IO.File]::WriteAllText((Join-Path $home25 'proof/25_bench.log'),$text,$utf)
Write-Output $text
exit $task.ExitCode
