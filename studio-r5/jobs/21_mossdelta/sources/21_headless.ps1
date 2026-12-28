param(
    [ValidateSet('verify','smoke','contact','walk','sound','geometry','inputs','perf','game','probes','assembly','shader','21_shallows','relay','ledger','wet')]
    [string] $Test = 'verify',
    [string] $Godot = '',
    [string] $Log = '',
    [string] $Slot = '',
    [int] $Leg = 0,
    [int] $Timeout = 150,
    [switch] $Trace
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$base = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if ($Log -and (Test-Path -LiteralPath (Join-Path $base 'ready.json'))) {throw '固定交件只向控制台输出。写新日志请使用工作副本。'}
if (-not $Godot) {
    foreach ($depth in @(5,7,8)) {
        $candidate=Join-Path $base (('../' * $depth)+'.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe')
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            $Godot=(Resolve-Path -LiteralPath $candidate).Path
            break
        }
    }
    if (-not $Godot) {$Godot = (Get-Command godot -ErrorAction Stop | Select-Object -First 1).Source}
}
$cache = [IO.Path]::GetFullPath((Join-Path $base '.run21'))
[void][IO.Directory]::CreateDirectory($cache)
$start = [Diagnostics.ProcessStartInfo]::new()
$start.FileName = $Godot
$start.WorkingDirectory = $base
$start.CreateNoWindow = $true
$start.UseShellExecute = $false
$start.RedirectStandardOutput = $true
$start.RedirectStandardError = $true
$start.StandardOutputEncoding = [Text.UTF8Encoding]::new($false)
$start.StandardErrorEncoding = [Text.UTF8Encoding]::new($false)
foreach ($name in @('APPDATA','LOCALAPPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME','TEMP','TMP','HOME','USERPROFILE')) {
    $start.Environment[$name] = $cache
}
foreach ($item in @('--headless','--path','project','--log-file',"$cache/21_godot.log",'--max-fps','0')) {
    $start.ArgumentList.Add($item)
}
if ($Test -eq 'smoke') {
    foreach ($item in @('--quit-after','3600','--','--guest','--r5-smoke')) { $start.ArgumentList.Add($item) }
} else {
    foreach ($item in @('--quit-after','3600','--script',"res://tests/$Test.gd")) { $start.ArgumentList.Add($item) }
    if ($Test -eq 'relay') {
        if ($Slot -cnotmatch '^relay_[0-9a-f]{32}$' -or $Leg -notin 1,2,3,4) {throw '跨进程测试目录或分段错误'}
        foreach($item in @('--',$Slot,"$Leg")) {$start.ArgumentList.Add($item)}
    }
}
if ($Trace) {$start.ArgumentList.Insert(0,'--verbose')}
$child = [Diagnostics.Process]::Start($start)
$stdout = $child.StandardOutput.ReadToEndAsync()
$stderr = $child.StandardError.ReadToEndAsync()
if (-not $child.WaitForExit($Timeout * 1000)) {
    $child.Kill($true)
    throw "本次 21 组 $Test 自测超时，已停止本次子进程"
}
$text = $stdout.Result + $stderr.Result
$text = $text.Replace($base,'<21_mossdelta>')
if ($Log) {
    if ($Log -notmatch '^[A-Za-z0-9_][A-Za-z0-9_.-]*\.log$') {throw '只接受本组 proof 下的日志名'}
    [void][IO.Directory]::CreateDirectory((Join-Path $base 'proof'))
    [IO.File]::WriteAllText((Join-Path $base "proof/$Log"), $text, [Text.UTF8Encoding]::new($false))
}
Write-Output $text
if ($child.ExitCode -ne 0) { exit $child.ExitCode }
if ($text -match '(SCRIPT ERROR|ERROR:|Parse Error|Assertion failed|leaked at exit|VERIFY_FAILED|GAME_FAILED)') { exit 1 }
if ($Test -eq 'verify' -and $text -notmatch '21_VERIFY_OK') {exit 1}
if ($Test -eq 'smoke' -and ($text -notmatch '渡口就绪' -or $text -notmatch '仍被引用的音频 0 / 15')) {exit 1}
if ($Test -in 'game','wet' -and $text -notmatch '21_GAME_OK') {exit 1}
if ($Test -eq 'relay' -and ($text -notmatch '21_RELAY_LEG_OK' -or $text -notmatch '仍被引用的音频 0 / 15')) {exit 1}
if ($Test -eq 'ledger' -and $text -notmatch '21_LEDGER_OK') {exit 1}
$endings=@{
    geometry='地貌检查耗时 \d+ ms，异常 0'
    assembly='结构异常 0'
    shader='界面结果 headless  异常 0'
    sound='弱引用仍在 0，异常 0'
    inputs='模拟输入 .+异常 0'
    contact='实测 40，实际截图 0，异常 0'
    perf='无窗口仅检查脚本可加载，不记帧率'
    walk='按米格交叉复核 \d+ 格'
    probes='缺失 0，河面 3 桥 4 出口 3'
}
if ($endings.ContainsKey($Test) -and $text -notmatch $endings[$Test]) { exit 1 }
