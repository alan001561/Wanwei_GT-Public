param(
    [ValidateSet('baseline','verify')][string]$Phase = 'verify',
    [string]$Engine,
    [ValidateSet(4,8,16)][int]$Step = 8,
    [switch]$WithoutStreetSurvey
)
$ErrorActionPreference = 'Stop'
$job = (Get-Item -LiteralPath "$PSScriptRoot/../..").FullName
$workspace = (Get-Item -LiteralPath "$job/../../../../..").FullName
if (!$Engine) { $Engine = Join-Path $workspace '.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe' }
$Engine = (Get-Item -LiteralPath $Engine).FullName
$source = Join-Path $job 'project'
$module = 'districts/glass_tide/modules/02_harbor'
$frozen = Join-Path $PSScriptRoot 'frozen'
$project = $source
if ($Phase -eq 'baseline') {
    $project = $frozen
    if (!(Test-Path -LiteralPath "$frozen/project.godot")) {
        if ((Get-FileHash -LiteralPath "$source/$module/harbor_module.gd").Hash -ne
            '037432A02AE53833C653A28BCDF54D6DCC818C056BE03E56B5AFF15F26CD1145') {
            throw 'Only the original R5 snapshot can seed the baseline.'
        }
        [IO.Directory]::CreateDirectory("$frozen/$module") | Out-Null
        Get-ChildItem -LiteralPath "$source/$module" -File | ForEach-Object {
            [IO.File]::Copy($_.FullName,"$frozen/$module/$($_.Name)",$false)
        }
        [IO.File]::Copy("$source/project.godot","$frozen/project.godot",$false)
    }
}
$evidence = Join-Path $job 'evidence/r5'
$localData = Join-Path $PSScriptRoot 'local'
foreach ($dir in @($evidence,$localData)) { [IO.Directory]::CreateDirectory($dir) | Out-Null }
$stem = "$evidence/$Phase-$Step"
$streets = [IO.Path]::GetFullPath("$job/../03_streets/project/districts/glass_tide/modules/03_streets")
if ($WithoutStreetSurvey -or !(Test-Path -LiteralPath "$streets/buildings.json")) { $streets = '-' }
$options = @('--headless','--audio-driver','Dummy','--path',"`"$project`"",
    '--log-file',"`"$stem.log`"",'--script',"`"$PSScriptRoot/inspect.gd`"",
    '--',$Phase,$Step,"`"$stem.json`"","`"$streets`"")
$started = [DateTime]::UtcNow
$process = Start-Process -FilePath $Engine -ArgumentList $options -WorkingDirectory $project `
    -WindowStyle Hidden -PassThru -Environment @{APPDATA=$localData;LOCALAPPDATA=$localData;TEMP=$localData;TMP=$localData} `
    -RedirectStandardError "$stem.stderr.txt" -RedirectStandardOutput "$stem.stdout.txt"
if (!$process.WaitForExit(55000)) {
    $process.Kill()
    throw '02 test exceeded its 55 s isolated budget.'
}
$process.WaitForExit()
Get-Content -LiteralPath "$stem.stdout.txt","$stem.stderr.txt" -Encoding UTF8
if ($process.ExitCode -ne 0 -or !(Test-Path -LiteralPath "$stem.json") -or
    (Select-String -LiteralPath "$stem.log","$stem.stderr.txt" -Pattern 'ERROR:|SCRIPT ERROR:')) {
    throw "02 test did not complete cleanly: $($process.ExitCode)"
}
$report = Get-Content -LiteralPath "$stem.json" -Raw -Encoding UTF8 | ConvertFrom-Json
if ((Get-Item -LiteralPath "$stem.json").LastWriteTimeUtc -lt $started.AddSeconds(-1) -or
    $report.phase -ne $Phase -or $report.step_m -ne $Step -or (!$report.passed -and $Phase -eq 'verify')) {
    throw '02 stale or mismatched result'
}
foreach ($item in (Get-ChildItem -LiteralPath "$project/$module" -File -Exclude '*.uid')) {
    if ($report.sources.($item.Name) -ne (Get-FileHash -LiteralPath $item.FullName).Hash) {
        throw "02 changed during the test: $($item.Name)"
    }
}
foreach ($item in @('terrain_profile.gd','pads.json','route.json','waterways.json','module.tscn','reef_life.gd','reef_life.gdshader')) {
    if ($report.sources.$item -ne (Get-FileHash -LiteralPath "$frozen/$module/$item").Hash) {
        throw "02 protected source changed: $item"
    }
}
