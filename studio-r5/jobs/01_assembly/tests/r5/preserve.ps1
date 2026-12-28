# 仅用于首次保存总控下发的 01 原件；已有任何备份时均不覆盖。
$ErrorActionPreference = 'Stop'
$group = (Get-Item -LiteralPath $PSScriptRoot).Parent.Parent.FullName
$source = Join-Path $group 'project'
$backup = Join-Path $group 'r5/rollback'
$files = [ordered]@{
    'districts/glass_tide/glass_tide_island.gd' = '101768A6D6789E757FC82103FE8B392BD52494FE455AAB9E5CA8770D1FA08A9D'
    'districts/glass_tide/glass_tide_streamer.gd' = '731403EADB1632067F5EB450DB925C7B2DF75E2D1E934F90C4B8F91A3FB7663A'
    'districts/glass_tide/island.tscn' = '6C0E01AF06A26076DE709E38548F6092AC48559EAAA1BD3F3ECD5AAE2679FFAA'
    'voyage/soundings.gd' = '41AF2072214313465DA396C68C480419665E7556CF4A314AFF4779EF77C260D9'
}
if (Test-Path -LiteralPath $backup) { throw '已保全，拒绝覆盖' }
foreach ($name in $files.Keys) {
    if ((Get-FileHash -LiteralPath (Join-Path $source $name)).Hash -ne $files[$name]) {
        throw "下发快照不是指定版本：$name"
    }
}
foreach ($name in $files.Keys) {
    $to = Join-Path $backup $name
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
    [IO.File]::Copy((Join-Path $source $name),$to,$false)
    if ((Get-FileHash -LiteralPath $to).Hash -ne $files[$name]) { throw "回读失败：$name" }
    Write-Output "原件回读一致 $name $($files[$name])"
}
