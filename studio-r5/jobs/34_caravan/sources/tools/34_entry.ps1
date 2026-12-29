param([ValidateSet('Stage','Module','Guest','Check','Test','Boot')][string]$Mode='Test')
# 只使用本组的现成无窗口副本，不创建引擎、不导入、不碰编辑器配置。
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new($false)
$home34=(Get-Item -LiteralPath $PSScriptRoot).Parent.Parent.FullName
if ((Split-Path -Leaf $home34) -ne '34_caravan' -or $PWD.Path -ne $home34) { throw '在 34_caravan 根目录执行。' }
$exe34=Join-Path $home34 '.local/godot/Godot_v4.8-stable_win64_console.exe'
if (-not (Test-Path -LiteralPath $exe34) -or -not (Test-Path -LiteralPath '.local/godot/_sc_')) {throw '本组隔离引擎缺失，已停止。'}
$free34=[math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1024)
$space34=[math]::Round((Get-PSDrive -Name C).Free/1GB,2)
Write-Output "34 | $Mode | 可用 $free34 MiB | C 盘 $space34 GiB"
if ($free34 -lt 1100 -or $space34 -lt 110) { Write-Output '余量较低，本次未启动引擎。'; exit 75 }
$names34=@('APPDATA','LOCALAPPDATA','TEMP','TMP')
$previous34=@{}
foreach ($var34 in $names34) { $previous34[$var34]=[Environment]::GetEnvironmentVariable($var34,'Process') }
$rc34=1
try {
    $env:APPDATA=(Resolve-Path -LiteralPath .local/roaming).Path
    $env:LOCALAPPDATA=(Resolve-Path -LiteralPath .local/local).Path
    $env:TEMP=(Resolve-Path -LiteralPath .local/tmp).Path
    $env:TMP=$env:TEMP
    $log34=Join-Path $env:TEMP ('34_entry_'+$Mode+'_'+[guid]::NewGuid().ToString('N')+'.log')
    $opts34=@('--headless','--single-threaded-scene','--max-fps','30','--path','project','--log-file',$log34)
    if ($Mode -eq 'Boot') {
        $opts34+=@('--quit-after','9','--','--guest')
    } elseif ($Mode -eq 'Test') {
        $opts34+=@('--quit-after','750','--script','res://tests/verify.gd')
    } else {
        $scripts34=@{
            Stage='res://districts/glass_deep/34_caravan/34_stage.gd'
            Module='res://districts/glass_deep/34_caravan/34_module.gd'
            Guest='res://demo/34_guest.gd'
            Check='res://tests/verify.gd'
        }
        $opts34+=@('--check-only','--script',$scripts34[$Mode])
    }
    & $exe34 @opts34
    $rc34=$LASTEXITCODE
    if (Test-Path -LiteralPath $log34) {
        $text34=Get-Content -LiteralPath $log34 -Encoding UTF8 -Raw
        if ($text34 -match 'ERROR:|SCRIPT ERROR|SHADER ERROR|WARNING:') { $rc34=1 }
        if ($Mode -eq 'Test' -and $text34 -notmatch '34_ENTRY_PASS') { $rc34=1 }
        if ($Mode -eq 'Boot' -and $text34 -notmatch '34_GUEST_READY') { $rc34=1 }
    } else { $rc34=1 }
} finally {
    foreach ($var34 in $names34) { [Environment]::SetEnvironmentVariable($var34,$previous34[$var34],'Process') }
}
Write-Output "34 | $Mode | 退出 $rc34"
exit $rc34
