param(
    [ValidateSet('water','pack','verify','guest','import','probe','geometry','walk','input','module','audio','route','fresh','resume','reopen','live','distance','camera','recovery','views','map')]
    [string]$Task = 'verify',
    [string]$Godot = ''
)
$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if (!(Test-Path -LiteralPath (Join-Path $Root 'project/project.godot'))) {throw '缺少本组独立项目'}
if (!$Godot) {
    $Godot = Join-Path $Root '../../../../../.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'
    if (!(Test-Path -LiteralPath $Godot) -and ((Split-Path -Leaf (Split-Path -Parent $Root)) -in @('handoff','.local16'))) {
        $Godot = Join-Path $Root '../../../../../../../.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'
    }
    if (!(Test-Path -LiteralPath $Godot)) { $Godot = (Get-Command godot -CommandType Application).Source }
}
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$Box = Join-Path $Root '.local16'
$Evidence = Join-Path $Root 'proof/headless'
foreach ($dir in @($Box, $Evidence, (Join-Path $Box 'tmp'), (Join-Path $Box 'roaming'), (Join-Path $Box 'local'))) {
    [void][System.IO.Directory]::CreateDirectory($dir)
}
$start = [System.Diagnostics.ProcessStartInfo]::new()
$start.FileName = $Godot
$start.WorkingDirectory = $Root
$start.UseShellExecute = $false
$start.RedirectStandardOutput = $true
$start.RedirectStandardError = $true
$start.CreateNoWindow = $true
$start.StandardOutputEncoding = [System.Text.Encoding]::UTF8
$start.StandardErrorEncoding = [System.Text.Encoding]::UTF8
$start.EnvironmentVariables['APPDATA'] = Join-Path $Box 'roaming'
$start.EnvironmentVariables['LOCALAPPDATA'] = Join-Path $Box 'local'
$start.EnvironmentVariables['TEMP'] = Join-Path $Box 'tmp'
$start.EnvironmentVariables['TMP'] = Join-Path $Box 'tmp'
$args16 = '--headless --path project --log-file "' + (Join-Path $Box "16_${Task}.log") + '"'
switch ($Task) {
    'import' { $args16 += ' --import' }
    'verify' { $args16 += ' --script res://tests/verify.gd' }
    'guest'  { $args16 += ' --quit-after 18 -- --guest' }
    'live' { $args16 += ' --fixed-fps 60 --script res://tests/16_live_test.gd' }
    'camera' { $args16 += ' --fixed-fps 60 --script res://tests/16_camera_test.gd' }
    'views' { $args16 += ' --fixed-fps 60 --script res://tests/16_views_test.gd' }
    {$_ -in @('fresh','resume','reopen')} { $args16 += " --script res://tests/16_route_test.gd -- $Task" }
    'module' { $args16 += ' --quit-after 5 --scene res://districts/glass_deep/16_cloudwell/module.tscn' }
    'pack'   { $args16 += ' --script res://tests/16_pack.gd' }
    default  { $args16 += " --script res://tests/16_${Task}_test.gd" }
}
$start.Arguments = $args16
$proc = [System.Diagnostics.Process]::Start($start)
$stdout = $proc.StandardOutput.ReadToEndAsync()
$stderr = $proc.StandardError.ReadToEndAsync()
if (!$proc.WaitForExit(120000)) {
    $proc.Kill()
    throw '本次无窗口进程超时'
}
$result = $stdout.Result + $stderr.Result
$save = Join-Path $Evidence ('16_' + $Task + '.txt')
[System.IO.File]::WriteAllText($save, $result, [System.Text.UTF8Encoding]::new($false))
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Write-Output $result
if ($proc.ExitCode -ne 0 -or $result -match 'SCRIPT ERROR:|ERROR:|WARNING:|Parse Error:') {
    throw "无窗口检查 $Task 出现异常，退出码 $($proc.ExitCode)"
}
