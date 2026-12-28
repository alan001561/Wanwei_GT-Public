param(
    [ValidateSet('check','import','verify','walk','play','capture','bench','guest','contact','audio','smoke','kiln','world','tour','lamp','objects','survey','framing','roads','replay','books')]
    [string]$Mode = 'verify',
    [string]$Engine = '',
    [string]$Gd = 'res://tests/verify.gd',
    [ValidatePattern('^[a-z0-9_]{0,32}$')][string]$Tag = '',
    [switch]$EngineDetail,
    [switch]$Brief
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
. (Join-Path $PSScriptRoot '19_files.ps1')
$work = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if (![IO.File]::Exists((Join-Path $work 'project/project.godot'))) { throw '缺少本组工程' }
if (Test-Path -LiteralPath (Join-Path $work 'ready.json')) { throw '固定版仅供回读。请先在本组中还原到空白复测目录，再运行复测。' }
$logs = Join-Path $work 'proof/R5.19.1'
$record = "19_$Mode" + $(if ($Tag) {"_$Tag"} else {''})
if (!$Engine) {
    $cursor = [IO.DirectoryInfo]::new($work)
    while ($null -ne $cursor) {
        $candidate = Join-Path $cursor.FullName '.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'
        if ([IO.File]::Exists($candidate)) { $Engine=$candidate; break }
        $cursor = $cursor.Parent
    }
}
if (!$Engine) { throw '请用 -Engine 传入 Godot 控制台程序' }
foreach ($folder in @('proof/R5.19.1','scratch','scratch/tmp','scratch/local','scratch/roaming','scratch/profile')) {
    [void][IO.Directory]::CreateDirectory((Join-Path $work $folder))
}
$launch = [Diagnostics.ProcessStartInfo]::new()
$launch.WorkingDirectory=$work
$launch.FileName=$Engine
$launch.UseShellExecute=$false
$launch.CreateNoWindow=$true
$launch.Environment['LOCALAPPDATA']=Join-Path $work 'scratch/local'
$launch.Environment['APPDATA']=Join-Path $work 'scratch/roaming'
$launch.Environment['USERPROFILE']=Join-Path $work 'scratch/profile'
$launch.Environment['TEMP']=Join-Path $work 'scratch/tmp'
$launch.Environment['TMP']=$launch.Environment['TEMP']
$launch.RedirectStandardOutput=$true
$launch.RedirectStandardError=$true
$launch.StandardOutputEncoding=[Text.UTF8Encoding]::new($false)
$launch.StandardErrorEncoding=[Text.UTF8Encoding]::new($false)
$arguments = @('--path','project','--log-file',(Join-Path $work "scratch/$record.engine.log"))
if ($EngineDetail) { $arguments += '--verbose' }
if ($Mode -in 'capture','bench','guest','contact') {
    $arguments += @('--rendering-driver','opengl3','--','--guest',"--19-$Mode")
} else {
    $arguments += @('--headless')
    switch ($Mode) {
        'import' {$arguments += '--import'}
        'check' {$arguments += @('--check-only','--script',$Gd)}
        'play' {$arguments += @('--quit-after','900','--','--guest','--19-volatile','--19-play')}
        'verify' {$arguments += @('--script','res://tests/verify.gd')}
        default {$arguments += @('--quit-after','1200','--script',"res://tests/19_$Mode.gd")}
    }
}
foreach ($argument in $arguments) { $launch.ArgumentList.Add($argument) }
$proc = [Diagnostics.Process]::Start($launch)
$stdout = $proc.StandardOutput.ReadToEndAsync()
$stderr = $proc.StandardError.ReadToEndAsync()
$proc.WaitForExit()
$raw = $stdout.Result + $stderr.Result
$clean = $raw.Replace($work, '<19>').Replace($env:USERPROFILE,'<本机>')
if (!$EngineDetail) { [IO.File]::WriteAllText((Join-Path $logs "$record.log"),$clean,[Text.UTF8Encoding]::new($false)) }
if ($Brief) {
    $lines = $clean -split '\r?\n'
    $lines | Select-String -Pattern '未通过|SCRIPT ERROR:|WARNING:|ERROR:|19_[A-Z]+_OK|失败|噪声|复入|轮轴|内存合成|首遍|去重|独立试玩就绪.*无写入' | ForEach-Object { [Console]::WriteLine($_.Line) }
} else { [Console]::Write($clean) }
if ($proc.ExitCode -ne 0) { exit $proc.ExitCode }
if ($raw -match '(?m)^\s*(?:SCRIPT ERROR:|ERROR:|WARNING:|未通过|独立入口验证超时)') { exit 2 }
if ($Mode -notin 'check','guest','import') {
    $marker = Get-KilnMarker $Mode
    if ($raw.TrimEnd() -cnotmatch "(?:^|\n)$marker(?: · [^\r\n]+)?$") {
        [Console]::Error.WriteLine("没有收到 $marker 完成行，当前结果不计通过。")
        exit 3
    }
}
