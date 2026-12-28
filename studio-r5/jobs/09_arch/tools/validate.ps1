param([string]$Godot)
$ErrorActionPreference = 'Stop'
$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot 'project'
$stageRoot = Split-Path -Parent (Split-Path -Parent $jobRoot)
if (-not $Godot) {
    $directory = Get-Item -LiteralPath $stageRoot
    while ($directory) {
        $candidate = Join-Path $directory.FullName '.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
        if (Test-Path -LiteralPath $candidate) {
            $Godot = $candidate
            break
        }
        $directory = $directory.Parent
    }
    if (-not $Godot) { $Godot = (Get-Command godot -ErrorAction Stop).Source }
}

# Read the four delivered grids without regenerating them. The ship sweeps
# from -86 to +86, with a 10 m bow and stern beyond its reference point.
$minDepth = [int]::MaxValue
$count = 0
foreach ($tile in 'x103_z065','x103_z066','x104_z065','x104_z066') {
    $tileRoot = Join-Path $jobRoot "tiles\$tile"
    $data = [IO.File]::ReadAllBytes((Join-Path $tileRoot 'height_mm.i32'))
    if ($data.Length -ne 264196) { throw "Bad grid length: $tile" }
    $meta = Get-Content -LiteralPath (Join-Path $tileRoot 'edges.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($x in 10222..10258) {
        $i = $x - $meta.origin_xz_m[0]
        if ($i -lt 0 -or $i -ge 256) { continue }
        foreach ($z in 416..608) {
            $j = $z - $meta.origin_xz_m[1]
            if ($j -lt 0 -or $j -ge 256) { continue }
            $depth = -[BitConverter]::ToInt32($data, 4 * ($j * 257 + $i))
            $minDepth = [Math]::Min($minDepth, [int]$depth)
            $count++
        }
    }
}
if ($count -ne 7141 -or $minDepth -lt 8000) { throw "Channel depth: $count samples, $minDepth mm" }
Write-Output "Channel: $count samples, minimum depth $minDepth mm"

foreach ($test in @('tools/validation_runner.gd', 'demo/demo_smoke.gd')) {
    if ((Split-Path -Leaf (Split-Path -Parent $stageRoot)) -eq '.worktrees' -and
        (Split-Path -Leaf $stageRoot) -eq 'gt2' -and
        -not (Test-Path -LiteralPath (Join-Path $stageRoot '.stage-open'))) {
        throw 'GT2 stage closed'
    }
    $logPath = Join-Path $PSScriptRoot ([IO.Path]::GetFileNameWithoutExtension($test) + '.log')
    $output = & $Godot --headless --log-file $logPath --path $projectRoot --script "res://$test" --quit-after 12 2>&1
    $status = $LASTEXITCODE
    $output | Write-Output
    if ($status -ne 0 -or $output -match 'ERROR:|FAIL' -or -not ($output -match '^09_arch .*: PASS$')) {
        throw "Godot test failed: $test"
    }
}
