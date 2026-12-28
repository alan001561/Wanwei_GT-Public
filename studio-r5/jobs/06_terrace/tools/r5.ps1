param(
    [ValidateSet('baseline','verify','survey','views','walk','smoke')][string]$Stage = 'verify',
    [string]$Godot
)
$ErrorActionPreference = 'Stop'
$job = Split-Path -Parent $PSScriptRoot
$project = Join-Path $job 'project'
$out = Join-Path $job 'build/r5'
if (!$Godot) { $Godot = Join-Path $job '../../../../../.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe' }
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$local = Join-Path $out 'local'
[void][IO.Directory]::CreateDirectory($local)
$utf8 = [Text.UTF8Encoding]::new($false)
$record = Join-Path $out "$Stage.log"
if ($Stage -eq 'baseline' -and (Test-Path -LiteralPath $record)) { throw '原版已有记录，不能覆盖。' }
$stamp = [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss-fff')
$run = Join-Path $out "$Stage-$stamp.log"
function Run-Headless([string]$script, [string]$marker) {
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $Godot
    $start.WorkingDirectory = $job
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = $utf8
    $start.StandardErrorEncoding = $utf8
    foreach ($name in 'APPDATA','LOCALAPPDATA','TEMP','TMP') { $start.Environment[$name] = $local }
    $argv = @('--headless','--disable-crash-handler','--path',$project,'--fixed-fps','60')
    if ($script) {
        $argv += @('--script',"res://scripts/$script.gd",'--quit-after','54000','--',$Stage)
    } else { $argv += @('--quit-after','3') }
    foreach ($a in $argv) { $start.ArgumentList.Add($a) }
    $proc = [Diagnostics.Process]::Start($start)
    $stdout = $proc.StandardOutput.ReadToEndAsync()
    $stderr = $proc.StandardError.ReadToEndAsync()
    $proc.WaitForExit()
    $text = $stdout.Result + $stderr.Result
    [IO.File]::AppendAllText($run,"[$Stage $script] exit=$($proc.ExitCode)`n" + $text, $utf8)
    Write-Output $text
    if ($proc.ExitCode -ne 0 -or !$text.Contains($marker) -or $text -match 'SCRIPT ERROR|ERROR:|FAILED') {
        throw "未通过，见 $run"
    }
}
if ($Stage -eq 'baseline' -and !(Test-Path -LiteralPath "$out/before.zip")) {
    [IO.Compression.ZipFile]::CreateFromDirectory($project,"$out/before.zip")
}
if ($Stage -in 'baseline','verify') {
    Run-Headless 'check_terrace' '06_terrace CHECKS PASSED'
}
if ($Stage -in 'baseline','survey','verify') {
    Run-Headless 'survey_r5' '06 地表勘验结束'
}
if ($Stage -in 'walk','verify') { Run-Headless 'walk_r5' '06 双向行走通过' }
if ($Stage -in 'views','verify') { Run-Headless 'views_r5' '06 机位检查完成' }
if ($Stage -in 'smoke','verify') { Run-Headless '' '06_terrace smoke | anchors=' }
[IO.File]::Copy($run,$record,$true)
