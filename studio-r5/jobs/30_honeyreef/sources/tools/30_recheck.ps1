param([string]$Tools = $env:HONEYREEF_TOOLS, [switch]$Realtime)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$job = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$local = Join-Path $PSScriptRoot '30_local.ps1'
$series = 't' + [DateTime]::UtcNow.Ticks.ToString() + '_' + $PID.ToString()
function Test-HoneyreefBudget {
    $drive = Get-PSDrive -Name 'C'
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $free = $os.FreePhysicalMemory/1MB
    Write-Output ('无窗口串行复测，内存余量 {0:N2} GiB，C 盘余量 {1:N2} GiB' -f $free, ($drive.Free/1GB))
    if ($free -lt 1) { throw '物理内存余量低于 1 GiB，本次只保留已完成的小型核验。' }
}
Test-HoneyreefBudget
& $local -Step smoke -Tools $Tools -Test 30_guest
& $local -Step run -Tools $Tools -Test 30_inventory
Test-HoneyreefBudget
& $local -Step run -Tools $Tools -Test 30_restart -Series $series -Phase write -Realtime:$Realtime
& $local -Step run -Tools $Tools -Test 30_restart -Series $series -Phase read -Realtime:$Realtime
$pidList = @()
foreach ($phase in @('write','read')) {
    $file = Join-Path $job ".scratch\logs\run-30_restart-$phase.log"
    $raw = [IO.File]::ReadAllText($file)
    if ($raw -notmatch "进程 (\d+)  测试册 $series") { throw '分册号或进程记录不匹配。' }
    $pidList += $Matches[1]
}
if ($pidList[0] -eq $pidList[1]) { throw '两个测试进程标识相同，需重新核验。' }
Test-HoneyreefBudget
& $local -Step verify -Tools $Tools -Test 30_accept -Realtime:$Realtime
Test-HoneyreefBudget
& $local -Step run -Tools $Tools -Test 30_live -Realtime:$Realtime
Write-Output "串行复测结束。分册 $series，写入和读取进程分别为 $($pidList[0])、$($pidList[1])。"
