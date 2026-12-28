param(
    [ValidateSet('probe','verify','smoke','views','all')][string]$Case='verify',
    [string]$GodotPath,
    [switch]$Received
)
$ErrorActionPreference='Stop'
$job=Split-Path -Parent $PSScriptRoot
$project=Join-Path $job 'project'
$evidence=Join-Path $PSScriptRoot 'evidence'
$sandbox=Join-Path $PSScriptRoot 'sandbox'
if (!$GodotPath) {
    $GodotPath=Join-Path $job '..\..\..\..\..\.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
}
$engine=(Resolve-Path -LiteralPath $GodotPath).Path
if ($Case -eq 'all') {
    if ($Received) { throw '整套测试自动包含旧版对照，无须添加 -Received。' }
    foreach ($mode in 'probe','views') {
        & $PSCommandPath -Case $mode -Received -GodotPath $engine
    }
    foreach ($mode in 'probe','smoke','verify','views') {
        & $PSCommandPath -Case $mode -GodotPath $engine
    }
    $old=Get-Content -LiteralPath (Join-Path $evidence 'received_probe.log') -Encoding utf8 | Where-Object {$_ -like '旧挂点=*'}
    $new=Get-Content -LiteralPath (Join-Path $evidence 'r5_probe.log') -Encoding utf8 | Where-Object {$_ -like '旧挂点=*'}
    if (!$old -or $old -ne $new) {throw '接收版挂点不一致'}
    & (Join-Path $PSScriptRoot 'r5_manifest.ps1')
    return
}
foreach ($dir in @($sandbox,$evidence)) {
    [void][IO.Directory]::CreateDirectory($dir)
}
if ($Received) {
    if ($Case -notin @('probe','views')) { throw '旧版只做基线对照。' }
    $template=Join-Path $sandbox 'received'
    if (!(Test-Path -LiteralPath $template)) {
        Expand-Archive -LiteralPath (Join-Path $PSScriptRoot 'received_r5.zip') -DestinationPath $template
        $target=Join-Path $template 'districts/glass_tide/modules'
        [void][IO.Directory]::CreateDirectory($target)
        Copy-Item -LiteralPath (Join-Path $template '04_rooms') -Destination $target -Recurse
    }
    $project=$template
}
$tag=if($Received){"received_$Case"}else{"r5_$Case"}
$script=Join-Path $PSScriptRoot 'r5_headless.gd'
$arguments=@('--headless','--audio-driver','Dummy','--single-threaded-scene','--disable-crash-handler',
    '--path',$project,'--fixed-fps','60','--quit-after','1500','--script',$script,'--',$Case,$evidence)
$psi=[Diagnostics.ProcessStartInfo]::new($engine)
$psi.WorkingDirectory=$sandbox
$psi.UseShellExecute=$false
$psi.CreateNoWindow=$true
$psi.RedirectStandardOutput=$true
$psi.RedirectStandardError=$true
$psi.StandardOutputEncoding=[Text.Encoding]::UTF8
$psi.StandardErrorEncoding=[Text.Encoding]::UTF8
foreach ($key in 'APPDATA','LOCALAPPDATA','TEMP','TMP') { $psi.Environment[$key]=$sandbox }
foreach ($argument in $arguments) { $psi.ArgumentList.Add($argument) }
$proc=[Diagnostics.Process]::Start($psi)
$stdout=$proc.StandardOutput.ReadToEndAsync()
$stderr=$proc.StandardError.ReadToEndAsync()
$proc.WaitForExit()
$report=$stdout.Result+$stderr.Result
[IO.File]::WriteAllText((Join-Path $evidence "$tag.log"),$report,[Text.UTF8Encoding]::new($false))
$report
if ($proc.ExitCode -ne 0 -or $report -match 'ERROR:|\bFAIL\b' -or $report -notmatch "R5 $Case PASS|ROOM_SMOKE PASS") {
    throw "$tag 未通过，请查看原始输出。"
}
