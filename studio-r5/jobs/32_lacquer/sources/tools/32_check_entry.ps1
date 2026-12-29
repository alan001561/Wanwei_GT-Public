param([string]$ProjectRoot = "")
$ErrorActionPreference="Stop"
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$base=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "../..")).Path
if (-not $ProjectRoot) { $ProjectRoot = Join-Path $base "project" }
$p=(Resolve-Path -LiteralPath $ProjectRoot).Path
$strict=[Text.UTF8Encoding]::new($false,$true)
$all=Get-ChildItem -LiteralPath $p -Recurse -File -Force | Where-Object { $_.Extension -in ".gd",".tscn",".gdshader",".godot" -and $_.FullName -notmatch "[\\/]\.godot[\\/]" }
$deps=@{}
$count=0
$edges=0
foreach ($file in $all) {
    $key=[IO.Path]::GetRelativePath($p,$file.FullName).Replace('\','/')
    $deps[$key]=@()
    $text=[IO.File]::ReadAllText($file.FullName,$strict)
    if ($key -eq "project.godot" -and $text -notmatch 'run/main_scene="res://demo/32_guest.tscn"') { throw "主入口改变" }
    foreach ($m in [regex]::Matches($text,'(?:"(res://[^"]+)"|(?:load|preload)\("([^"]+)"\))')) {
        $resource=if($m.Groups[1].Success){$m.Groups[1].Value}else{$m.Groups[2].Value}
        $target=if($resource.StartsWith('res://')){
            [IO.Path]::GetFullPath((Join-Path $p $resource.Substring(6)))
        }else{
            [IO.Path]::GetFullPath((Join-Path $file.DirectoryName $resource))
        }
        if (-not $target.StartsWith($p+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw "$key 引用越界" }
        $relative=[IO.Path]::GetRelativePath($p,$target).Replace('\','/')
        if (-not (Test-Path -LiteralPath $target)) { throw "$key 引用缺失 $relative" }
        if ($key.StartsWith('districts/') -and -not $relative.StartsWith('districts/glass_deep/32_lacquer/')) { throw "$key 运行区引用外部路径 $relative" }
        $deps[$key]+=$relative
        $edges++
    }
    $count++
}
$seen=@{}
$pending=[Collections.Generic.Queue[string]]::new()
$pending.Enqueue('project.godot')
while($pending.Count -gt 0) {
    $item=$pending.Dequeue()
    if ($seen.ContainsKey($item)) { continue }
    $seen[$item]=$true
    foreach($ref in $deps[$item]){ $pending.Enqueue($ref) }
}
foreach($needed in @('demo/32_guest.gd','demo/32_dial.gd','demo/32_chime.gd','demo/32_archive.gd','districts/glass_deep/32_lacquer/module.tscn','districts/glass_deep/32_lacquer/32_module.gd')){
    if (-not $seen.ContainsKey($needed)) { throw "独立入口未覆盖 $needed" }
}
$old=[ordered]@{
    'demo/32_guest.tscn'='DD356A6BE92FD344F037060624D97D7BC02CB09C4674278066F7EED597004BB5'
    'districts/glass_deep/32_lacquer/32_module.gd'='BBA02A2A392034B8B16398D219DEBE20759913DEC4482C71EA42921C611A7BB9'
}
foreach ($key in $old.Keys) {
    $sha=(Get-FileHash -LiteralPath (Join-Path $p $key) -Algorithm SHA256).Hash
    if ($sha -ne $old[$key]) { throw "入口修复前的 $key 摘要发生变化" }
    "修复前后相同　$sha　$key"
}
"扫描 $count 个资源，核对 $edges 条静态路径，缺失 0，越界 0。"
"从工程入口可达 $($seen.Count) 个文件或保留目录（含工程配置与存档目录）。"
$seen.Keys | Sort-Object | ForEach-Object {"  $_"}
"32_ENTRY_CHECK_PASS"
