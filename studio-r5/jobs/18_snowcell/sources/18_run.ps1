param(
    [ValidateSet('版本','导入','复验','试玩','访客','镜头','长测','核图','检查','角色','地层')][string]$Mode='复验',
    [string]$Godot='',
    [string]$PathToCheck='res://tests/verify.gd',
    [string]$Actor='',
    [ValidatePattern('^[a-zA-Z0-9_]{0,42}$')][string]$Label=''
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if (!$Godot) {
    $dir = [IO.DirectoryInfo]::new($root)
    while ($dir) {
        $candidate = Join-Path $dir.FullName '.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { $Godot = $candidate; break }
        $dir = $dir.Parent
    }
    if (!$Godot) { $Godot = (Get-Command 'godot' -ErrorAction Stop).Source }
}
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$old = @{}
foreach ($key in @('APPDATA','LOCALAPPDATA','TMP','TEMP','USERPROFILE','XDG_CONFIG_HOME','XDG_CACHE_HOME','XDG_DATA_HOME')) {
    $old[$key] = [Environment]::GetEnvironmentVariable($key,'Process')
    $newdir = Join-Path $root "sandbox/profile/$key"
    [void][IO.Directory]::CreateDirectory($newdir)
    [Environment]::SetEnvironmentVariable($key,$newdir,'Process')
}
$modes = @{
    '版本' = @('--headless','--version')
    '地层' = @('--headless','--path','project','--script','res://tests/18_strata.gd')
    '导入' = @('--headless','--path','project','--import')
    '检查' = @('--headless','--path','project','--script',$PathToCheck,'--check-only')
    '复验' = @('--headless','--path','project','--script','res://tests/verify.gd')
    '试玩' = @('--headless','--path','project','--fixed-fps','60','--quit-after','120','--','--guest','--smoke')
    '访客' = @('--path','project','--rendering-driver','opengl3','--','--guest')
    '镜头' = @('--path','project','--rendering-driver','opengl3','--script','res://tests/18_review.gd','--','--guest','--proof')
    '长测' = @('--path','project','--rendering-driver','opengl3','--script','res://tests/18_review.gd','--','--guest','--long')
    '核图' = @('--headless','--path','project','--script','res://tests/18_review.gd','--','--inspect')
    '角色' = @('--headless','--path','project','--script','res://tests/18_review.gd','--','--actor-check')
}
Push-Location -LiteralPath $root
try {
    $arguments = $modes[$Mode]
    if ($Actor) {
        if (!$Actor.StartsWith('res://demo/18_guest/') -or $Actor.Contains('..')) {throw '人体只能来自演示层已核准的独立目录'}
        if ($arguments -notcontains '--') { $arguments += '--' }
        $arguments += "--actor=$Actor"
    }
    $output = & $Godot @arguments 2>&1
    $status = $LASTEXITCODE
    [void][IO.Directory]::CreateDirectory((Join-Path $root 'proof'))
    $suffix = if ($Label) { "_${Label}" } else { '' }
    $log = Join-Path $root "proof/18_${Mode}${suffix}.log"
    if (Test-Path -LiteralPath $log) {
        $log = Join-Path $root "proof/18_${Mode}${suffix}_$(Get-Date -Format 'yyyyMMdd_HHmmss_fff').log"
    }
    $output | ForEach-Object { "$_" } | Tee-Object -FilePath $log
    if (($output -join "`n") -match '(?m)^\s*(?:ERROR:|SCRIPT ERROR:|SHADER ERROR:|FATAL:)') { $status = 1 }
    if ($Mode -eq '复验' -and ($output -join "`n") -notmatch '18_snowcell 结果 \| 检查 [1-9]\d+ \| 失败 0 \| 通过') { $status = 1 }
    if ($Mode -eq '试玩' -and ($output -join "`n") -notmatch '无窗口试玩一秒') { $status = 1 }
} finally {
    Pop-Location
    foreach ($key in $old.Keys) { [Environment]::SetEnvironmentVariable($key,$old[$key],'Process') }
}
exit $status
