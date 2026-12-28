$ErrorActionPreference='Stop'
$job=Split-Path -Parent $PSScriptRoot
$module=Join-Path $job 'project/districts/glass_tide/modules/04_rooms'
$archive=Join-Path $PSScriptRoot 'received_r5.zip'
$base=@{}
$zip=[IO.Compression.ZipFile]::OpenRead($archive)
try {
    foreach ($file in $zip.Entries) {
        if (!$file.Name) {continue}
        $input04=$file.Open()
        try { $base[$file.FullName.Replace('\','/')]=(Get-FileHash -InputStream $input04).Hash }
        finally { $input04.Dispose() }
    }
} finally { $zip.Dispose() }
$records=foreach ($file in Get-ChildItem -LiteralPath $module -Recurse -File | Sort-Object FullName) {
    $relative='04_rooms/'+[IO.Path]::GetRelativePath($module,$file.FullName).Replace('\','/')
    $hash=(Get-FileHash -LiteralPath $file.FullName).Hash
    $same=$base[$relative] -eq $hash
    if (!$same -and $file.Name -in 'rooms.json','module.tscn') { throw "原始合同被改动：$relative" }
    if ($file.Extension -eq '.glb' -and !$same) { throw "原始餐具被改动：$relative" }
    [pscustomobject]@{path=$relative;bytes=$file.Length;sha256=$hash;received_equal=$same}
}
$models=@($records | Where-Object path -Like '*.glb')
if ($models.Count -ne 12 -or @($models.sha256 | Sort-Object -Unique).Count -ne 12) { throw '模型数量或去重不符' }
foreach ($entry in $base.Keys) {
    if ($entry.StartsWith('04_rooms/') -and $entry -notin $records.path) { throw "接收版文件缺失：$entry" }
}
$info=[ordered]@{
    received_zip_sha256=(Get-FileHash -LiteralPath $archive).Hash
    anchors=(Get-Content -LiteralPath (Join-Path $PSScriptRoot 'evidence/r5_probe.log') -Encoding utf8 | Where-Object {$_ -like '旧挂点=*'})
    unique_glb=$models.Count
    runtime_files=$records
}
$dest=Join-Path $PSScriptRoot 'evidence/runtime_sha256.json'
[IO.File]::WriteAllText($dest,($info | ConvertTo-Json -Depth 5),[Text.UTF8Encoding]::new($false))
Write-Output "原件校验 PASS | 模型=$($models.Count) | 运行文件=$($records.Count) | $($info.anchors)"
