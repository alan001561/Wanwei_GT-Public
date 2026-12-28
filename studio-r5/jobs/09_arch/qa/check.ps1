param(
    [ValidateSet('before','after')] [string]$Edition = 'after',
    [string]$Godot = '..\..\..\..\..\.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe',
    [switch]$Capture
)
$ErrorActionPreference = 'Stop'
$job = Split-Path -Parent $PSScriptRoot
$exe = (Resolve-Path -LiteralPath (Join-Path $job $Godot)).Path
$runDir = Join-Path $PSScriptRoot "run\$Edition"
$project = Join-Path $runDir 'project'
$evidence = Join-Path $PSScriptRoot "evidence\$Edition"
$original = Join-Path $PSScriptRoot 'GT11_received.zip'
foreach ($dir in @($runDir, $evidence, "$runDir\cache")) {
    [void][IO.Directory]::CreateDirectory($dir)
}
if (-not (Test-Path -LiteralPath $original)) {
    if ($Edition -ne 'before') { throw '须先存档交付快照。' }
    [IO.Compression.ZipFile]::CreateFromDirectory("$job\project", $original)
}
if ($Edition -eq 'before') {
    [IO.Compression.ZipFile]::ExtractToDirectory($original, $project, $true)
} else {
    [void][IO.Directory]::CreateDirectory($project)
    foreach ($item in 'districts','demo','tools','project.godot') {
        Copy-Item -LiteralPath "$job\project\$item" -Destination $project -Recurse -Force
    }
}
Get-FileHash -LiteralPath $original | Select-Object Hash, Path
$gridPath = Join-Path $job 'tiles'
$tiles = Get-ChildItem -LiteralPath $gridPath -Recurse -File
if ($tiles.Count -ne 8) { throw '地块数量不符' }
foreach ($tile in $tiles) {
    Write-Output "$($tile.Directory.Name)/$($tile.Name) $((Get-FileHash -LiteralPath $tile.FullName).Hash)"
}
function Invoke-Check([string]$ScriptName, [string]$Success) {
    $label = [IO.Path]::GetFileNameWithoutExtension($ScriptName)
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $exe
    $info.WorkingDirectory = $runDir
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    foreach ($key in 'APPDATA','LOCALAPPDATA','TEMP','TMP') { $info.Environment[$key] = "$runDir\cache" }
    $info.Environment['ARCH_EVIDENCE'] = $evidence
    $info.Environment['ARCH_EDITION'] = $Edition
    $info.Environment['ARCH_GRID'] = $gridPath
    $log = "$evidence\$label.log"
    $opts = @('--headless')
    if ($Capture) { $opts = @('--rendering-method','gl_compatibility','--windowed','--position','-32000,-32000','--disable-vsync') }
    foreach ($v in ($opts + @('--max-fps','60','--log-file',$log,'--path',$project,'--script',"res://$ScriptName",'--quit-after','600'))) {
        $info.ArgumentList.Add($v)
    }
    $child = [Diagnostics.Process]::Start($info)
    if (-not $child.WaitForExit(50000)) { throw "$label 检查超时，请复核进程 $($child.Id)" }
    $text = Get-Content -LiteralPath $log -Raw -Encoding utf8
    Write-Output $text
    if ($child.ExitCode -ne 0 -or $text -match '(?im)ERROR:|FAIL\b' -or $text -notmatch $Success) {
        throw "$label 未通过，查看 $log"
    }
}
if ($Capture) {
    Copy-Item -LiteralPath "$PSScriptRoot\shots.gd" -Destination $project -Force
    Invoke-Check 'shots.gd' '09_arch shots: PASS'
} else {
    Invoke-Check 'tools/validation_runner.gd' '09_arch validation: PASS'
    Invoke-Check 'demo/demo_smoke.gd' '09_arch demo scene: PASS'
    if (Test-Path -LiteralPath "$PSScriptRoot\survey.gd") {
        Copy-Item -LiteralPath "$PSScriptRoot\survey.gd" -Destination $project -Force
        Invoke-Check 'survey.gd' '09_arch R5: PASS'
    }
}
