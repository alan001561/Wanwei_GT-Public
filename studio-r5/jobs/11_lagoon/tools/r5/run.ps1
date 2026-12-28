#Requires -Version 7.2
param([Parameter(Mandatory)][ValidateSet('Freeze','Before','After')][string]$Stage)
$ErrorActionPreference = 'Stop'
$jobRoot = (Resolve-Path -LiteralPath "$PSScriptRoot/../..").Path
$project = Join-Path $jobRoot 'project'
$vault = Join-Path $jobRoot 'verification/r5'
$null = New-Item -Path $vault -ItemType Directory -Force
$archive = Join-Path $vault 'before.zip'
$manifest = Join-Path $vault 'before.json'
$engine = (Resolve-Path -LiteralPath "$jobRoot/../../../../../.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe").Path
function Inventory([string]$dir) {
    Get-ChildItem -LiteralPath $dir -File -Recurse -Force | Sort-Object FullName | ForEach-Object {
        [pscustomobject]@{ path=[IO.Path]::GetRelativePath($dir,$_.FullName).Replace('\','/'); sha256=(Get-FileHash -LiteralPath $_.FullName).Hash }
    }
}
if ($Stage -eq 'Freeze') {
    if ((Test-Path -LiteralPath $archive) -or (Test-Path -LiteralPath $manifest)) { throw '原版已封存，不重复写入。' }
    $items = @(Inventory $project)
    [IO.Compression.ZipFile]::CreateFromDirectory($project,$archive)
    $base = [ordered]@{utc=[DateTime]::UtcNow.ToString('o'); sha256=(Get-FileHash -LiteralPath $archive).Hash; files=$items}
    $base | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifest -Encoding utf8NoBOM
    Write-Output "已封存 $($items.Count) 件：$($base.sha256)"
    return
}
$base = Get-Content -LiteralPath $manifest -Raw -Encoding utf8 | ConvertFrom-Json
if ($base.sha256 -ne (Get-FileHash -LiteralPath $archive).Hash) { throw '封存包不匹配。' }
$run = Join-Path $vault ($Stage.ToLowerInvariant()+'-'+[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss-fff'))
$null = New-Item -Path $run -ItemType Directory
$copy = Join-Path $run 'p'
if ($Stage -eq 'Before') {
    [IO.Compression.ZipFile]::ExtractToDirectory($archive,$copy)
} else {
    Copy-Item -LiteralPath $project -Destination $copy -Recurse
}
$fresh = @(Inventory $copy)
$fresh | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath "$run/files.json" -Encoding utf8NoBOM
$differences = @(Compare-Object $base.files $fresh -Property path,sha256)
foreach ($diff in $differences) {
    if ($Stage -eq 'Before' -or $diff.path -notmatch '^districts/glass_tide/modules/11_lagoon/[^/]+\.(gd|gdshader)(\.uid)?$') {
        throw "保护项变更：$($diff.path)"
    }
}
Write-Output "证据目录：$run"
Write-Output "已回读检查 $($fresh.Count) 件；修改或新增：$(($differences.path | Sort-Object -Unique) -join ', ')"
$cache = (New-Item -Path "$run/local" -ItemType Directory).FullName
function Invoke-Bay([string]$tag, [string[]]$arguments, [string]$expected) {
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $engine
    $start.WorkingDirectory = $copy
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = $start.StandardErrorEncoding = [Text.Encoding]::UTF8
    foreach ($key in 'APPDATA','LOCALAPPDATA','TEMP','TMP') { $start.Environment[$key] = $cache }
    foreach ($arg in $arguments) { $start.ArgumentList.Add($arg) }
    $proc = [Diagnostics.Process]::Start($start)
    $outTask = $proc.StandardOutput.ReadToEndAsync()
    $errTask = $proc.StandardError.ReadToEndAsync()
    if (-not $proc.WaitForExit(45000)) { $proc.Kill($true); throw "$tag 超时" }
    $out = $outTask.GetAwaiter().GetResult()
    $err = $errTask.GetAwaiter().GetResult()
    [IO.File]::WriteAllText("$run/$tag.log",$out)
    [IO.File]::WriteAllText("$run/$tag.err",$err)
    Write-Output $out.TrimEnd()
    if ($err.Length) { Write-Output $err.TrimEnd() }
    if ($proc.ExitCode -ne 0 -or ($out+$err) -match '(?m)ERROR:|SCRIPT ERROR' -or $out -notmatch $expected) {
        throw "$tag 未通过：退出码 $($proc.ExitCode)，详见 $run"
    }
}
Invoke-Bay 'version' @('--headless','--version') '4\.8\.'
$flags = @('--headless','--disable-render-loop','--audio-driver','Dummy','--path',$copy,'--quit-after','90','--script')
Invoke-Bay 'legacy' ($flags+'res://demo/verify_lagoon.gd') 'failures=0'
Copy-Item -LiteralPath "$PSScriptRoot/probe.gd","$PSScriptRoot/views.gd","$PSScriptRoot/capture.gd","$PSScriptRoot/walk.gd" -Destination $copy
Invoke-Bay 'check-capture' ($flags+@('res://capture.gd','--check-only')) 'Godot Engine v4\.8'
Invoke-Bay 'probe' ($flags+@('res://probe.gd','--',$Stage)) 'R5_DONE'
Copy-Item -LiteralPath "$copy/measured.json" -Destination $run
Invoke-Bay 'walk' @('--headless','--disable-render-loop','--audio-driver','Dummy','--fixed-fps','60','--quit-after','32000','--path',$copy,'--script','res://walk.gd','--',$Stage) 'WALK_DONE'
Copy-Item -LiteralPath "$copy/walk.json" -Destination $run
