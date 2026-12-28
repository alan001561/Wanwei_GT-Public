param(
    [ValidateSet("Original","Loaded","Legacy","Survey","Geometry","Walk","Views","All")]
    [string]$Case = "All",
    [string]$Engine = "",
    [switch]$Before
)
$ErrorActionPreference = 'Stop'
$job = Split-Path -Parent $PSScriptRoot
$work = Join-Path $job 'build/r5'
$project = Join-Path $job 'project'
$original = Join-Path $work 'baseline/project'
$loaded = Join-Path $work 'loaded/project'
if (!$Engine) {
    $Engine = Join-Path $job '../../../../../.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'
}
$Engine = (Resolve-Path -LiteralPath $Engine).Path
if ($Case -eq 'Original') {
    if (Test-Path -LiteralPath $original) { throw "Baseline already saved; refusing replacement." }
    $null = New-Item -ItemType Directory -Force -Path (Split-Path $original)
    Copy-Item -LiteralPath $project -Destination $original -Recurse
    $project = $original
} elseif ($Case -eq 'Loaded') {
    if (Test-Path -LiteralPath $loaded) { throw "Loaded baseline already saved; refusing replacement." }
    $null = New-Item -ItemType Directory -Force -Path (Split-Path $loaded)
    Copy-Item -LiteralPath $project -Destination $loaded -Recurse
    $project = $loaded
    $Before = $true
} elseif ($Before) {
    $project = (Resolve-Path $loaded).Path
}
$envNames = @('APPDATA','LOCALAPPDATA','TEMP','TMP')
$saved = @{}
try {
    foreach ($key in $envNames) {
        $saved[$key] = [Environment]::GetEnvironmentVariable($key,'Process')
        $dir = Join-Path $work "user/$key"
        $null = New-Item -ItemType Directory -Force -Path $dir
        [Environment]::SetEnvironmentVariable($key,$dir,'Process')
    }
    $checks = [ordered]@{
        Legacy = @("res://demo/validate_streets.gd","Godot headless validation: PASS")
        Survey = @("$PSScriptRoot/r5_survey.gd","R5_SURVEY_PASS")
        Geometry = @("$PSScriptRoot/r5_geometry.gd","R5_GEOMETRY_PASS")
        Walk = @("$PSScriptRoot/r5_walk.gd","R5_WALK_PASS")
        Views = @("$PSScriptRoot/r5_views.gd","R5_VIEWS_PASS")
    }
    $run = if ($Case -eq 'All') { $checks.Keys } elseif ($Case -in @('Original','Loaded')) { 'Legacy' } else { $Case }
    $tag = if ($Case -eq 'Original') { 'original' } elseif ($Before) { 'before' } else { 'after' }
    foreach ($name in $run) {
        $test = $checks[$name]
        $log = Join-Path $work "$tag-$name.log"
        $limit = if ($name -eq 'Walk') { '13000' } else { '120' }
        $arguments = @('--headless','--path',$project,'--log-file',$log,'--fixed-fps','60','--quit-after',$limit,'--script',$test[0],'--',$tag)
        & $Engine @arguments
        $status = $LASTEXITCODE
        $text = Get-Content -Raw -LiteralPath $log -Encoding UTF8
        if ($status -ne 0 -or !$text.Contains($test[1]) -or $text -match '(?im)(SCRIPT ERROR:|ERROR:|^FAIL:)') {
            throw "$tag/$name failed (exit=$status) : $log"
        }
    }
} finally {
    foreach ($key in $saved.Keys) { [Environment]::SetEnvironmentVariable($key,$saved[$key],'Process') }
}
