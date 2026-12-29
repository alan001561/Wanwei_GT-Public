param([switch]$NoImport)
. (Join-Path $PSScriptRoot '38_env.ps1')
if (-not $NoImport) {
    Invoke-OrchardHeadless -RunArgs @('--import') -LogName '38_final_import'
}
Invoke-OrchardHeadless -RunArgs @('--quit-after','16','--','--guest') -LogName '38_final_start'
Invoke-OrchardHeadless -RunArgs @('--script','res://tests/verify.gd') -LogName '38_final_verify'
Invoke-OrchardHeadless -RunArgs @('--script','res://tests/38_explore.gd') -LogName '38_final_survey'
Invoke-OrchardHeadless -RunArgs @('--script','res://tests/38_structure.gd') -LogName '38_final_structure'
Invoke-OrchardHeadless -RunArgs @('--script','res://tests/38_ground.gd') -LogName '38_final_ground'
Invoke-OrchardHeadless -RunArgs @('--script','res://tests/38_horizon.gd') -LogName '38_final_horizon'
Invoke-OrchardHeadless -RunArgs @('--fixed-fps','60','--script','res://tests/38_touch.gd') -LogName '38_final_touch'
Invoke-OrchardHeadless -RunArgs @('--script','res://tests/38_views.gd') -LogName '38_final_views'
$runId38=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds().ToString()
foreach ($part in 1..3) {
    Invoke-OrchardHeadless -RunArgs @('--script','res://tests/38_cycle.gd','--',"--cycle=$runId38","--part=$part") -LogName "38_final_cycle_$part"
}
foreach ($item in @('verify','structure','ground','horizon','touch','views')) {
    $record = Join-Path $Root38 "project\.38_isolated\38_last_$item.json"
    $result = Get-Content -LiteralPath $record -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($result.'失败'.Count -ne 0) { throw "有失败项 $item" }
    Copy-Item -LiteralPath $record -Destination (Join-Path $Root38 "proof\38_final_$item.json")
}
Copy-Item -LiteralPath (Join-Path $Root38 'project\.38_isolated\38_walk_trace.f32') -Destination (Join-Path $Root38 'proof\38_walk_trace.f32')
if (Test-Path -LiteralPath $Python38 -PathType Leaf) {
    foreach ($item in @('38_distance.py','38_inventory.py')) {
        & $Python38 -B (Join-Path $PSScriptRoot $item)
        if ($LASTEXITCODE -ne 0) { throw "证据回读失败 $item" }
    }
}
Write-Output '本批无窗口复测完成。图形、人物接触和听感由总控另验。'
