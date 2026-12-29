# 本地只读核对。一个原件有多个材质、档位或重复放置时分别记数。
$ErrorActionPreference='Stop'
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$area=Join-Path $root 'project/districts/glass_deep/41_cedarpiazza'
function Measure-Cedar41Library {
    param([array]$Files)
    $sha=@{}
    $size=[long]0
    foreach($file in $Files){
        $h=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
        $size+=$file.Length
        $sha[$h]=1
    }
    return [ordered]@{count=$Files.Count;unique_hash=$sha.Count;bytes=$size}
}
function Get-Cedar41Luminance {
    param([string]$Hex)
    $sum=0.
    foreach($index in 0..2){
        $u=[Convert]::ToInt32($Hex.Substring(2*$index,2),16)/255.
        if($u -le .04045){$v=$u/12.92}else{$v=[math]::Pow(($u+.055)/1.055,2.4)}
        $sum+=$v*@(.2126,.7152,.0722)[$index]
    }
    return $sum
}
$fittings=Get-Content -LiteralPath (Join-Path $root 'sources/masters/41_母件尺寸与锚点.json') -Raw -Encoding UTF8 | ConvertFrom-Json -AsHashtable
$old=Get-Content -LiteralPath (Join-Path $root 'proof/41_blender.json') -Raw -Encoding UTF8 | ConvertFrom-Json -AsHashtable
$city=Get-Content -LiteralPath (Join-Path $area '41_city.json') -Raw -Encoding UTF8 | ConvertFrom-Json -AsHashtable
$masters=@()
foreach ($key in $fittings.names.Keys) {
    $a=$fittings.models[$key]
    $b=$fittings.models[$key+'_lo']
    $scene=$old.scenes[$key]
    if ($scene.'近景'.triangles -ne $a.triangles -or $scene.'低档'.triangles -ne $b.triangles -or
        $a.triangles -le $b.triangles -or $a.pins.Count -lt 1 -or $scene.'挂点'.Count -ne $a.pins.Count -or
        $scene.'近景'.materials.Count -eq 0 -or $scene.'近景'.normal_min -lt .98) {throw "母件数据异常 $key"}
    foreach ($level in $key,($key+'_lo')) {
        if ($city.catalog[$level].triangles -ne $fittings.models[$level].triangles) {throw "运行件面数不符 $level"}
    }
    $masters+=[ordered]@{key=$key;title=$fittings.names[$key];size_m=$scene.'近景'.size_m;high=$a.triangles;low=$b.triangles;anchors=$scene.'挂点';materials=$scene.'近景'.materials.Count}
}
$allMeshes=Get-ChildItem -LiteralPath (Join-Path $area 'meshes') -File -Filter '*.m41'
$highMeshes=@($allMeshes|Where-Object {$_.BaseName -notlike '*_lo'})
$report=[ordered]@{
    owner='41_cedarpiazza'
    master_source='原母件后台回读与运行目录面数对照，未重新执行 Blender'
    masters=$masters;units=$fittings.units;transforms=$fittings.transforms
    local_png=Measure-Cedar41Library @(Get-ChildItem -LiteralPath (Join-Path $root 'sources/surfaces') -File -Filter '*.png')
    atlas=Measure-Cedar41Library @(Get-ChildItem -LiteralPath (Join-Path $area 'materials') -File -Filter '*.p41')
    mesh=Measure-Cedar41Library $allMeshes
    mesh_without_lo=Measure-Cedar41Library $highMeshes
    sounds=Measure-Cedar41Library @(Get-ChildItem -LiteralPath (Join-Path $area 'sound') -File -Filter '*.s41')
    third_party_assets_obtained=0;shipped_font_files=0;actors=0
    contrast_scope='界面脚本的实底颜色，未测实际像素、半透明叠加和字体光栅化'
    contrast=@()
}
if ($masters.Count -ne 8 -or $report.local_png.unique_hash -ne 50 -or $report.sounds.unique_hash -ne 30 -or $report.atlas.unique_hash -ne 2 -or $report.mesh.unique_hash -ne 198 -or $report.mesh_without_lo.unique_hash -ne 152) {throw '素材去重数量改变'}
$ui=[IO.File]::ReadAllText((Join-Path $area '41_guide.gd'))
foreach ($pair in @(@('153d3d','f5e7cb'),@('23605b','f5e7cb'),@('9b422c','f5e7cb'),@('425d55','f5e7cb'),@('fff1ce','23605b'),@('ffd488','112f32'),@('153d3d','ffd488'),@('153d3d','e5d6b7'))) {
    if (-not $ui.Contains($pair[0]) -or -not $ui.Contains($pair[1])) {throw '已变更界面颜色'}
    $a=Get-Cedar41Luminance $pair[0]
    $b=Get-Cedar41Luminance $pair[1]
    $contrast=([math]::Max($a,$b)+.05)/([math]::Min($a,$b)+.05)
    if ($contrast -lt 4.5){throw "实底对比度不足 $pair"}
    $report.contrast+=[ordered]@{ink=$pair[0];background=$pair[1];ratio=[math]::Round($contrast,3)}
}
ConvertTo-Json -InputObject $report -Depth 9
