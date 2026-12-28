param(
    [ValidateSet('All','Geometry','Walk','Parse','Surface','Entry','Compare')]
    [string]$Stage='All',
    [switch]$Gentle,
    [switch]$Record
)
# 一个进程结束后才启动下一个。只复用已有的本组便携副本。
$ErrorActionPreference='Stop'
$group=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$project=Join-Path $group 'project'
$scratch=Join-Path $group '.scratch'
$portable=Join-Path $scratch 'engine'
$runner=Join-Path $portable 'Godot_v4.8-stable_win64_console.exe'
$utf8=[Text.UTF8Encoding]::new($false)
foreach ($item in @($runner,(Join-Path $portable 'Godot_v4.8-stable_win64.exe'),(Join-Path $portable '_sc_'))) {
    if (!(Test-Path -LiteralPath $item -PathType Leaf)) { throw '缺本组便携引擎或隔离标志，未创建副本。' }
}
$config=[IO.File]::ReadAllText((Join-Path $project 'project.godot'))
if ($config -notmatch '(?m)^run/main_scene="res://demo/24_walk\.tscn"\s*$' -or !(Test-Path -LiteralPath (Join-Path $project 'demo/24_walk.tscn') -PathType Leaf)) {
    throw '独立主场景配置与可用入口不符。'
}
$previous=@{}
$outputEncoding=[Console]::OutputEncoding
foreach ($key in @('TEMP','TMP','APPDATA','LOCALAPPDATA')) { $previous[$key]=[Environment]::GetEnvironmentVariable($key,'Process') }
try {
    [Console]::OutputEncoding=$utf8
    foreach ($folder in @('temp','local','roaming','logs')) { [void][IO.Directory]::CreateDirectory((Join-Path $scratch $folder)) }
    $env:TEMP=Join-Path $scratch 'temp'
    $env:TMP=$env:TEMP
    $env:APPDATA=Join-Path $scratch 'roaming'
    $env:LOCALAPPDATA=Join-Path $scratch 'local'
    $steps=if ($Stage -eq 'All') { 'Geometry','Surface','Walk' } else { $Stage }
    foreach ($step in $steps) {
        $active=Get-CimInstance -ClassName Win32_Process -Filter "Name LIKE 'Godot%.exe'" |
            Where-Object { $_.ExecutablePath -like "$portable\*" -or $_.CommandLine -like "*$project*" }
        if ($active) { throw '本组已有运行中的引擎，未并行启动。' }
        $name='24_route_'+$step.ToLowerInvariant()
        $options=@('--headless','--path',$project,'--log-file',(Join-Path $scratch "logs/$name.log"))
        if ($step -eq 'Geometry') {
            $options+=@('--script','res://tests/24_route_geometry.gd')
            $marker='24_fanwood 几何自检通过'
        } elseif ($step -eq 'Parse') {
            $options+=@('--check-only','--script','res://tests/24_walk.gd')
            $marker='Godot Engine'
        } else {
            $freeMiB=[math]::Floor((Get-CimInstance -ClassName Win32_OperatingSystem).FreePhysicalMemory/1024)
            $freeGiB=[math]::Floor((Get-PSDrive -Name C).Free/1GB)
            if ($freeMiB -lt 1408 -or $freeGiB -lt 110) {
                throw "可用内存 $freeMiB MiB，C 盘可用 $freeGiB GiB。已保留断点，可用 -Stage Geometry 轻量核验。"
            }
            if ($step -eq 'Surface') {
                $options+=@('--script','res://tests/24_route_surface.gd')
                $marker='24_fanwood 地面射线通过'
            } elseif ($step -eq 'Entry') {
                $options+=@('--script','res://tests/verify.gd')
                $marker='24_fanwood 回归通过'
            } else {
                # 固定无窗口主循环的时间步。项目物理频率仍为 60 Hz，不更改移动器、倍速或速度上限。
                $hz=if ($step -eq 'Compare') { '60' } else { '12' }
                $options+=@('--fixed-fps',$hz,'--script','res://tests/24_walk.gd')
                if ($Gentle) { $options+=@('--','--24-gentle') }
                $marker='24_fanwood 四口实走通过'
            }
        }
        $lines=[Collections.Generic.List[string]]::new()
        & $runner @options 2>&1 | ForEach-Object {
            $line="$($_)".Replace($group,'[24_fanwood]').Replace($env:USERPROFILE,'[local]')
            $lines.Add($line)
            if ($line -notmatch '^区间  ') { Write-Output $line }
        }
        $code=$LASTEXITCODE
        $text=($lines -join "`n")+"`nexit=$code`n"
        Write-Output "$step  退出码 $code"
        if ($code -ne 0 -or $text -match '(?m)SCRIPT ERROR:|ERROR:|Parse Error:|^失败  ' -or !$text.Contains($marker)) {
            $failure=$name+'_failed_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff')+'.log'
            [IO.File]::WriteAllText((Join-Path $scratch "logs/$failure"),$text,$utf8)
            throw "$step 未通过，失败记录在 .scratch/logs/$failure"
        }
        if ($step -in 'Walk','Compare') {
            & (Join-Path $PSScriptRoot '24_route_audit.ps1') -Text $text
        }
        if ($step -eq 'Compare') {
            $first=[IO.File]::ReadAllText((Join-Path $group 'proof/24_route_walk.log'))
            $compare='^(交叉点物理复核|穿过桥区|止步|转身|路段|区间|单程|分账|账本|实走汇总|扣除|物理核验)  '
            $original=($first -split '\r?\n' | Where-Object { $_ -match $compare }) -join "`n"
            $repeat=($lines | Where-Object { $_ -match $compare }) -join "`n"
            if (!$original -or $original -cne $repeat) { throw '主循环 12 与 60 的实走轨迹或区间账不一致。' }
            Write-Output '主循环 12 与 60 对照通过，八程轨迹、方向区间、交互与物理核验一致。'
        }
        if ($Record -and $step -ne 'Parse') {
            [IO.File]::WriteAllText((Join-Path $group "proof/$name.log"),$text,$utf8)
        }
    }
} finally {
    [Console]::OutputEncoding=$outputEncoding
    foreach ($key in $previous.Keys) { [Environment]::SetEnvironmentVariable($key,$previous[$key],'Process') }
}
