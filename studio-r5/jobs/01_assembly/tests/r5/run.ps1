#requires -Version 7.2
param(
    [ValidateSet('baseline','candidate')][string]$Version='candidate',
    [ValidateSet('port','coast','empty','chart','local','interrupted')][string]$Case='port',
    [ValidatePattern('^[a-zA-Z0-9_-]{1,30}$')][string]$Batch='fixed',
    [ValidatePattern('^[a-zA-Z0-9_-]{1,30}$')][string]$Tag='check'
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'fixtures.ps1')
$group=(Get-Item -LiteralPath $PSScriptRoot).Parent.Parent
$jobs=$group.Parent
$workspace=$jobs.Parent.Parent.Parent.Parent
$engine=Join-Path $workspace.FullName '.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'
if ($group.Name -ne '01_assembly' -or $jobs.Parent.Parent.Name -ne 'gt-studio-r5' -or
    !(Test-Path -LiteralPath $engine -PathType Leaf)) { throw '必须在指定 R5 组内运行，确认 Godot 路径' }
$project=Join-Path $group.FullName 'project'
$source=if ($Version -eq 'baseline') {Join-Path $group.FullName 'r5/rollback'} else {$project}
$prefix=Join-Path $group.FullName 'tests/r5'
$inputRoot=Join-Path $prefix "inputs/$Batch/$Case"
$records=Join-Path $group.FullName "r5/evidence/$Batch"
$tagged="$Version-$Case-$Tag"
$transcript=Join-Path $records "$tagged.log"
$testRoot=Join-Path $prefix ('scratch/'+[guid]::NewGuid().ToString('N').Substring(0,10))
$root=Join-Path $testRoot 'p'
$isolated=Join-Path $testRoot 'u'
$utf8=[Text.UTF8Encoding]::new($false)
if (Test-Path -LiteralPath $transcript) { throw '该批日志已存在，请更换 -Tag 保留证据' }
function Copy-Verified([string]$from,[string]$to) {
    $original=Get-Item -LiteralPath $from
    if ($original.LinkType -or $original.PSIsContainer) { throw "非普通文件 $from" }
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
    [IO.File]::Copy($from,$to,$false)
    if ((Get-FileHash -LiteralPath $from).Hash -ne (Get-FileHash -LiteralPath $to).Hash) {
        throw "快照期间源件变化 $from"
    }
}
function Copy-Inputs([string]$from,[string]$to) {
    if ((Get-Item -LiteralPath $from).LinkType) { throw '拒绝重解析目录' }
    foreach ($f in Get-ChildItem -LiteralPath $from -Recurse -File) {
        if ($f.Extension -notin '.gd','.gdshader','.gdshaderinc','.tscn','.json','.res','.i32','.godot') { continue }
        $rel=[IO.Path]::GetRelativePath($from,$f.FullName)
        if ($rel -like '.godot*') { continue }
        Copy-Verified $f.FullName (Join-Path $to $rel)
    }
}
function Inventory([string]$folder) {
    foreach ($f in Get-ChildItem -LiteralPath $folder -File -Recurse | Sort-Object FullName) {
        $rel=[IO.Path]::GetRelativePath($folder,$f.FullName).Replace('\','/')
        '{0}  {1}' -f (Get-FileHash -LiteralPath $f.FullName).Hash,$rel
    }
}
$modules=@()
switch ($Case) {
    port { $modules=@('02_harbor') }
    coast { $modules=@('02_harbor','03_streets/festival','05_celadon','06_terrace','07_glacier','08_kiln',
        '09_arch','10_abyss','11_lagoon','12_salt','13_sailing','14_skyline') }
    local { $modules=@('12_salt') }
    interrupted { $modules=@('09_arch') }
}
[void][IO.Directory]::CreateDirectory($records)
$index=Join-Path $records "$Case-inputs.sha256"
$store=Join-Path $prefix 'fixtures.zip'
$archived=(Test-Path -LiteralPath $index) -and !(Test-Path -LiteralPath $inputRoot) -and (Test-Path -LiteralPath $store)
if (!$archived -and !(Test-Path -LiteralPath $inputRoot)) {
    if ($Case -eq 'interrupted') { throw '中断快照仅供 -Batch fixed 复跑' }
    Copy-Verified (Join-Path $project 'project.godot') (Join-Path $inputRoot 'project.godot')
    foreach ($id in $modules) {
        $owner=if ($Case -eq 'local') {'01_assembly'} else {$id.Split('/')[0]}
        $rel="districts/glass_tide/modules/$id"
        $original=Join-Path $jobs.FullName "$owner/project/$rel"
        Copy-Inputs $original (Join-Path $inputRoot $rel)
        if ($id -eq '03_streets/festival') {
            $parentScript='districts/glass_tide/modules/03_streets/joinery.gd'
            $baseFile=Join-Path $jobs.FullName "$owner/project/$parentScript"
            Copy-Verified $baseFile (Join-Path $inputRoot $parentScript)
            if ((Get-Content -Raw -LiteralPath $baseFile) -match 'source_art\.gd') {
                $artScript='districts/glass_tide/modules/03_streets/source_art.gd'
                Copy-Verified (Join-Path $jobs.FullName "$owner/project/$artScript") (Join-Path $inputRoot $artScript)
            }
        }
    }
    if ($Case -eq 'chart') { Copy-Inputs (Join-Path $group.FullName 'survey') (Join-Path $inputRoot 'survey') }
    if (!(Test-Path -LiteralPath $index)) {
        [IO.File]::WriteAllLines($index,[string[]]@(Inventory $inputRoot),$utf8)
    }
}
if (!$archived -and (Compare-Object (Get-Content -LiteralPath $index) @(Inventory $inputRoot))) {
    throw '同批输入不一致，使用新 -Batch 重新冻结并重跑前后两版'
}
$script=if ($Case -eq 'chart') {'chart.gd'} else {'probe.gd'}
$core=if ($Case -eq 'chart') {@('voyage/soundings.gd')} else {
    @('districts/glass_tide/glass_tide_island.gd','districts/glass_tide/glass_tide_streamer.gd','districts/glass_tide/island.tscn')
}
[void][IO.Directory]::CreateDirectory($isolated)
try {
    if ($archived) {
        Restore-Inputs $root $index $store $group.FullName
    } else {
        Copy-Inputs $inputRoot $root
    }
    if ($Case -eq 'chart') { [void](New-Item -ItemType File -Path (Join-Path $root '.isolated_r5')) }
    foreach ($rel in $core) { Copy-Verified (Join-Path $source $rel) (Join-Path $root $rel) }
    Copy-Verified (Join-Path $PSScriptRoot $script) (Join-Path $root $script)
    $info=[Diagnostics.ProcessStartInfo]::new($engine)
    $info.WorkingDirectory=$root
    $info.UseShellExecute=$false
    $info.CreateNoWindow=$true
    $info.RedirectStandardOutput=$true
    $info.RedirectStandardError=$true
    $info.StandardOutputEncoding=$utf8
    $info.StandardErrorEncoding=$utf8
    foreach ($key in 'APPDATA','LOCALAPPDATA','TEMP','TMP','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME') {
        $info.Environment[$key]=$isolated
    }
    foreach ($arg in '--headless','--path',$root,'--fixed-fps','60','--log-file',
        (Join-Path $isolated 'engine.log'),'--script',"res://$script",'--',$Case,$Version) {
        $info.ArgumentList.Add($arg)
    }
    $proc=[Diagnostics.Process]::Start($info)
    $stdout=$proc.StandardOutput.ReadToEndAsync()
    $stderr=$proc.StandardError.ReadToEndAsync()
    $timeout=[datetime]::UtcNow.AddMinutes(3)
    while (!$proc.WaitForExit(5000)) {
        if ([datetime]::UtcNow -gt $timeout) { $proc.Kill(); $proc.WaitForExit(); break }
    }
    $log=@("UTC $([datetime]::UtcNow.ToString('o')) $tagged","INPUTS $((Get-FileHash $index).Hash)")
    foreach ($rel in @($core)+@($script)) { $log+="SHA256 $((Get-FileHash -LiteralPath (Join-Path $root $rel)).Hash) $rel" }
    $log+=@('STDOUT',$stdout.Result,'STDERR',$stderr.Result,"EXIT $($proc.ExitCode)")
    [IO.File]::WriteAllLines($transcript,[string[]]$log,$utf8)
    $log
    $diagnosticFailure=$stderr.Result -match 'ERROR|leaked'
    if ($Case -eq 'interrupted' -and $Version -eq 'candidate') {
        $errors=@($stderr.Result -split '\r?\n' | Where-Object { $_ -match 'ERROR|leaked|WARNING' })
        $diagnosticFailure= !($errors.Count -eq 3 -and
            $errors[0] -eq 'SCRIPT ERROR: Parse Error: Function "_together()" not found in base self.' -and
            $errors[1] -eq 'SCRIPT ERROR: Compile Error: Failed to compile depended scripts.' -and
            $errors[2] -eq 'ERROR: Failed to load script "res://districts/glass_tide/modules/09_arch/module.gd" with error "Compilation failed".' -and
            $stdout.Result -match '"invalid": \["09_arch"\]' -and $stdout.Result -match 'failures=0 ')
        if (!$diagnosticFailure) { Write-Output '负例：仅出现预期三条编译诊断；模块被拒，未触发现场调用。' }
    }
    if ($proc.ExitCode -ne 0 -or $diagnosticFailure -or $stdout.Result -notmatch 'R5_END') {
        throw "测试未正常完成，请读 $transcript"
    }
} finally {
    # 只清理本次随机生成的、已验明归属的运行副本，不删原件、固定输入或证据。
    $actual=Get-Item -LiteralPath $testRoot
    $allowed=[IO.Path]::GetFullPath((Join-Path $prefix 'scratch'))
    if ($actual.Parent.FullName -eq $allowed -and $actual.Name -match '^[a-f0-9]{10}$' -and
        !$actual.LinkType -and !(Get-ChildItem -LiteralPath $testRoot -Recurse -Force | Where-Object LinkType)) {
        Remove-Item -LiteralPath $actual.FullName -Recurse -Force
    }
}
