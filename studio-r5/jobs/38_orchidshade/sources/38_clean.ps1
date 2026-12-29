param([Parameter(Mandatory=$true)][ValidatePattern('^[0-9]{2,4}$')][string]$Batch)
. (Join-Path $PSScriptRoot '38_env.ps1')
if ((Split-Path -Leaf $Root38) -ne '38_orchidshade') { throw '分卷复原验收请在本组制作根运行。' }
$TestRoot38 = (Resolve-Path -LiteralPath (Join-Path $Root38 "work\38_restored_$Batch")).Path
$ProofRoot38 = (Resolve-Path -LiteralPath (Join-Path $Root38 "work\38_candidate_$Batch\proof\38_clean")).Path
$Allowed38 = (Resolve-Path -LiteralPath (Join-Path $Root38 'work')).Path + [IO.Path]::DirectorySeparatorChar
if (-not $TestRoot38.StartsWith($Allowed38) -or -not $ProofRoot38.StartsWith($Allowed38)) { throw '复测目录不在本组。' }
$Project38 = Join-Path $TestRoot38 'project'
if ((Test-Path -LiteralPath (Join-Path $Project38 '.godot')) -or (Test-Path -LiteralPath (Join-Path $Project38 '.38_isolated'))) { throw '此工作批号已有缓存或档案，不能当成首次导入。' }
foreach ($case in @('import','verify','ground','horizon','touch','start')){
    # 单参数的 switch 输出会被 PowerShell 展开为字符串。固定数组类型，防止把 --import 拆成单个字母。
    [string[]]$flags = switch ($case) {
        'import' { @('--import') }
        'verify' { @('--script','res://tests/verify.gd') }
        'ground' { @('--script','res://tests/38_ground.gd') }
        'horizon' { @('--script','res://tests/38_horizon.gd') }
        'touch' { @('--fixed-fps','60','--script','res://tests/38_touch.gd') }
        'start' { @('--quit-after','16','--','--guest') }
    }
    $out38 = Join-Path $ProofRoot38 "38_clean_$case.txt"
    & $Godot38 --headless --path $Project38 --log-file (Join-Path $Root38 "work\38_clean_${Batch}_$case.log") @flags 2>&1 |
        ForEach-Object { "$_" -replace [regex]::Escape($Root38),'<本组>' -replace [regex]::Escape(($Root38 -replace '\\','/')),'<本组>' -replace "`e\[[0-9;]*[a-zA-Z]",'' } |
        Tee-Object -FilePath $out38
    if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $out38 -Pattern '(^|\s)(SCRIPT ERROR|ERROR|WARNING):|^失败\s' -Quiet)) { throw "复原件验证未过 $case" }
    if ($case -eq 'import') {
        $imported = Join-Path $Project38 '.godot\imported'
        $textures = @(Get-ChildItem -LiteralPath $imported -File -Filter '38_*.ctex')
        $sounds = @(Get-ChildItem -LiteralPath $imported -File -Filter '38_*.sample')
        if ($textures.Count -ne 28 -or $sounds.Count -ne 15) { throw "首次导入不完整，纹理 $($textures.Count)，音频 $($sounds.Count)" }
        [ordered]@{'无旧缓存'=$true;'纹理'=$textures.Count;'音频'=$sounds.Count;'首次导入参数'=$flags} |
            ConvertTo-Json | Set-Content -LiteralPath (Join-Path $ProofRoot38 '38_clean_import.json') -Encoding utf8
        Write-Output "隔离重导入已生成 $($textures.Count) 个纹理和 $($sounds.Count) 个音频缓存。"
    } elseif ($case -ne 'start') {
        $generated = Join-Path $Project38 ".38_isolated\38_last_$case.json"
        $results = Get-Content -LiteralPath $generated -Encoding utf8 -Raw | ConvertFrom-Json
        if ($results.'失败'.Count -ne 0) { throw "无缓存重组验收失败 $case" }
        Copy-Item -LiteralPath $generated -Destination (Join-Path $ProofRoot38 "38_clean_$case.json")
    }
}
Write-Output '分卷复原工程独立导入、主验、接地、地貌、触控与启动通过。'
