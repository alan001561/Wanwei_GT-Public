param(
    [ValidateSet('Smoke','Entry','Supper','Loops','Sound','Seams','Drafts','Save','Inputs','Sight','Clearance','Art','Sources','Geometry','Surface','Walk','CaptureParse','All')]
    [string]$Stage='Entry',
    [switch]$Record,
    [switch]$Parse,
    [switch]$PortableMother,
    [string]$Godot=''
)
# 串行轻测。已有本组便携引擎可直接使用。收件方可显式给自己的同版本便携引擎。
$ErrorActionPreference='Stop'
Add-Type -AssemblyName Microsoft.VisualBasic
$base=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$project=Join-Path $base 'project'
$scratch=Join-Path $base '.scratch'
if (!$Godot) { $Godot=Join-Path $scratch 'engine/Godot_v4.8-stable_win64_console.exe' }
$runner=(Resolve-Path -LiteralPath $Godot).Path
$engine=Split-Path $runner -Parent
if (!(Test-Path -LiteralPath (Join-Path $engine '_sc_')) -or !(Test-Path -LiteralPath (Join-Path $engine 'Godot_v4.8-stable_win64.exe'))) {
    throw '需要已隔离的 4.8 便携引擎，本工具不会创建或修改引擎。'
}
if (Test-Path -LiteralPath (Join-Path $base 'ready.json')) { throw '固定版只读。请在未携带 ready.json 的可写验收副本复跑。' }
$config=[IO.File]::ReadAllText((Join-Path $project 'project.godot'))
if ($config -notmatch '(?m)^run/main_scene="res://demo/24_walk.tscn"\s*$' -or !(Test-Path -LiteralPath (Join-Path $project 'demo/24_walk.tscn'))) {
    throw '请核对默认试玩入口。'
}
$cases=[ordered]@{
    Smoke=@('','独立启动就绪')
    Entry=@('verify','回归通过')
    Supper=@('24_loops','短线留席通过')
    Loops=@('24_loops','全区回路通过')
    Sound=@('24_sound_test','声场通过')
    Seams=@('24_seams','接缝通过')
    Drafts=@('24_drafts','风道通过')
    Save=@('24_save','中断恢复通过')
    Inputs=@('24_input_test','操控通过')
    Sight=@('24_sight','视点通过')
    Clearance=@('24_clearance','净空通过')
    Art=@('24_art','抽查挡道 0')
    Sources=@('24_sources','原件通过')
    Geometry=@('24_route_geometry','几何自检通过')
    Surface=@('24_route_surface','地面射线通过')
    Walk=@('24_walk','四口实走通过')
    CaptureParse=@('24_capture','Godot Engine')
}
$previous=@{}
$oldEncoding=[Console]::OutputEncoding
$utf8=[Text.UTF8Encoding]::new($false)
foreach ($key in @('TEMP','TMP','APPDATA','LOCALAPPDATA')) { $previous[$key]=[Environment]::GetEnvironmentVariable($key,'Process') }
try {
    [Console]::OutputEncoding=$utf8
    foreach ($folder in @('temp','local','roaming','logs')) { [void][IO.Directory]::CreateDirectory((Join-Path $scratch $folder)) }
    $env:TEMP=Join-Path $scratch 'temp'
    $env:TMP=$env:TEMP
    $env:APPDATA=Join-Path $scratch 'roaming'
    $env:LOCALAPPDATA=Join-Path $scratch 'local'
    $tasks=if ($Stage -eq 'All') { $cases.Keys | Where-Object {$_ -ne 'Supper'} } else { $Stage }
    foreach ($task in $tasks) {
        if (Get-Process -Name 'Godot*' -ErrorAction SilentlyContinue | Where-Object { $_.Path -and (Split-Path $_.Path -Parent) -eq $engine }) {
            throw '本次要用的便携引擎忙，已停止启动。'
        }
        $freeMemory=[math]::Floor([Microsoft.VisualBasic.Devices.ComputerInfo]::new().AvailablePhysicalMemory/1MB)
        $freeDisk=[math]::Floor((Get-PSDrive -Name C).Free/1GB)
        if (!$Parse -and $task -notin 'Geometry','CaptureParse' -and ($freeMemory -lt 1408 -or $freeDisk -lt 110)) {
            throw "内存余量 $freeMemory MiB，系统盘 $freeDisk GiB，仅保留轻量核验。"
        }
        $name='24_final_'+$task.ToLowerInvariant()
        $script,$marker=$cases[$task]
        $options=@('--headless','--path',$project,'--log-file',(Join-Path $scratch "logs/$name.log"))
        if (!$script) {
            $options+=@('--quit-after','18','--','--guest','--24-test')
        } else {
            if ($Parse -or $task -eq 'CaptureParse') { $options+='--check-only'; $marker='Godot Engine' }
            elseif ($task -in 'Supper','Loops','Walk','Entry','Save','Drafts') { $options+=@('--fixed-fps','12') }
            $options+=@('--script',"res://tests/$script.gd")
            if ($task -in 'Walk','Loops','Supper') { $options+=@('--','--24-gentle') }
            if ($task -eq 'Supper') { $options+='--24-short' }
            if ($task -eq 'Sound') { $options+=@('--','--24-audio-probe') }
            if ($task -eq 'Sources' -and $PortableMother) { $options+=@('--','--24-portable') }
        }
        $lines=[Collections.Generic.List[string]]::new()
        if ($task -eq 'CaptureParse') { $lines.Add("仅检查语法 --headless --check-only --script res://tests/24_capture.gd  未执行出图或图形计时") }
        Write-Output "本组无窗口 $task  可用内存 $freeMemory MiB  系统盘 $freeDisk GiB"
        & $runner @options 2>&1 | ForEach-Object {
            $line="$($_)".Replace($base,'[24_fanwood]').Replace($env:USERPROFILE,'[local]')
            $lines.Add($line)
            Write-Output $line
        }
        $code=$LASTEXITCODE
        $log=$lines -join "`n"
        $safe=$log -replace '(?:res|user|https?)://',''
        if ($code -ne 0 -or !$log.Contains($marker) -or $safe -match '(?m)SCRIPT ERROR:|ERROR:|Parse Error:|^失败  |^WARNING:|[A-Za-z]:[\\/]') {
            throw "$task 未获得无错误、可交付的通过回执，退出码 $code"
        }
        if ($Record -and !$Parse) {
            [void][IO.Directory]::CreateDirectory((Join-Path $base 'proof'))
            [IO.File]::WriteAllText((Join-Path $base "proof/$name.log"),"$log`nexit=$code`n",$utf8)
        }
        Write-Output "已退出 $task  $code"
    }
} finally {
    foreach ($key in $previous.Keys) { [Environment]::SetEnvironmentVariable($key,$previous[$key],'Process') }
    [Console]::OutputEncoding=$oldEncoding
}
