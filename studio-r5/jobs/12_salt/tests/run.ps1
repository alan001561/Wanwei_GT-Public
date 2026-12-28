param([ValidateSet('before','after','framing')][string]$Stage = 'after')
$ErrorActionPreference = 'Stop'
$job = Split-Path $PSScriptRoot -Parent
$project = Join-Path $job 'project'
$exe = (Resolve-Path (Join-Path $job '..\..\..\..\..\.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe')).Path
$runDir = Join-Path $PSScriptRoot ('logs\{0}-{1}' -f $Stage,(Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
New-Item -ItemType Directory -Path $runDir | Out-Null
Write-Host $runDir
function Invoke-Probe([string]$name,[string]$source,[string]$marker) {
    $log = Join-Path $runDir ($name + '.log')
    & $exe --headless --single-threaded-scene --max-fps 60 --log-file $log --path $project --quit-after 150 --script $source -- $Stage $runDir
    if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $log)) { throw "$name exit=$LASTEXITCODE" }
    $content = Get-Content -LiteralPath $log -Raw -Encoding UTF8
    if ($content -match '(?m)^(SCRIPT ERROR|ERROR|WARNING):' -or $content -notmatch $marker) { throw "Check $log" }
}
if ($Stage -eq 'framing') {
    Invoke-Probe 'framing' (Join-Path $PSScriptRoot 'framing.gd') 'FRAMES_OK'
    $project = Join-Path $PSScriptRoot 'reference\project'
    Invoke-Probe 'reference' (Join-Path $PSScriptRoot 'framing.gd') 'FRAMES_OK'
    return
}
if ($Stage -eq 'before') {
    $project = Join-Path $PSScriptRoot 'reference\project'
    if ((Get-FileHash -LiteralPath (Join-Path $project 'districts\glass_tide\modules\12_salt\module.gd')).Hash -ne '4629A75DF7D770C6E5A795E96D73B5B8E76AAC0A552D15B78E3AE95B8CD313B7') {
        throw 'Use unmodified snapshot for before.'
    }
}
Invoke-Probe 'legacy' 'res://test_salt.gd' 'failed=0'
Invoke-Probe 'survey' (Join-Path $PSScriptRoot 'survey.gd') 'SURVEY_OK'
if ($Stage -eq 'after') {
    Invoke-Probe 'verify' (Join-Path $PSScriptRoot 'verify.gd') 'VERIFY_OK'
}
