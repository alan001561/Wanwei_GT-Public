param([switch]$Record)
# 本轮只使用本组已存在的便携引擎。顺序启动，不导入、不渲染、不复制引擎。
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$group=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$project=Join-Path $group 'project'
$scratch=Join-Path $group '.scratch'
$portable=Join-Path $scratch 'engine'
$runner=Join-Path $portable 'Godot_v4.8-stable_win64_console.exe'
foreach ($item in @($runner,(Join-Path $portable 'Godot_v4.8-stable_win64.exe'),(Join-Path $portable '_sc_'))) {
    if (!(Test-Path -LiteralPath $item -PathType Leaf)) { throw "本组便携引擎或隔离标志缺失，停止，未创建副本。" }
}
$config=[IO.File]::ReadAllText((Join-Path $project 'project.godot'))
$scene=[regex]::Match($config,'(?m)^run/main_scene="res://([^"\r\n]+)"').Groups[1].Value
if ($scene -ne 'demo/24_walk.tscn' -or !(Test-Path -LiteralPath (Join-Path $project $scene) -PathType Leaf)) {
    throw "主场景配置或文件缺失，当前值为 $scene"
}
$before=@{}
foreach ($name in @('APPDATA','LOCALAPPDATA','TMP','TEMP')) { $before[$name]=[Environment]::GetEnvironmentVariable($name,'Process') }
try {
    foreach ($folder in @('roaming','local','temp','logs')) { [void][IO.Directory]::CreateDirectory((Join-Path $scratch $folder)) }
    $env:APPDATA=Join-Path $scratch 'roaming'
    $env:LOCALAPPDATA=Join-Path $scratch 'local'
    $env:TEMP=Join-Path $scratch 'temp'
    $env:TMP=$env:TEMP
    $runs=@(
        @{Name='smoke'; Options=@('--quit-after','18','--','--guest','--24-test')},
        @{Name='verify'; Options=@('--script','res://tests/verify.gd')},
        @{Name='verify_repeat'; Options=@('--script','res://tests/verify.gd')}
    )
    $signatures=@()
    foreach ($run in $runs) {
        $key=$run.Name
        $args24=@('--headless','--path',$project,'--log-file',(Join-Path $scratch "logs/24_$key.log"))+$run.Options
        $text=& $runner @args24 2>&1
        $code=$LASTEXITCODE
        $log=($text | ForEach-Object { "$_".Replace($group,'[24_fanwood]').Replace($env:USERPROFILE,'[local]') }) -join "`n"
        Write-Output "$key  退出码 $code"
        Write-Output $log
        if ($code -ne 0 -or $log -match 'SCRIPT ERROR:|ERROR:|Parse Error:|^失败  ' -or $log -notmatch '24_fanwood 独立启动就绪  res://demo/24_walk\.tscn') {
            throw "$key 未拿到有效的独立入口反馈。"
        }
        if ($key -ne 'smoke') {
            if ($log -notmatch '24_fanwood 回归通过' -or $log -notmatch '失败 0  主场景实例 2' -or $log -notmatch '24_fanwood\.grain 缺字段') {
                throw "$key 缺少关键断言。"
            }
            $signatures+=($log.Split("`n") | Where-Object { $_ -match '^(实走|保存|再访|反馈|隔离故障注入)  ' }) -join "`n"
        }
        if ($Record) {
            [void][IO.Directory]::CreateDirectory((Join-Path $group 'proof'))
            [IO.File]::WriteAllText((Join-Path $group "proof/24_$key.log"),"$log`nexit=$code`n",[Text.UTF8Encoding]::new($false))
        }
    }
    if ($signatures.Count -ne 2 -or !$signatures[0] -or $signatures[0] -cne $signatures[1]) { throw '两轮的轨迹、状态或故障回退结果不一致。' }
    Write-Output '复跑一致，已核对实走坐标、交互反馈、存退、再访及缺字段回退。'
} finally {
    foreach ($name in $before.Keys) { [Environment]::SetEnvironmentVariable($name,$before[$name],'Process') }
}
