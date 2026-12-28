param(
    [string]$Godot = "",
    [string]$Project = "project",
    [string]$Script = "res://tests/verify.gd",
    [string]$Record = "25_verify.log",
    [switch]$Check,
    [switch]$Import,
    [switch]$Scene,
    [switch]$TraceEngine,
    [string[]]$Arguments = @(),
    [string]$RevisitSlot = "",
    [hashtable]$Receipt
)
$ErrorActionPreference = "Stop"
if ($RevisitSlot) {
    if (!$Scene -or $Import -or $RevisitSlot -cnotmatch '^entry_[0-9]+_[0-9]+_[0-9]+$') { throw '续读参数须为无窗口隔离档标识' }
    $Arguments += "--25-revisit=$RevisitSlot"
}
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
if (!$Godot) {
    $Godot = Join-Path $root "../../../../../.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe"
    if (!(Test-Path -LiteralPath $Godot)) { $Godot = (Get-Command godot).Source }
}
$engine = (Resolve-Path -LiteralPath $Godot).Path
$projectDir = (Resolve-Path -LiteralPath (Join-Path $root $Project)).Path
if (!$projectDir.StartsWith($root + [IO.Path]::DirectorySeparatorChar) -or [IO.Path]::GetFileName($Record) -ne $Record -or $Record -notmatch '^[\w.-]+\.log$') {throw "目标必须在本组内，记录名须为单个 .log 文件名"}
$encoding = [Text.UTF8Encoding]::new($false)
$psi = [Diagnostics.ProcessStartInfo]::new()
$psi.WorkingDirectory = $root
$psi.FileName = $engine
$psi.UseShellExecute = $false
$psi.CreateNoWindow = $true
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$psi.StandardOutputEncoding = $encoding
$psi.StandardErrorEncoding = $encoding
foreach($key in @("APPDATA","LOCALAPPDATA","TEMP","TMP","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME")) {
    $box = Join-Path $root (".local/"+$key)
    [IO.Directory]::CreateDirectory($box) | Out-Null
    $psi.Environment[$key] = $box
}
[IO.Directory]::CreateDirectory((Join-Path $root 'proof')) | Out-Null
foreach ($arg25 in @("--headless","--path",$projectDir,"--max-fps","60","--log-file",(Join-Path $root ".local/engine.log"))) { $psi.ArgumentList.Add($arg25) }
if ($TraceEngine) { $psi.ArgumentList.Add("--verbose") }
if ($Import) { $psi.ArgumentList.Add("--import") }
elseif ($Scene) { $psi.ArgumentList.Add("--quit-after"); $psi.ArgumentList.Add("12") }
else {
    if ($Check) { $psi.ArgumentList.Add("--check-only") }
    $psi.ArgumentList.Add("--script")
    $psi.ArgumentList.Add($Script)
}
if ($Arguments.Count) { $psi.ArgumentList.Add("--"); foreach ($a25 in $Arguments) {$psi.ArgumentList.Add($a25)} }
$began = [DateTimeOffset]::UtcNow
$process = [Diagnostics.Process]::Start($psi)
$out25 = $process.StandardOutput.ReadToEndAsync()
$err25 = $process.StandardError.ReadToEndAsync()
$timeout = $false
if ($Import) {
    $process.WaitForExit()
} elseif (!$process.WaitForExit(120000)) {
    # 仅处置本次脚本亲自启动的无窗口子进程。
    $timeout = $true
    if (!$process.HasExited) { $process.Kill() }
    $process.WaitForExit()
}
$raw = $out25.Result + $err25.Result
$code = $process.ExitCode
$process.Dispose()
$clean = $raw.Replace($root,"<25_moonpool>").Replace($root.Replace('\','/'),"<25_moonpool>")
if ($env:USERPROFILE) { $clean=$clean.Replace($env:USERPROFILE,'<本地用户>').Replace($env:USERPROFILE.Replace('\','/'),'<本地用户>') }
$log25 = Join-Path $root ("proof/"+$Record)
[IO.File]::WriteAllText($log25,$clean,$encoding)
Write-Output $clean
$expected = if ($Arguments -contains '--guest') { '--guest' } else { '默认' }
$position25 = if ($RevisitSlot) { '\([0-9.]+, -228\.0, [0-9.]+\)' } else { '\(8192\.0, -228\.0, 0\.0\)' }
$fresh25 = if ($RevisitSlot) { 'false' } else { 'true' }
$startup = "(?m)^25_moonpool 主场景就绪  路径 res://demo/25_guest\.tscn  物理帧 5  相机 true  落脚 ($position25)  时间推进 0\.0833  档案隔离 true  工程直启 true  参数 $expected  新档 $fresh25\r?$"
$loaded25 = [regex]::Match($raw,'(?m)^25_moonpool 跨进程续档  版本序号 5  进度 3  交互 back  状态 walk  上岸 1  成羹 1  放归 1  荷灯 true  双碗 true\r?$')
$slot25 = [regex]::Match($raw,'(?m)^入口隔离槽  (entry_[0-9]+_[0-9]+_[0-9]+)\r?$')
$saved25 = [regex]::Match($raw,'(?m)^入口续档  归点 (\([0-9.]+, -228\.0, [0-9.]+\))  版本序号 5  进度 3  结算 \[1, 2, 3\]\r?$')
$verify = !$Import -and !$Scene -and !$Check -and $Script -eq 'res://tests/verify.gd'
$summary25 = [regex]::Match($raw,'(?m)^结果  检查 ([1-9]\d*) 项  失败 (\d+) 项  总耗时 ([0-9.]+) 秒')
$entry25 = [regex]::Match($raw,'(?m)^独立入口结果  检查 ([1-9]\d*) 项  失败 (\d+) 项  操作模拟 ([1-9]\d*) 步')
$status = $code
$why = ''
if ($timeout) { $status=124; $why='轻量检查超时' }
elseif ($code) { $why="引擎退出码 $code" }
elseif ($raw -match '(?im)^\s*(SCRIPT ERROR|ERROR|SHADER ERROR|USER ERROR):') { $status=1; $why='引擎报告错误' }
elseif ($raw -match '(?im)^\s*(WARNING: .*leaked at exit|Leaked instance:)') { $status=3; $why='有未释放的对象' }
elseif ($Scene -and [regex]::Matches($raw,$startup).Count -ne 1) { $status=2; $why="未收到唯一的工程直启确认（$expected）" }
elseif ($RevisitSlot -and !$loaded25.Success) { $status=7; $why='独立进程未能从归点恢复成品、环境与结算' }
elseif ($verify -and (!$summary25.Success -or !$entry25.Success -or $summary25.Groups[2].Value -ne '0' -or $entry25.Groups[2].Value -ne '0' -or !$saved25.Success -or !$slot25.Success)) {
    $status=4
    $why='缺少成功的入口、续档或总检查结论'
}
if ($null -ne $Receipt) {
    $Receipt['开始UTC']=$began.ToString('o')
    $Receipt['结束UTC']=[DateTimeOffset]::UtcNow.ToString('o')
    $Receipt['引擎']=[regex]::Match($raw,'Godot Engine v([^\s]+)').Groups[1].Value
    $Receipt['参数']=@($psi.ArgumentList | ForEach-Object { $_.Replace($root,'<25_moonpool>').Replace('\','/') })
    $Receipt['引擎退出码']=$code
    $Receipt['验证退出码']=$status
    $Receipt['说明']=$why
    $Receipt['日志']="proof/$Record"
    $Receipt['日志SHA256']=(Get-FileHash -Algorithm SHA256 -LiteralPath $log25).Hash.ToLowerInvariant()
    if ($Scene) {
        $boot25 = [regex]::Match($raw,$startup)
        $Receipt['直启回执']=$boot25.Value.Trim()
        $Receipt['落脚']=$boot25.Groups[1].Value
        if ($RevisitSlot) { $Receipt['续档回执']=$loaded25.Value.Trim() }
    }
    if ($verify -and $entry25.Success -and $summary25.Success) {
        $Receipt['总检查']=[int]$summary25.Groups[1].Value
        $Receipt['总失败']=[int]$summary25.Groups[2].Value
        $Receipt['其中入口检查']=[int]$entry25.Groups[1].Value
        $Receipt['其中入口失败']=[int]$entry25.Groups[2].Value
        $Receipt['操作步数']=[int]$entry25.Groups[3].Value
        $Receipt['隔离槽']=$slot25.Groups[1].Value
        $Receipt['归点']=$saved25.Groups[1].Value
    }
}
if ($why) { Write-Warning $why }
exit $status
