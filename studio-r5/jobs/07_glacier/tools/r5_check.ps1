param([switch]$Before, [switch]$ProbeOnly)
$ErrorActionPreference = 'Stop'
$job = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$engine = (Resolve-Path -LiteralPath (Join-Path $job '../../../../../.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe')).Path
$tag = if ($Before) { 'before' } else { 'after' }
$out = Join-Path $job "evidence/r5/$tag"
$box = Join-Path $job "test_runs/$tag"
$res = Join-Path $box 'project'
$rel = 'districts/glass_tide/modules/07_glacier'
$mod = Join-Path $res $rel
foreach ($folder in $out, $box, $mod, "$res/scripts", "$box/private") {
    [void][IO.Directory]::CreateDirectory($folder)
}
Copy-Item -LiteralPath "$job/project/project.godot","$job/project/main.tscn" -Destination $res -Force
Copy-Item -LiteralPath "$job/terrain" -Destination $box -Recurse -Force
Get-ChildItem -LiteralPath "$job/project/scripts" -Filter '*.gd' | Copy-Item -Destination "$res/scripts" -Force
if ($Before) {
    [IO.Compression.ZipFile]::ExtractToDirectory("$job/R5_prechange_07_glacier.zip", $mod, $true)
} else {
    Get-ChildItem -LiteralPath "$job/project/$rel" -File | Copy-Item -Destination $mod -Force
}
foreach ($key in 'APPDATA','LOCALAPPDATA','TMP','TEMP','XDG_DATA_HOME','XDG_CACHE_HOME','XDG_CONFIG_HOME') {
    [Environment]::SetEnvironmentVariable($key,"$box/private",'Process')
}
$cases = if ($ProbeOnly) { 'probe_r5' } else { 'check_glacier','check_tiles','probe_r5' }
foreach ($case in $cases) {
    $extra = if ($Before) { 'before' } else { 'after' }
    $result = & $engine --headless --single-threaded-scene --path $res --script "res://scripts/$case.gd" --quit-after 120 -- $extra 2>&1
    $code = $LASTEXITCODE
    $result | Tee-Object -FilePath "$out/$case.log"
    if ($code -ne 0 -or ($result -match 'ERROR:') -or -not ($result -match '07_glacier .*failures=0')) {
        throw "07_glacier failed: $case"
    }
}
