#requires -Version 7.4
param(
    [ValidateSet('Review','Seal','Check','Restore')]
    [string]$Mode = 'Check',
    [ValidatePattern('^R5\.[0-9]+\.[0-9]+$')]
    [string]$Version = 'R5.1.0'
)
# 工作根脚本。只读核对、组内预检、封存新版本和从本地分卷另目录回读。
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$home22 = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$utf22 = [Text.UTF8Encoding]::new($false,$true)
$entry22 = 'res://districts/glass_deep/22_bellarch/module.tscn'
$own22 = '22_bellarch'
$insidePackage = Test-Path -LiteralPath (Join-Path $home22 'ready.json') -PathType Leaf
if ($insidePackage -and $Mode -ne 'Check') { throw '固定版内的脚本只能检查清单。封存与回读在本组工作根执行。' }
if (-not $insidePackage -and (Split-Path -Leaf $home22) -ne $own22) { throw '目录归属不符' }
$target22 = if ($insidePackage) { $home22 } else { Join-Path $home22 "handoff/$Version" }
$vault22 = Join-Path $home22 "proof/仅本地回退/$Version"
$token22 = [DateTime]::UtcNow.ToString('yyyyMMdd_HHmmss_fff')+'_'+$PID

function Get-BellarchDigest([byte[]]$Data) {
    return [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Data)).ToLowerInvariant()
}
function Get-BellarchPath([string]$Base,[string]$Relative) {
    if ($Relative -notmatch '^(?:(?:project|sources|proof|licenses|research)/[^:\\]+|ready\.json|R5_(?:START|IMPROVEMENT)\.md)$' -or
        $Relative -match '(^|/)(?:\.|\.git|\.godot|\.local_22|\.capture_22|scratch|__pycache__)(?:/|$)|(^|/)\.\.|\.sav$|\.tmp$|\.pyc$|\.bak$|\.new$|//') {
        throw "清单路径越界或含缓存 $Relative"
    }
    $p = [IO.Path]::GetFullPath((Join-Path $Base $Relative))
    if (-not $p.StartsWith($Base+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw '路径越界' }
    return $p
}
function Assert-BellarchLocal([string]$Location) {
    $here = [IO.Path]::GetFullPath($Location)
    while ($here -ne $home22) {
        if (-not $here.StartsWith($home22+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw '文件未归属本组' }
        if ((Test-Path -LiteralPath $here) -and ((Get-Item -LiteralPath $here -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "拒绝连接 $here" }
        $here = [IO.Path]::GetDirectoryName($here)
    }
}
function New-BellarchRecord([string]$Name,[byte[]]$Content) {
    return [ordered]@{path=$Name;bytes=$Content.LongLength;sha256=(Get-BellarchDigest $Content)}
}
function Get-BellarchPlan {
    $items = @{}
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $home22 'project') -File -Recurse) {
        $name = [IO.Path]::GetRelativePath($home22,$file.FullName).Replace('\','/')
        if ($name -match '/\.|__pycache__|\.uid$|\.import$') { continue }
        if ($name -notmatch '^project/(?:project\.godot|demo/22_[^/]+\.(?:gd|tscn|tres)|districts/glass_deep/22_bellarch/(?:module\.tscn|22_[^/]+\.(?:gd|gdshader|b22))|tests/[^/]+\.gd)$') {
            throw "项目里有未分类文件 $name"
        }
        $items[$name] = $name
    }
    foreach ($name in @('22_tools.ps1','22_pack.ps1','22_assets.cjs','22_workshop.py','22_sound.cjs','22_手艺间.blend','22_试玩说明.md')) {
        $items['sources/'+$name] = 'sources/'+$name
    }
    $items['sources/研究/22_资料.md'] = 'research/22_资料.md'
    $items['sources/22_开工.md'] = 'R5_START.md'
    $items['sources/22_改进提示词.md'] = 'R5_IMPROVEMENT.md'
    $items['licenses/22_授权.md'] = 'licenses/22_授权.md'
    foreach ($name in @('工具版本.log','原件核对.log','母件.json','声样.json','实测说明.md','verify.log','controls.log','journey.log','walk.log','audio.log','audit.log','demo.log')) {
        $items['proof/22_'+$name] = 'proof/22_'+$name
    }
    foreach ($name in @('中断_外梯入口','复现_返程梯间读档','复现_门口挂箱','复现_首帧望驳')) {
        $items['proof/历史/22_'+$name+'.log'] = 'proof/22_'+$name+'.log'
    }
    return $items
}
function New-BellarchDraft([string]$Base) {
    $plan = Get-BellarchPlan
    $files = [Collections.Generic.List[object]]::new()
    $tests = [Collections.Generic.List[object]]::new()
    foreach ($key in ($plan.Keys | Sort-Object)) {
        $source = Get-BellarchPath $home22 $plan[$key]
        $place = Get-BellarchPath $Base $key
        Assert-BellarchLocal $source
        $buffer = [IO.File]::ReadAllBytes($source)
        if ($buffer.Length -eq 0) { throw "空文件 $key" }
        if ($key -notmatch '\.(b22|blend)$') {
            $text = $utf22.GetString($buffer)
            # home/AppData 是本组相对隔离目录。拦下盘符和个人目录，不拒绝相对路径。
            if ($text -match '(?i)(?<![A-Za-z0-9_])[a-z]:[\\/]|[\\/]users[\\/][^\\/]+[\\/]appdata[\\/]|\.worktrees[\\/]gt-studio-r5' ) { throw "含本地路径 $key" }
            if ($key -match '^proof/22_(verify|controls|journey|walk|audio|audit|demo|原件核对)\.log$') {
                $task = $Matches[1]
                $end = if ($task -eq 'demo') { '22_独立入口 .*试档隔离 true' } else { '(?m)^22_RESULT PASS' }
                if ($text -notmatch $end -or $text -match 'ERROR:|22_FAIL|22_RESULT FAIL') { throw "测试未通过 $key" }
                $cmd = if ($task -eq '原件核对') { 'node sources/22_assets.cjs' } else { "./sources/22_tools.ps1 -Task $task" }
                $tests.Add([ordered]@{id=$task;status='PASS';scope='本地无窗口';command=$cmd;proof=$key})
            }
        }
        $record = New-BellarchRecord $key $buffer
        $files.Add($record)
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($place))
        [IO.File]::Copy($source,$place,$false)
        if ((Get-BellarchDigest ([IO.File]::ReadAllBytes($place))) -ne $record.sha256) { throw "复制期内容变化 $key" }
    }
    if ($tests.Count -ne 8) { throw '验收证据缺项' }
    $manifest = [ordered]@{
        contract='GT-D1.0';owner=$own22;version=$Version;entry=$entry22;depends_on=@()
        files=$files.ToArray();tests=$tests.ToArray()
        pending=@('主控错峰重型导入及 Compatibility 实绘、同机位明暗与轻装对照、GPU 帧时和长测',
            '实际键鼠、手柄、多指和小屏，扬声器实听与静音，六仓逐一实机巡视',
            '宿主授权人物、手部挂点、脚底和面部接触画面',
            '宿主拼装、四口邻区对接、收件与发布均未执行')
    }
    # 版本目录内最后一个写入的文件。后续核验只读。
    [IO.File]::WriteAllText((Join-Path $Base 'ready.json'),(($manifest | ConvertTo-Json -Depth 9)+"`n"),$utf22)
}
function Test-BellarchManifest([string]$Base) {
    $ready = Join-Path $Base 'ready.json'
    $manifest = [IO.File]::ReadAllText($ready,$utf22) | ConvertFrom-Json -AsHashtable
    if ($manifest.contract -cne 'GT-D1.0' -or $manifest.owner -cne $own22 -or $manifest.version -cne $Version -or $manifest.entry -cne $entry22 -or $manifest.depends_on.Count -ne 0 -or $manifest.tests.Count -ne 8 -or $manifest.pending.Count -lt 1) { throw '清单头部不合约' }
    $map = @{}
    foreach ($file in $manifest.files) {
        $rel = $file.path
        if ($map.ContainsKey($rel) -or $rel -notmatch '^(project|sources|proof|licenses)/') { throw "清单重复或错误路径 $rel" }
        $full = Get-BellarchPath $Base $rel
        Assert-BellarchLocal $full
        $actual = [IO.File]::ReadAllBytes($full)
        if ($file.bytes -ne $actual.LongLength -or $file.sha256 -cne (Get-BellarchDigest $actual)) { throw "文件核验异常 $rel" }
        $map[$rel] = $file
    }
    foreach ($test in $manifest.tests) {
        if ($test.status -cne 'PASS' -or -not $map.ContainsKey($test.proof)) { throw "测试无原始输出 $($test.id)" }
    }
    foreach ($p in @($entry22.Replace('res://','project/'),'project/project.godot','project/tests/verify.gd','project/demo/22_demo.tscn','sources/22_手艺间.blend','licenses/22_授权.md')) {
        if (-not $map.ContainsKey($p)) { throw "必要文件不在清单 $p" }
    }
    $map['ready.json'] = New-BellarchRecord 'ready.json' ([IO.File]::ReadAllBytes($ready))
    $found = @(Get-ChildItem -LiteralPath $Base -File -Recurse -Force)
    if ($found.Count -ne $map.Count) { throw '目录多出未声明文件' }
    Write-Host "22_清单 $Version 有效载荷 $($manifest.files.Count) 项，测试 $($manifest.tests.Count) 项，清单 SHA256 $($map['ready.json'].sha256)"
    return $map
}
function Write-BellarchParts([string]$Base,[string]$Where,[hashtable]$Map) {
    Assert-BellarchLocal $Where
    if (Test-Path -LiteralPath $Where) { throw '保留已有分卷' }
    [void][IO.Directory]::CreateDirectory($Where)
    $zip = [IO.MemoryStream]::new()
    $archive = [IO.Compression.ZipArchive]::new($zip,[IO.Compression.ZipArchiveMode]::Create,$true,$utf22)
    try {
        foreach ($key in @($Map.Keys | Where-Object { $_ -ne 'ready.json' } | Sort-Object)+@('ready.json')) {
            $entry = $archive.CreateEntry($key,[IO.Compression.CompressionLevel]::Optimal)
            $channel = $entry.Open()
            try {
                $bytes = [IO.File]::ReadAllBytes((Get-BellarchPath $Base $key))
                $channel.Write($bytes,0,$bytes.Length)
            } finally { $channel.Dispose() }
        }
    } finally { $archive.Dispose() }
    $raw = $zip.ToArray()
    $zip.Dispose()
    $pieces = [Collections.Generic.List[object]]::new()
    for ($offset=0; $offset -lt $raw.Length; $offset+=1MB) {
        $part = [byte[]]::new([Math]::Min([int](1MB),$raw.Length-$offset))
        [Buffer]::BlockCopy($raw,$offset,$part,0,$part.Length)
        $key = '22_铜铃栈城.zip.{0:D3}' -f ($pieces.Count+1)
        [IO.File]::WriteAllBytes((Join-Path $Where $key),$part)
        $pieces.Add((New-BellarchRecord $key $part))
    }
    $index = [ordered]@{version=$Version;bytes=$raw.LongLength;sha256=(Get-BellarchDigest $raw);manifest=$Map['ready.json'].sha256;parts=$pieces.ToArray()}
    [IO.File]::WriteAllText((Join-Path $Where '22_分卷校验.json'),(($index | ConvertTo-Json -Depth 5)+"`n"),$utf22)
}
function Test-BellarchParts([string]$Where,[hashtable]$Map,[string]$To='') {
    Assert-BellarchLocal $Where
    $indexFile = Join-Path $Where '22_分卷校验.json'
    Assert-BellarchLocal $indexFile
    $index = [IO.File]::ReadAllText($indexFile,$utf22) | ConvertFrom-Json -AsHashtable
    if ($index.version -cne $Version -or $index.parts.Count -lt 2 -or $index.parts.Count -gt 32) { throw '分卷头部异常' }
    $zip = [IO.MemoryStream]::new()
    $counter = 0
    foreach ($info in $index.parts) {
        $counter++
        if ($info.path -cne ('22_铜铃栈城.zip.{0:D3}' -f $counter)) { throw '卷序异常' }
        $partPath = Join-Path $Where $info.path
        Assert-BellarchLocal $partPath
        $part = [IO.File]::ReadAllBytes($partPath)
        if ($part.Length -gt 1MB -or $part.Length -ne $info.bytes -or (Get-BellarchDigest $part) -cne $info.sha256) { throw "第 $counter 卷有误" }
        $zip.Write($part,0,$part.Length)
    }
    if ($zip.Length -ne $index.bytes -or (Get-BellarchDigest $zip.ToArray()) -cne $index.sha256) { throw '重组字节校验失败' }
    $zip.Position = 0
    $archive = [IO.Compression.ZipArchive]::new($zip,[IO.Compression.ZipArchiveMode]::Read,$true,$utf22)
    if ($To) {
        Assert-BellarchLocal $To
        if (Test-Path -LiteralPath $To) { throw '拒绝覆盖还原目录' }
    }
    try {
        $seen = @{}
        foreach ($entry in $archive.Entries) {
            $name = $entry.FullName
            if ($seen.ContainsKey($name) -or $entry.Length -gt 16MB -or $name -notmatch '^(?:ready\.json|(?:project|sources|proof|licenses)/.+)$') { throw "卷内路径未通过 $name" }
            [void](Get-BellarchPath $home22 $name)
            $seen[$name] = $true
            $read = $entry.Open()
            $copy = [IO.MemoryStream]::new()
            try { $read.CopyTo($copy); $bytes = $copy.ToArray() } finally { $read.Dispose(); $copy.Dispose() }
            $digest = Get-BellarchDigest $bytes
            if ($Map.Count -gt 0 -and (-not $Map.ContainsKey($name) -or $digest -cne $Map[$name].sha256 -or $bytes.Length -ne $Map[$name].bytes)) { throw "分卷与固定版不一致 $name" }
            if ($name -ceq 'ready.json' -and $digest -cne $index.manifest) { throw '卷内清单校验失败' }
            if ($To) {
                $dest = Get-BellarchPath $To $name
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
                if (Test-Path -LiteralPath $dest) { throw "重名 $name" }
                [IO.File]::WriteAllBytes($dest,$bytes)
            }
        }
        if (-not $seen.ContainsKey('ready.json') -or ($Map.Count -gt 0 -and $seen.Count -ne $Map.Count)) { throw '卷内文件计数异常' }
    } finally { $archive.Dispose(); $zip.Dispose() }
    Write-Host "22_分卷 $counter 份，重组 $($index.bytes) 字节，回读 $($seen.Count) 个文件，SHA256 $($index.sha256)"
}
Assert-BellarchLocal $target22
if ($Mode -eq 'Restore') {
    $restore22 = Join-Path $home22 "scratch/22_重组_${Version}_$token22"
    Test-BellarchParts $vault22 @{} $restore22
    [void](Test-BellarchManifest $restore22)
    Write-Output "22_重组副本 scratch/$(Split-Path -Leaf $restore22)"
} elseif ($Mode -eq 'Check') {
    $map22 = Test-BellarchManifest $target22
    if (-not $insidePackage) { Test-BellarchParts $vault22 $map22 }
} else {
    if ($Mode -eq 'Seal' -and ((Test-Path -LiteralPath $target22) -or (Test-Path -LiteralPath $vault22))) { throw '保留原固定版本及分卷，禁止覆盖' }
    $temp22 = Join-Path $home22 "scratch/22_封存预检_${Version}_$token22"
    Assert-BellarchLocal $temp22
    if (Test-Path -LiteralPath $temp22) { throw '预检目录已存在' }
    $draft22 = Join-Path $temp22 'draft'
    $parts22 = Join-Path $temp22 'parts'
    New-BellarchDraft $draft22
    $map22 = Test-BellarchManifest $draft22
    Write-BellarchParts $draft22 $parts22 $map22
    Test-BellarchParts $parts22 $map22
    if ($Mode -eq 'Seal') {
        # 只把已验的本组新目录原子改名，旧目录和其它版本从不移动。
        foreach ($p in @($target22,$vault22,$draft22,$parts22)) { Assert-BellarchLocal $p }
        if ((Resolve-Path -LiteralPath $draft22).Path -ne $draft22 -or (Resolve-Path -LiteralPath $parts22).Path -ne $parts22) { throw '暂存路径核验失败' }
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target22))
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($vault22))
        [IO.Directory]::Move($parts22,$vault22)
        [IO.Directory]::Move($draft22,$target22)
        [void](Test-BellarchManifest $target22)
        Write-Output "22_固定版本 handoff/$Version/"
    } else {
        Write-Output "22_预检副本 scratch/$(Split-Path -Leaf $temp22)/draft/"
    }
}
Write-Output "22_RESULT PASS 22_$Mode"
