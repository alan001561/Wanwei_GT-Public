param(
    [ValidateSet("baseline","check","survey","turn","views")][string]$Task = "check",
    [string]$ChartRoot,
    [string]$Engine,
    [switch]$CoordinatorRender
)
$ErrorActionPreference = "Stop"
if ($CoordinatorRender -and $Task -ne "views") { throw "仅允许总控指定 views 真绘" }
$job = (Resolve-Path -LiteralPath "$PSScriptRoot/..").Path
$studio = (Resolve-Path -LiteralPath "$job/../../..").Path
if ((Split-Path -Leaf $job) -ne "13_sailing" -or (Split-Path -Leaf $studio) -ne "gt-studio-r5") {
    throw "请在 R5 本组专用目录复跑"
}
if (!$Engine) { $Engine = (Resolve-Path -LiteralPath "$studio/../../.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe").Path }
if (!$ChartRoot) { $ChartRoot = "$studio/../gt-candidate/play" }
$root = "$job/r5"
$evidence = "$root/evidence"
$source = "$job/project"
$runtime = "districts/glass_tide/modules/13_sailing"
$rollback = "$root/rollback"
function New-Folder([string]$folder) {
    $null = New-Item -ItemType Directory -Force -Path $folder
}
function Fingerprint([string]$folder) {
    $base = (Resolve-Path -LiteralPath $folder).Path
    Get-ChildItem -LiteralPath $base -Recurse -File | Sort-Object FullName | ForEach-Object {
        $hash = (Get-FileHash -LiteralPath $_.FullName).Hash
        "$hash  $($_.FullName.Substring($base.Length+1))"
    }
}
New-Folder $evidence
New-Folder "$root/local"
$env:APPDATA = "$root/local"
$env:LOCALAPPDATA = "$root/local"
$env:TEMP = "$root/local"
$env:TMP = "$root/local"
# 只对本次子进程生效，不读玩家存档，不在原工程导入。
if ($Task -eq "baseline" -and !(Test-Path -LiteralPath $rollback)) {
    New-Folder $rollback
    Copy-Item -LiteralPath $source -Destination $rollback -Recurse
    $initial = Fingerprint $source
    if (Compare-Object $initial (Fingerprint "$rollback/project")) { throw "备份复核失败" }
    $initial | Set-Content -LiteralPath "$evidence/initial.sha256" -Encoding utf8
}
if (!(Test-Path -LiteralPath "$evidence/initial.sha256")) { throw "缺少初始快照" }
if (Compare-Object (Get-Content -LiteralPath "$evidence/initial.sha256") (Fingerprint "$rollback/project")) {
    throw "初始快照变化，停止复验"
}
function Stage([string]$name,[string]$from) {
    $run = "$root/tests/$name"
    New-Folder $run
    Copy-Item -Path "$from/*" -Destination $run -Recurse -Force
    if (Compare-Object (Fingerprint "$from/$runtime") (Fingerprint "$run/$runtime")) {
        throw "隔离副本与源件不符：$name"
    }
    return $run
}
function Probe([string]$dir,[string]$name,[string]$script,[string[]]$extra=@(),[switch]$Origin,[switch]$Render) {
    $log = "$evidence/$name.log"
    $opt = @("--path",$dir,"--log-file",$log,"--single-threaded-scene","--audio-driver","Dummy","--fixed-fps","30","--quit-after","100")
    if ($Render) {
        $opt += @("--rendering-driver","opengl3","--rendering-method","gl_compatibility","--position","-32000,-32000","--resolution","1280x720")
    } else {
        $opt += "--headless"
    }
    Push-Location -LiteralPath $dir
    try {
        & $Engine @opt --script $script -- $evidence $name @extra
        $failed = $LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $log -Pattern 'ERROR:|SCRIPT ERROR|SHADER ERROR|WARNING:')
        if (!$Origin -and ($failed -or !(Select-String -LiteralPath $log -Pattern 'R5 PASS|checks=\d+ failures=0'))) {
            $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
            Copy-Item -LiteralPath $log -Destination "$evidence/$name.failed-$stamp.log"
            throw "未通过：$log"
        }
    } finally { Pop-Location }
}
if ($Task -eq "baseline") {
    $run = Stage "baseline" "$rollback/project"
    if (!(Test-Path -LiteralPath "$evidence/before-old-test.log")) {
        Probe $run "before-old-test" "res://demo/test_sailing.gd" -Origin
    }
    Copy-Item -LiteralPath "$PSScriptRoot/r5_compare.gd" -Destination $run -Force
    Probe $run "before" "res://r5_compare.gd"
}
if ($Task -eq "check") {
    $expected = @("demo/test_sailing.gd","$runtime/junk.gd","$runtime/ocean_surface.gd",
        "$runtime/sailing_module.gd","$runtime/wake.gd","$runtime/sculls.gd","$runtime/shaders/scull.gdshader")
    $changed = @()
    $current = Fingerprint $source
    foreach ($change in (Compare-Object (Get-Content -LiteralPath "$evidence/initial.sha256") $current)) {
        $name = $change.InputObject.Substring(66).Replace('\','/')
        if ($name -notin $expected -or !(Test-Path -LiteralPath "$source/$name")) { throw "非预期变更：$name" }
        if ($change.SideIndicator -eq '=>') { $changed += $name }
    }
    $unexpected = Get-ChildItem -LiteralPath "$source/$runtime" -Recurse -File |
        Select-String -Pattern 'Input\.|_input\(|res://demo|world_offset|BoxMesh|placeholder|user://|FileAccess\.WRITE|TODO|FIXME'
    if ($unexpected) { throw ($unexpected -join "`n") }
    $current | Set-Content -LiteralPath "$evidence/current.sha256" -Encoding utf8
    $changed | Sort-Object | Set-Content -LiteralPath "$evidence/changed.txt" -Encoding utf8
    & "$PSScriptRoot/validate_routes.ps1" | Tee-Object -FilePath "$evidence/routes.log"
    $run = Stage "check" $source
    Copy-Item -LiteralPath "$PSScriptRoot/r5_compare.gd" -Destination $run -Force
    Probe $run "after" "res://r5_compare.gd"
    Probe $run "after-module" "res://demo/test_sailing.gd"
    Copy-Item -LiteralPath "$PSScriptRoot/r5_motion.gd" -Destination $run -Force
    Probe $run "motion" "res://r5_motion.gd"
}
if ($Task -eq "views") {
    $mode = if ($CoordinatorRender) { "render" } else { "projection" }
    foreach ($edition in @("before","after")) {
        $from = if ($edition -eq "before") { "$rollback/project" } else { $source }
        $run = Stage "views-$edition" $from
        Copy-Item -LiteralPath "$PSScriptRoot/r5_views.gd" -Destination $run -Force
        Probe $run "$mode-$edition" "res://r5_views.gd" -Render:$CoordinatorRender
    }
    $old = (Select-String -LiteralPath "$evidence/$mode-before.log" -Pattern '^镜头 ').Line
    $new = (Select-String -LiteralPath "$evidence/$mode-after.log" -Pattern '^镜头 ').Line
    if ($old.Count -ne 9 -or (Compare-Object $old $new -SyncWindow 0)) {
        throw "同机位或同相位不符"
    }
}
if ($Task -in @("survey","turn")) {
    $atlas = (Resolve-Path -LiteralPath $ChartRoot).Path
    $pinned = [ordered]@{
        "ready.json" = "70F7847736F1B6EBF37AF0E9677918F3CCE569C6C4BEB0689AAB5B20B676ECD6"
        "voyage/soundings.gd" = "E72FE80CAFC83F23F74B32CDC5FD9777E3BE0D5618B8A054301C3A4F358866D8"
        "voyage/navigation.gd" = "7747BC0CB644FDB915E06EF0FDEFEF6725539D240295BCA144995BE75211EB59"
        "voyage/pilot.gd" = "502AF63FD3F58909355F47A781A6A80C3F4F447EB4C7B3B54B32CF72AC305A30"
        "voyage/harbor.gd" = "64B2A01BE32C464C1BEC0E579EC43D802E917AA524890C398E784FDC2386A6E0"
        "voyage/logbook.gd" = "4D49436F60DC2124CCCF10C7930BE946B0EA325E4F264368F2E5AD3DFB9CF848"
        "$runtime/route_manifest.json" = "9163613DF414EB66B34568B90BDA548C4F9CBAC9C549365BFB786A98D2C2F318"
    }
    foreach ($rel in $pinned.Keys) {
        if ((Get-FileHash -LiteralPath "$atlas/$rel").Hash -ne $pinned[$rel]) {
            throw "原总装版本不匹配，停止：$rel"
        }
    }
    if ((Get-FileHash -LiteralPath "$source/$runtime/route_manifest.json").Hash -ne $pinned["$runtime/route_manifest.json"]) {
        throw "航线与原总装不一致"
    }
    $run = Stage "survey" $source
    New-Folder "$run/voyage"
    foreach ($rel in @("voyage/soundings.gd","voyage/navigation.gd","voyage/pilot.gd","voyage/logbook.gd")) {
        Copy-Item -LiteralPath "$atlas/$rel" -Destination "$run/$rel" -Force
        if ((Get-FileHash -LiteralPath "$run/$rel").Hash -ne $pinned[$rel]) { throw "验船脚本校验失败" }
    }
    $pinned.GetEnumerator() | ForEach-Object { "$($_.Value)  $($_.Key)" } |
        Set-Content -LiteralPath "$evidence/chart.sha256" -Encoding utf8
    Copy-Item -LiteralPath "$PSScriptRoot/r5_survey.gd" -Destination $run -Force
    $chartArg = @($atlas.Replace('\','/'))
    if ($Task -eq "survey") {
        Probe $run "survey" "res://r5_survey.gd" -extra $chartArg
    }
    New-Folder "$run/test_save"
    Probe $run "turn" "res://r5_survey.gd" -extra $chartArg
    Probe $run "reload" "res://r5_survey.gd" -extra $chartArg
}
