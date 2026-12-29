param([switch]$NoBlender)
. (Join-Path $PSScriptRoot '38_env.ps1')
function Invoke-OrchardGenerator {
    param([string] $Script38)
    & $Python38 -B (Join-Path $PSScriptRoot $Script38)
    if ($LASTEXITCODE -ne 0) { throw "生成失败 $Script38" }
}
foreach ($file in @('38_materials.py','orchard_botany.py','orchard_craft.py','38_sounds.py','38_audit.py')) {
    Invoke-OrchardGenerator -Script38 $file
}
if (-not $NoBlender) {
    foreach ($group in @('masters','horticulture')) {
        $extra = if ($group -eq 'horticulture') { @('--','horticulture') } else { @() }
        & $Blender38 --background --factory-startup --disable-autoexec -t 1 --python-exit-code 1 --python sources\38_masters.py @extra 2>&1 |
            ForEach-Object { "$_" -replace [regex]::Escape($Root38),'<本组>' } |
            Tee-Object -FilePath (Join-Path $Root38 "proof\38_$group.txt")
        if ($LASTEXITCODE -ne 0) { throw "Blender 未完成 $group" }
    }
}
Invoke-OrchardHeadless -RunArgs @('--import') -LogName '38_source_import'
Invoke-OrchardGenerator -Script38 '38_import_settings.py'
Invoke-OrchardHeadless -RunArgs @('--import') -LogName '38_import_settings'
