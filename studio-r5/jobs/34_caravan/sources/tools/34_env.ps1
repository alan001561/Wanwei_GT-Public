param([string]$Root = (Get-Location).Path)
$ErrorActionPreference = 'Stop'
$Job34 = (Resolve-Path -LiteralPath $Root).Path
if ((Split-Path -Leaf $Job34) -ne '34_caravan') { throw '请在本组制作根运行。' }
$Studio34 = (Get-Item -LiteralPath $Job34).Parent.Parent.Parent.Parent.Parent.FullName
$SharedTools34 = Join-Path $Studio34 '.tools'
$Godot34=Join-Path $Job34 '.local\godot\Godot_v4.8-stable_win64_console.exe'
$Blender34=Join-Path $SharedTools34 'blender-4.5.16\blender-4.5.16-windows-x64\blender.exe'
$Python34=Join-Path (Split-Path $Blender34 -Parent) '4.5\python\bin\python.exe'
$env:APPDATA=Join-Path $Job34 '.local\roaming'
$env:LOCALAPPDATA=Join-Path $Job34 '.local\local'
$env:TMP=Join-Path $Job34 '.local\tmp'
$env:TEMP=$env:TMP
$env:BLENDER_USER_RESOURCES=Join-Path $Job34 '.local\blender'
$env:PYTHONDONTWRITEBYTECODE='1'
$env:PYTHONUTF8='1'
$env:OPENBLAS_NUM_THREADS='1'
$env:OMP_NUM_THREADS='1'
[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new($false)
foreach ($dir34 in @($env:APPDATA,$env:LOCALAPPDATA,$env:TEMP,$env:BLENDER_USER_RESOURCES,(Split-Path $Godot34 -Parent))) {
    [void][System.IO.Directory]::CreateDirectory($dir34)
}
foreach($binary34 in @('Godot_v4.8-stable_win64_console.exe','Godot_v4.8-stable_win64.exe')){
    $target34=Join-Path (Split-Path $Godot34 -Parent) $binary34
    if (-not (Test-Path -LiteralPath $target34)){
        Copy-Item -LiteralPath (Join-Path $SharedTools34 ('godot-4.8\'+$binary34)) -Destination $target34
    }
}
[System.IO.File]::WriteAllText((Join-Path (Split-Path $Godot34 -Parent) '_sc_'),'')
