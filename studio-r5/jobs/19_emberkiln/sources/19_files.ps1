# PowerShell 7。只收工程原件，不进入 Godot 工作缓存、测试输出和试玩目录。
function Get-KilnFileDigest([byte[]]$Bytes) {
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Bytes)).ToLowerInvariant()
}

function Get-KilnEntry([string]$Root, [string]$Name) {
    $raw = [IO.File]::ReadAllBytes((Join-Path $Root $Name))
    [ordered]@{path=$Name;bytes=$raw.Length;sha256=(Get-KilnFileDigest $raw)}
}

function Get-KilnSetDigest([array]$Entries) {
    # 序数排序，UTF-8，无 BOM，每行依次是路径、字节、SHA-256，制表符分隔，LF 结尾。
    [string[]]$rows = @($Entries | ForEach-Object { "$($_.path)`t$($_.bytes)`t$($_.sha256)`n" })
    [array]::Sort($rows,[StringComparer]::Ordinal)
    Get-KilnFileDigest ([Text.Encoding]::UTF8.GetBytes(($rows -join '')))
}

function Get-KilnProject([string]$Root) {
    $names = [Collections.Generic.List[string]]::new()
    $dirs = [Collections.Generic.Stack[string]]::new()
    $dirs.Push('project')
    while ($dirs.Count) {
        $name = $dirs.Pop()
        $parent = Join-Path $Root $name
        if ([IO.File]::GetAttributes($parent) -band [IO.FileAttributes]::ReparsePoint) {throw "工程目录是链接 $name"}
        foreach ($node in (Get-ChildItem -LiteralPath $parent -Force)) {
            $path = "$name/$($node.Name)"
            if ($path -in 'project/.19_local','project/.godot') { continue }
            if ($node.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "工程含链接 $path" }
            if ($node.PSIsContainer) {
                $dirs.Push($path)
            } elseif ($path -ceq 'project/project.godot' -or $path -ceq 'project/tests/19_lamp_v1/19_fire_1.json' -or
                    $path -cmatch '^project/(19_demo|tests|districts/glass_deep/19_emberkiln)/(19_[a-z_0-9]+|module|verify)\.(gd|gdshader|tscn)$') {
                $names.Add($path)
            } else {
                throw "发现清单外工程文件，请先复核 $path"
            }
        }
    }
    $names.Sort([StringComparer]::Ordinal)
    foreach ($name in $names) { Get-KilnEntry $Root $name }
}

function Get-KilnModes {
    'play','verify','walk','roads','world','kiln','smoke','lamp','tour','objects','audio','books','framing','replay','survey'
}

function Get-KilnMarker([string]$Mode) {
    if ($Mode -eq 'verify') {return '19_ENTRY_OK'}
    if ($Mode -in 'capture','contact','bench') {return '19_REPLAY_COMPLETE'}
    "19_$($Mode.ToUpperInvariant())_OK"
}

function Write-KilnNewFile([string]$Path,[byte[]]$Bytes) {
    $file = [IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try { $file.Write($Bytes,0,$Bytes.Length) } finally { $file.Dispose() }
}

function Write-KilnNewJson([string]$Path,$Data) {
    $text = (ConvertTo-Json -InputObject $Data -Depth 15) + "`n"
    Write-KilnNewFile $Path ([Text.UTF8Encoding]::new($false).GetBytes($text))
}
