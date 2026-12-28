# 轻量复核。读取现有引用、文件与原始日志，不启动编辑器，不修改任何档案。
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$work = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$root = Join-Path $work 'project'
$prefix = $root + [IO.Path]::DirectorySeparatorChar
$strict = [Text.UTF8Encoding]::new($false,$true)
$errorsFound = [Collections.Generic.List[string]]::new()
$references = 0
$sourcesChecked = 0
$files = Get-ChildItem -LiteralPath $root -Recurse -File |
    Where-Object { $_.Extension -in '.godot','.gd','.tscn','.tres' -and $_.FullName -notmatch '[\\/]\.(godot|19_local)[\\/]' }
foreach ($item in $files) {
    $sourcesChecked++
    $body = [IO.File]::ReadAllText($item.FullName,$strict)
    foreach ($found in [regex]::Matches($body,'(?:\bpreload\(\s*|\bload\(\s*|\bpath\s*=\s*|run/main_scene\s*=\s*)"([^"]+)"')) {
        $target = $found.Groups[1].Value
        $references++
        if ($target.StartsWith('res://')) {
            $full = [IO.Path]::GetFullPath((Join-Path $root $target.Substring(6)))
        } elseif ($target.Contains(':') -or [IO.Path]::IsPathRooted($target)) {
            $errorsFound.Add("越界 $($item.Name) $target")
            continue
        } else {
            $full = [IO.Path]::GetFullPath((Join-Path $item.DirectoryName $target))
        }
        if (!$full.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or ![IO.File]::Exists($full)) {
            $errorsFound.Add("引用异常 $($item.Name) $target")
        }
    }
}
"静态检查 · $sourcesChecked 个文本源，$references 处字面路径"
foreach ($name in @('19_play.log','19_verify.log')) {
    $path = Join-Path $work "proof/$name"
    $log = [IO.File]::ReadAllText($path,$strict)
    if ($log -match '(?m)^(?:SCRIPT ERROR|ERROR|未通过)') { $errorsFound.Add("运行日志出现异常 $name") }
    if ($name -eq '19_verify.log' -and $log -notmatch '(?m)^19_ENTRY_OK\s*$') { $errorsFound.Add('缺少入口验证结束标记') }
    if ($name -eq '19_verify.log' -and $log -notmatch '(?m)^核验 [1-9]\d* 项 · 失败 0 · \[\]\s*$') { $errorsFound.Add('入口验证未通过') }
    if ($name -eq '19_play.log' -and $log -notmatch '独立试玩就绪.*无写入') { $errorsFound.Add('缺少无写入启动标记') }
    $newer = @($files | Where-Object { $_.LastWriteTimeUtc -gt (Get-Item -LiteralPath $path).LastWriteTimeUtc })
    if ($newer.Count -gt 0) { $errorsFound.Add("日志早于源码 $name") }
}
"入口与证据摘要 · 相对路径 | 字节 | SHA-256"
foreach ($rel in @('project/project.godot','project/19_demo/19_demo.tscn','project/19_demo/19_demo.gd',
    'project/19_demo/19_panel.gd','project/19_demo/19_routes.gd','project/19_demo/19_feet.gd','project/19_demo/19_store.gd',
    'project/districts/glass_deep/19_emberkiln/module.tscn','project/tests/verify.gd',
    'proof/19_before_entry.log','proof/19_entry_tray_failure.log','proof/19_entry_bridge_failure.log',
    'proof/19_entry_pre_touch.log','proof/19_entry_touch_failure.log','proof/19_play.log','proof/19_verify.log',
    'sources/19_续作提示词.md','sources/19_run.ps1','sources/19_entry_audit.ps1')) {
    $path = Join-Path $work $rel
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLowerInvariant()
    "$rel | $((Get-Item -LiteralPath $path).Length) | $hash"
}
"异常总数 $($errorsFound.Count)"
if ($errorsFound.Count -gt 0) {
    $errorsFound
    exit 1
}
