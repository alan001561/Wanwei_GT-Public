param([string]$Godot)
$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot 'project'
if (-not $Godot) {
    $folder = Get-Item -LiteralPath $jobRoot
    while ($folder) {
        $candidate = Join-Path $folder.FullName '.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            $Godot = $candidate
            break
        }
        $folder = $folder.Parent
    }
}
if (-not $Godot) {
    $Godot = (Get-Command godot -CommandType Application -ErrorAction Stop).Source
}
foreach ($testName in 'check_glacier','check_tiles') {
    $result = & $Godot --headless --single-threaded-scene --path $projectRoot --script "res://scripts/$testName.gd" --quit-after 12 2>&1
    $code = $LASTEXITCODE
    $result | Write-Output
    if ($code -ne 0 -or ($result -match 'ERROR:') -or -not ($result -match '07_glacier .*failures=0')) {
        throw "07_glacier failed: $testName"
    }
}
