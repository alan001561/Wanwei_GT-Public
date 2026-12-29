param([string] $VersionRoot="")
$ErrorActionPreference="Stop"
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
if (!$VersionRoot) { $VersionRoot=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "../..")).Path }
$base=(Resolve-Path -LiteralPath $VersionRoot).Path
$folder=Join-Path $base "proof/volumes"
$volumes=Get-Content -LiteralPath (Join-Path $folder "32_volumes.json") -Encoding utf8 -Raw | ConvertFrom-Json
function Get-LacquerDigest([byte[]] $Data) {
    return [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Data)).ToLowerInvariant()
}
$stream=[IO.MemoryStream]::new()
try {
    foreach ($part in $volumes.parts) {
        if ($part.path -notmatch '^32_payload\.zip\.[0-9]{3}$') {throw "分卷名错误"}
        $bytes=[IO.File]::ReadAllBytes((Join-Path $folder $part.path))
        if ($bytes.Length -ne $part.bytes -or (Get-LacquerDigest $bytes) -ne $part.sha256) {throw "分卷异常 $($part.path)"}
        $stream.Write($bytes,0,$bytes.Length)
    }
    if ($stream.Length -ne $volumes.bytes -or (Get-LacquerDigest $stream.ToArray()) -ne $volumes.sha256) {throw "重组摘要错误"}
    $stream.Position=0
    $archive=[IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Read,$true,[Text.Encoding]::UTF8)
    try {
        $seen=@{}
        foreach ($entry in $archive.Entries) {
            $relative=$entry.FullName
            if ($relative -notmatch '^(project|sources|proof|licenses)/' -or $relative -match '(^|/)\.\.(/|$)|[:\\]|\.sav$|/\.godot/' -or $seen.ContainsKey($relative)) {throw "分卷条目异常 $relative"}
            $disk=Join-Path $base $relative
            $inputFile=$entry.Open()
            try {
                $digest=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($inputFile)).ToLowerInvariant()
            } finally {$inputFile.Dispose()}
            if ((Get-FileHash -LiteralPath $disk -Algorithm SHA256).Hash -ne $digest -or (Get-Item -LiteralPath $disk).Length -ne $entry.Length) {throw "回读不一致 $relative"}
            $seen[$relative]=$true
        }
        if ($seen.Count -ne $volumes.members) {throw "条目数不符"}
        foreach ($key in @("project/project.godot","project/demo/32_guest.gd","project/tests/verify.gd","project/districts/glass_deep/32_lacquer/module.tscn")){
            if (-not $seen.ContainsKey($key)) {throw "分卷缺少 $key"}
        }
        "本地回读 $($volumes.parts.Count) 卷，合并 $($stream.Length) 字节，$($seen.Count) 个有效载荷文件逐项匹配。"
        "重组 SHA-256 $($volumes.sha256)"
    } finally {$archive.Dispose()}
} finally {$stream.Dispose()}
$ready=Join-Path $base "ready.json"
if (Test-Path -LiteralPath $ready) {
    $manifest=Get-Content -LiteralPath $ready -Encoding utf8 -Raw | ConvertFrom-Json
    if ($manifest.owner -ne "32_lacquer" -or $manifest.contract -ne "GT-D1.0" -or $manifest.depends_on.Count -ne 0 -or $manifest.entry -ne "res://districts/glass_deep/32_lacquer/module.tscn") {throw "清单归属或入口错误"}
    $actual=Get-ChildItem -LiteralPath $base -File -Force -Recurse | Where-Object {$_.FullName -ne $ready}
    $indexed=@{}
    foreach ($record in $manifest.files) {
        if ($record.path -notmatch '^(project|sources|proof|licenses)/' -or $record.path -match '(^|/)\.\.(/|$)|[:\\]|\.sav$|/\.godot/' -or $indexed.ContainsKey($record.path)) {throw "清单路径异常"}
        $disk=Join-Path $base $record.path
        if ((Get-Item -LiteralPath $disk).Length -ne $record.bytes -or (Get-FileHash -LiteralPath $disk -Algorithm SHA256).Hash -ne $record.sha256) {throw "清单文件异常 $($record.path)"}
        $indexed[$record.path]=$true
    }
    if ($actual.Count -ne $indexed.Count) {throw "清单外文件或重复路径"}
    "清单复核 $($indexed.Count) 个文件，字节数及 SHA-256 全部一致。"
}
"32_VOLUMES_PASS"
