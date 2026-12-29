# 第二种独立解码器，只读取，不向磁盘解压。
param([string]$Root28=(Join-Path $PSScriptRoot '..\..'))
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new($false)
Add-Type -AssemblyName System.IO.Compression
$Vol28=Join-Path $Root28 'proof\volumes'
$Meta28=Get-Content -LiteralPath (Join-Path $Vol28 '28_volumes.json') -Encoding UTF8 -Raw | ConvertFrom-Json
$Stream28=[System.IO.MemoryStream]::new()
$Hash28=[System.Security.Cryptography.SHA256]::Create()
try {
    $I28=0
    foreach ($Part28 in $Meta28.parts) {
        $I28++
        $Expected28='28_oldoven-5.1.0.zip.'+$I28.ToString('000')
        if ($Part28.name -cne $Expected28) { throw '卷名或顺序不匹配' }
        $Bytes28=[System.IO.File]::ReadAllBytes((Join-Path $Vol28 $Expected28))
        if ($Bytes28.Length -ne $Part28.bytes -or [Convert]::ToHexString($Hash28.ComputeHash($Bytes28)) -ine $Part28.sha256) { throw '分卷未通过校验' }
        $Stream28.Write($Bytes28,0,$Bytes28.Length)
    }
    $Stream28.Position=0
    $Digest28=[Convert]::ToHexString($Hash28.ComputeHash($Stream28)).ToLowerInvariant()
    if ($Digest28 -cne $Meta28.archive_sha256) { throw '完整 ZIP 未通过校验' }
    $Stream28.Position=0
    $Zip28=[System.IO.Compression.ZipArchive]::new($Stream28,[System.IO.Compression.ZipArchiveMode]::Read,$true)
    try {
        if ($Zip28.Entries.Count -ne $Meta28.contents.Count) { throw '卷内文件数不符' }
        foreach ($Record28 in $Meta28.contents) {
            $Entry28=$Zip28.GetEntry($Record28.path)
            if ($null -eq $Entry28 -or $Entry28.Length -ne $Record28.bytes) { throw '卷内条目或长度不符' }
            $Source28=$Entry28.Open()
            try {
                if ([Convert]::ToHexString($Hash28.ComputeHash($Source28)) -ine $Record28.sha256) { throw ('条目摘要不符 '+$Record28.path) }
            } finally { $Source28.Dispose() }
        }
        Write-Output ('28 .NET 独立复读通过，分卷 '+$I28+'，ZIP 中央目录 '+$Zip28.Entries.Count+' 项，逐件长度与摘要一致。')
        Write-Output ('28 重组 ZIP SHA256 '+$Digest28)
    } finally { $Zip28.Dispose() }
} finally {
    $Stream28.Dispose()
    $Hash28.Dispose()
}
