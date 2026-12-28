param(
    [ValidateSet('before','work','replay','after')][string]$Phase = 'after',
    [string]$Godot,
    [switch]$WalkOnly,
    [switch]$ResumeProbe
)
$ErrorActionPreference = 'Stop'
$kilnJob = Split-Path -Parent $PSScriptRoot
$projectPath = Join-Path $kilnJob 'project'
$districtPath = Join-Path $projectPath 'districts/glass_tide/modules/08_kiln'
if (!$Godot) {
    $Godot = (Resolve-Path -LiteralPath (Join-Path $kilnJob '../../../../../.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe')).Path
}
$evidence = Join-Path $kilnJob 'r5_evidence'
$save = Join-Path $evidence $Phase
$original = Join-Path $evidence 'before'
if ($WalkOnly -and $Phase -ne 'work') { throw '局部调试只写 work，不作为正式记录。' }
if ($ResumeProbe -and $Phase -ne 'before') { throw '仅可在未动旧源件时补跑基线探针。' }
if ($Phase -eq 'before' -and !$ResumeProbe -and (Test-Path -LiteralPath $original)) { throw '已存在基线，不覆盖。' }
New-Item -ItemType Directory -Force -Path $save | Out-Null

# 备份仅保存会替换的源件。原地表、旧地标等只读文件用清单复核。
$editable = @('demo/check.gd','districts/glass_tide/modules/08_kiln/kiln_module.gd',
    'districts/glass_tide/modules/08_kiln/workshop.gd')
if ($Phase -eq 'before') {
    foreach ($relative in $editable) {
        $inputFile = Join-Path $projectPath $relative
        $snapshot = Join-Path $save ((Split-Path -Leaf $relative) + '.src')
        if (!$ResumeProbe) { Copy-Item -LiteralPath $inputFile -Destination $snapshot }
        if ((Get-FileHash -LiteralPath $inputFile).Hash -ne (Get-FileHash -LiteralPath $snapshot).Hash) { throw $relative }
    }
}
function Get-KilnInvariants {
    Get-ChildItem -File -Recurse -LiteralPath $districtPath | Sort-Object FullName | ForEach-Object {
        $localName = $_.FullName.Substring($districtPath.Length + 1).Replace('\','/')
        if ($localName -match '^(data/|festival/|ring\.gd$|clay\.gd$|module\.tscn$|module_contract\.json$)' -and $_.Extension -ne '.uid') {
            '{0}  {1}' -f (Get-FileHash -LiteralPath $_.FullName).Hash,$localName
        }
    }
}
$invariants = Get-KilnInvariants
if (!$ResumeProbe) { $invariants | Set-Content -LiteralPath (Join-Path $save 'protected.sha256') -Encoding utf8 }
if (($Phase -ne 'before' -or $ResumeProbe) -and (Compare-Object (Get-Content -LiteralPath (Join-Path $original 'protected.sha256')) $invariants)) {
    throw '原地表、坐标、合同或旧节庆地标发生变化。'
}
'原件一致性项={0}' -f $invariants.Count

function Test-KilnOriginals {
    $pinned = @{
        'workshop.gd.src'='755FC0E12F49F966CDA457C4E9BAA37EA75E31EFDE372D2D00E7A0A3C4DF7893'
        'check.gd.src'='FF49E2A6FBD8FAEE13E1A2F4DFD471B9CABBC66A553746C56CAF6F0D061B3579'
        'kiln_module.gd.src'='EEF3D69E17B8BEEAE4AE8CF7699A4F6BD7005A2BD860525DCB3C2743D6F23446'
        'protected.sha256'='12A8B89804906E163984F3E61FFBB363579CB8B13F5238A1F2C4725E2798EE05'
    }
    foreach ($source in $pinned.Keys) {
        if ((Get-FileHash -LiteralPath (Join-Path $original $source)).Hash -ne $pinned[$source]) { throw "旧备份异常：$source" }
    }
    $checkFile = Join-Path $kilnJob 'project/demo/check.gd'
    if ((Get-FileHash -LiteralPath $checkFile).Hash -ne $pinned['check.gd.src']) { throw '原测试不一致。' }
    if (Compare-Object $invariants (Get-KilnInvariants)) { throw '只读件发生变化。' }
}

if ($Phase -ne 'before') { Test-KilnOriginals }
if ($Phase -eq 'replay') {
    # 只重放同机位探针，重建最小隔离工程；不更换运行目录任何文件。
    $baseline = Join-Path $save 'project'
    $oldDistrict = Join-Path $baseline 'districts/glass_tide/modules/08_kiln'
    New-Item -ItemType Directory -Force -Path $oldDistrict | Out-Null
    Copy-Item -LiteralPath (Join-Path $projectPath 'project.godot') -Destination $baseline
    foreach ($file in @('ring.gd','clay.gd','module.tscn')) {
        Copy-Item -LiteralPath (Join-Path $districtPath $file) -Destination $oldDistrict
    }
    foreach ($file in @('kiln_module.gd','workshop.gd')) {
        $src = Join-Path $original "$file.src"
        $dest = Join-Path $oldDistrict $file
        Copy-Item -LiteralPath $src -Destination $dest
        if ((Get-FileHash -LiteralPath $src).Hash -ne (Get-FileHash -LiteralPath $dest).Hash) { throw $file }
    }
    $projectPath = $baseline
}

function Invoke-Probe([string]$Name,[string]$Script,[string]$MatchLine) {
    $journal = Join-Path $save "$Name.log"
    $launch = [Diagnostics.ProcessStartInfo]::new()
    $launch.FileName = $Godot
    $launch.WorkingDirectory = $projectPath
    $launch.UseShellExecute = $false
    $launch.CreateNoWindow = $true
    $launch.Environment['APPDATA'] = $save
    $launch.Environment['LOCALAPPDATA'] = $save
    $frameLimit = if ($Name -eq 'motion') { '4200' } else { '140' }
    $flags = @('--headless','--disable-render-loop','--log-file',$journal,'--path',$projectPath,'--quit-after',$frameLimit)
    if ($Name -eq 'motion') { $flags += @('--fixed-fps','60') }
    if ($Script) { $flags += @('--script',$Script) }
    foreach ($arg in $flags) { $launch.ArgumentList.Add($arg) }
    $testProc = [Diagnostics.Process]::Start($launch)
    if (!$testProc.WaitForExit(45000)) {
        $testProc.Kill()
        throw "本组自测超时：$Name"
    }
    $lines = Get-Content -Raw -Encoding utf8 -LiteralPath $journal
    Write-Output $lines.Trim()
    $status = $testProc.ExitCode -eq 0 -and $lines -notmatch 'ERROR:|WARNING:|FAIL ' -and $lines -match $MatchLine
    "exit=$($testProc.ExitCode) complete=$status" | Set-Content -Encoding utf8 -LiteralPath (Join-Path $save "$Name.status")
    if (!$status -and !($Phase -eq 'before' -and $Name -eq 'legacy')) { throw "检查失败：$Name" }
    "$Name 结束码=$($testProc.ExitCode) 完整通过=$status"
}
if ($WalkOnly) {
    Invoke-Probe 'play' (Join-Path $kilnJob 'tests/r5_play.gd') 'R5_PLAY_COMPLETE errors=0'
    Test-KilnOriginals
    return
}
if ($ResumeProbe) {
    if (Test-Path -LiteralPath (Join-Path $save 'compare_retry.log')) { throw '已补跑，不覆盖。' }
    Invoke-Probe 'compare_retry' (Join-Path $kilnJob 'tests/r5_compare.gd') 'R5_COMPARE_COMPLETE'
    return
}
if ($Phase -in @('after','before')) {
    Invoke-Probe 'terrain' 'res://demo/terrain_test.gd' 'seams=4 failures=0'
    Invoke-Probe 'legacy' 'res://demo/check.gd' 'triangles=\d+ failures=0'
    Invoke-Probe 'main' '' 'floor_ocean=true blocked_cover=true open_route=false'
}
Invoke-Probe 'compare' (Join-Path $kilnJob 'tests/r5_compare.gd') 'R5_COMPARE_COMPLETE'
if ($Phase -eq 'replay') {
    $expected = Get-Content -LiteralPath (Join-Path $original 'compare_retry.log') -Encoding utf8
    $observed = Get-Content -LiteralPath (Join-Path $save 'compare.log') -Encoding utf8
    if (Compare-Object $expected $observed -SyncWindow 0) { throw '旧源件重放与基线不一致，请先核对引擎版本、脚本和原件。' }
    '旧版隔离工程重放与基线一致。'
}
if ($Phase -ne 'before') {
    $cameraVersion = if ($Phase -eq 'replay') { 'before' } else { 'after' }
    Invoke-Probe 'cameras' (Join-Path $kilnJob 'tests/r5_capture.gd') "R5_CAMERAS_CHECKED revision=$cameraVersion states=24 images=0 errors=0"
    Invoke-Probe 'heat' (Join-Path $kilnJob 'tests/r5_heat.gd') "R5_HEAT_COMPLETE revision=$cameraVersion errors=0"
}
if ($Phase -eq 'after' -or ($Phase -eq 'work' -and (Test-Path -LiteralPath (Join-Path $kilnJob 'tests/r5_play.gd')))) {
    Invoke-Probe 'geometry' (Join-Path $kilnJob 'tests/r5_geometry.gd') 'R5_GEOMETRY_COMPLETE errors=0'
    Invoke-Probe 'play' (Join-Path $kilnJob 'tests/r5_play.gd') 'R5_PLAY_COMPLETE errors=0'
    Invoke-Probe 'motion' (Join-Path $kilnJob 'tests/r5_motion.gd') 'R5_MOTION_COMPLETE errors=0'
}
if ($Phase -ne 'before') {
    Test-KilnOriginals
    '只读18项、旧源件、旧测试与初始清单复核一致。' | Tee-Object -FilePath (Join-Path $save 'integrity.status')
}
