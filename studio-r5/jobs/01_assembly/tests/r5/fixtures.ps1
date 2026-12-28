#requires -Version 7.2
# 只处理本次无窗口试验的副本。按摘要存一次，避免把其他组的 .gd 散放到主工程。
function Restore-Inputs([string]$folder,[string]$manifest,[string]$store,[string]$groupRoot) {
    $destination=[IO.Path]::GetFullPath($folder)+[IO.Path]::DirectorySeparatorChar
    $zip=[IO.Compression.ZipFile]::OpenRead($store)
    try {
        foreach ($line in Get-Content -LiteralPath $manifest -Encoding utf8) {
            if ($line -notmatch '^([0-9A-F]{64})  (.+)$') { throw '测试输入清单格式异常' }
            $hash=$Matches[1]
            $rel=$Matches[2]
            $file=[IO.Path]::GetFullPath((Join-Path $folder $rel))
            if (!$file.StartsWith($destination,[StringComparison]::OrdinalIgnoreCase) -or $rel.Contains('..') -or
                $rel.Contains(':') -or $rel.Contains('\')) { throw "拒绝越界 $rel" }
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file))
            if ($rel.StartsWith('survey/')) {
                [IO.File]::Copy((Join-Path $groupRoot $rel),$file,$false)
            } else {
                $entry=$zip.GetEntry($hash)
                if (!$entry) { throw "缺测试原件 $rel" }
                [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$file,$false)
            }
            if ((Get-FileHash -LiteralPath $file).Hash -ne $hash) { throw "测试原件不符 $rel" }
        }
    } finally { $zip.Dispose() }
}

function Save-TestInputs {
    $group=(Get-Item -LiteralPath $PSScriptRoot).Parent.Parent
    $inputs=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'inputs')
    $store=Join-Path $PSScriptRoot 'fixtures.zip'
    if ($group.Name -ne '01_assembly' -or $group.Parent.Parent.Parent.Name -ne 'gt-studio-r5' -or
        $inputs.LinkType -or $inputs.Parent.FullName -ne $PSScriptRoot -or (Test-Path -LiteralPath $store)) {
        throw '仅可首次归档本组本次测试的副本'
    }
    if (Get-ChildItem -LiteralPath $inputs.FullName -Recurse -Force | Where-Object LinkType) { throw '输入含链接' }
    $objects=@{}
    $verified=@{}
    foreach ($batch in Get-ChildItem -LiteralPath $inputs.FullName -Directory) {
        foreach ($case in Get-ChildItem -LiteralPath $batch.FullName -Directory) {
            $manifest=Join-Path $group.FullName "r5/evidence/$($batch.Name)/$($case.Name)-inputs.sha256"
            foreach ($line in Get-Content -LiteralPath $manifest -Encoding utf8) {
                if ($line -notmatch '^([0-9A-F]{64})  (.+)$') { throw '输入摘要异常' }
                $hash=$Matches[1]
                $rel=$Matches[2]
                $file=[IO.Path]::GetFullPath((Join-Path $case.FullName $rel))
                if (!$file.StartsWith($case.FullName+[IO.Path]::DirectorySeparatorChar) -or
                    (Get-FileHash -LiteralPath $file).Hash -ne $hash) { throw "副本已变更 $file" }
                $verified[$file]=$hash
                if ($rel.StartsWith('survey/')) {
                    if ((Get-FileHash -LiteralPath (Join-Path $group.FullName $rel)).Hash -ne $hash) { throw "海图已变更 $rel" }
                } else { $objects[$hash]=$file }
            }
        }
    }
    $all=Get-ChildItem -LiteralPath $inputs.FullName -Recurse -Force -File
    if ($all.Count -ne $verified.Count -or ($all | Where-Object { !$verified.ContainsKey($_.FullName) })) { throw '存在未登记副本' }
    $zip=[IO.Compression.ZipFile]::Open($store,[IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($hash in $objects.Keys | Sort-Object) {
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$objects[$hash],$hash)
        }
    } finally { $zip.Dispose() }
    $zip=[IO.Compression.ZipFile]::OpenRead($store)
    try {
        foreach ($hash in $objects.Keys) {
            $stream=$zip.GetEntry($hash).Open()
            try { $check=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream)) }
            finally { $stream.Dispose() }
            if ($check -ne $hash) { throw "回读失败 $hash" }
        }
    } finally { $zip.Dispose() }
    # 按已核实的单文件路径移除本次生成的冗余副本，留原件、逐批索引和回读过的测试库。
    foreach ($file in $all) {
        if ((Get-FileHash -LiteralPath $file.FullName).Hash -ne $verified[$file.FullName]) { throw '试验输入变动，停止清理' }
        Remove-Item -LiteralPath $file.FullName
    }
    foreach ($folder in Get-ChildItem -LiteralPath $inputs.FullName -Directory -Recurse | Sort-Object { $_.FullName.Length } -Descending) {
        [IO.Directory]::Delete($folder.FullName,$false)
    }
    Write-Output "输入副本 $($all.Count)；去重回读 $($objects.Count)；survey 仅使用原件。"
    Get-FileHash -LiteralPath $store
}
