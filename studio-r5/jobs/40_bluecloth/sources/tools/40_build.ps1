# 重建本组近景原件。只执行随包的本组源程序，不连接网络，不渲染。
. (Join-Path $PSScriptRoot '40_env.ps1')
if ([IO.File]::Exists((Join-Path $Root40 'ready.json'))) { throw '请在本组制作副本重建，保留固定交件原状' }
Invoke-BlueclothPython sources/atelier/40_surfaces.py 2>&1 | Tee-Object -FilePath proof/logs/40_surfaces.log
Invoke-BlueclothPython sources/atelier/table40.py 2>&1 | Tee-Object -FilePath proof/logs/40_models.log
Invoke-BlueclothPython sources/atelier/40_sound.py 2>&1 | Tee-Object -FilePath proof/logs/40_sound.log
Invoke-BlueclothGodot --script res://tests/40_pack.gd 2>&1 | Tee-Object -FilePath proof/logs/40_pack.log
& $Blender40 --background --factory-startup --disable-autoexec --threads 1 --python-exit-code 2 --python sources/atelier/40_blender.py 2>&1 | ForEach-Object { ([string]$_).Replace($Root40, '.') } | Tee-Object -FilePath proof/logs/40_blender.log
if ($LASTEXITCODE -ne 0) { throw '母件回读失败' }
Invoke-BlueclothGodot --script res://tests/40_assets.gd 2>&1 | Tee-Object -FilePath proof/logs/40_assets.log
Invoke-BlueclothGodot --script res://tests/40_sources.gd '--' --fields40 2>&1 | Tee-Object -FilePath proof/logs/40_sources.log
