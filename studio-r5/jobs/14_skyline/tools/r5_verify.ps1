param(
    [string]$Engine,
    [ValidateSet('baseline', 'candidate')][string]$Phase = 'candidate',
    [ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$Run = 'main',
    [switch]$Matched
)
$ErrorActionPreference = 'Stop'
$job = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$project = Join-Path $job 'project'
$module = Join-Path $project 'districts/glass_tide/modules/14_skyline'
$result = Join-Path $job "build/r5/$Phase/$Run"
if (!$Engine) {
    $Engine = Join-Path $job '../../../../../.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'
}
$Engine = (Resolve-Path -LiteralPath $Engine).Path
if (Test-Path -LiteralPath $result) { throw '保留旧证据，请为新一轮指定不同的 -Run 名称。' }
[IO.Directory]::CreateDirectory($result) | Out-Null
$zip = Join-Path $job 'build/r5/baseline/runtime-before.zip'
if ($Phase -eq 'baseline') {
    if (!(Test-Path -LiteralPath $zip)) {
        [IO.Compression.ZipFile]::CreateFromDirectory($module, $zip)
    } else {
        # 复测一律只读接收版封存包，不将改版误记为基线。
        $originalProject = $project
        $project = Join-Path $result 'replay'
        $module = Join-Path $project 'districts/glass_tide/modules/14_skyline'
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $module)
        $toolsPath = Join-Path $project 'tools'
        [IO.Directory]::CreateDirectory($toolsPath) | Out-Null
        foreach ($path in 'project.godot','demo') {
            Copy-Item -LiteralPath (Join-Path $originalProject $path) -Destination $project -Recurse
        }
        foreach ($tool in 'r5_probe.gd','smoke_skyline.gd') {
            Copy-Item -LiteralPath (Join-Path $originalProject "tools/$tool") -Destination $toolsPath
        }
    }
}
$manifest = foreach ($file in Get-ChildItem -LiteralPath $module -Recurse -File | Sort-Object FullName) {
    [ordered]@{path=[IO.Path]::GetRelativePath($module,$file.FullName).Replace('\','/')
        bytes=$file.Length;sha256=(Get-FileHash -LiteralPath $file.FullName).Hash}
}
$manifest | ConvertTo-Json | Set-Content -Encoding utf8 -LiteralPath (Join-Path $result 'runtime.json')
if ($Phase -eq 'baseline' -and $originalProject) {
    $frozen = Get-Content -LiteralPath (Join-Path $job 'build/r5/baseline/received/runtime.json') -Raw | ConvertFrom-Json
    if (Compare-Object ($frozen | ForEach-Object {"$($_.path) $($_.sha256)"}) ($manifest | ForEach-Object {"$($_.path) $($_.sha256)"})) {
        throw '接收版与清单不符，停止复测'
    }
}
$machine = Get-CimInstance Win32_OperatingSystem
[ordered]@{utc=[datetime]::UtcNow.ToString('o'); phase=$Phase; os=$machine.Caption
    cpu=(Get-CimInstance Win32_Processor | Select-Object -First 1).Name
    ram_kib=$machine.TotalVisibleMemorySize; free_before_kib=$machine.FreePhysicalMemory
    engine=(& $Engine --headless --version); render='headless, disabled'
    measurement='Windows process peak working set at checkpoint; private bytes current; all bytes'
} | ConvertTo-Json | Set-Content -Encoding utf8 -LiteralPath (Join-Path $result 'context.json')

function Measure-Service([string]$test, [string]$entry, [string]$success) {
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $Engine
    $start.WorkingDirectory = $job
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = $start.StandardErrorEncoding = [Text.Encoding]::UTF8
    foreach ($part in @('--headless','--disable-render-loop','--path',$project,'--quit-after','180',
            '--script',"res://tools/$entry.gd",'--',$Phase,$test)) {
        $start.ArgumentList.Add($part)
    }
    if ($Matched) { $start.ArgumentList.Add('matched') }
    $proc = [Diagnostics.Process]::Start($start)
    $stderr = $proc.StandardError.ReadToEndAsync()
    $worker = $null
    $prefix = ''
    $measure = $test -in 'route','low'
    if ($measure) {
        while ($null -ne ($line = $proc.StandardOutput.ReadLine())) {
            $prefix += "$line`n"
            if ($line -match '^R5_WORKER (\d+)$') {
                $worker = [Diagnostics.Process]::GetProcessById([int]$Matches[1])
                break
            }
        }
    }
    $stdout = $proc.StandardOutput.ReadToEndAsync()
    $time = [Diagnostics.Stopwatch]::StartNew()
    $samples = [Collections.Generic.List[object]]::new()
    while ($worker -and !$worker.HasExited) {
        $worker.Refresh()
        try {
            $samples.Add([pscustomobject]@{ms=$time.ElapsedMilliseconds;pid=$worker.Id;rss=$worker.WorkingSet64
                peak=$worker.PeakWorkingSet64;private_bytes=$worker.PrivateMemorySize64})
        } catch { if (!$worker.HasExited) { throw } }
        if ($worker.WaitForExit(6)) { break }
    }
    if ($worker) { $worker.Dispose() }
    if (!$proc.WaitForExit(15000)) { throw '启动器未按期退出' }
    $raw = $prefix + $stdout.GetAwaiter().GetResult()
    $err = $stderr.GetAwaiter().GetResult()
    $status = $proc.ExitCode
    $proc.Dispose()
    [IO.File]::WriteAllText((Join-Path $result "$test.stdout.txt"), $raw)
    [IO.File]::WriteAllText((Join-Path $result "$test.stderr.txt"), $err)
    if ($samples.Count) { $samples | Export-Csv -NoTypeInformation -LiteralPath (Join-Path $result "$test.memory.csv") }
    $peak = ($samples | ForEach-Object { $_.peak } | Measure-Object -Maximum).Maximum
    "[$test] exit=$status peak_bytes=$peak"
    $raw.TrimEnd().Split("`n")[-1]
    if ($err) { $err }
    if ($status -ne 0 -or $raw -notmatch $success -or $err -match 'ERROR:') { throw "自测失败 $test" }
    if ($measure -and $samples.Count -lt 2) { throw '无有效引擎进程采样' }
}

Measure-Service 'original' 'smoke_skyline' 'SKYLINE_SMOKE .*failed=0'
foreach ($mode in 'route','low') { Measure-Service $mode 'r5_probe' 'R5_RESULT .*"complete":true' }
if ($Phase -eq 'candidate' -and !$Matched) {
    Measure-Service 'plan' 'r5_capture' 'R5_VIEWS count=50 captured=0'
}
