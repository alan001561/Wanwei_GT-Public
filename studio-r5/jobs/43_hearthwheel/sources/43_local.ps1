param([ValidateSet('版本','母件','验母件','逻辑','试玩检查','输入','长路','环行','操控','导入','体验','主控取景','机位','快检','音频','接收','账本','装配','故障','停水','引路')][string]$Step='逻辑',[string]$Version='R5.1')
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$job=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$owner=$job
if ((Split-Path -Leaf (Split-Path -Parent $job)) -eq 'handoff') {
    $owner=Split-Path -Parent (Split-Path -Parent $job)
    if ($Step -in '导入','母件') { throw '请在本组工作版执行写入步骤，保留固定版原状。' }
}
$outer=$job
while ($outer -and !(Test-Path -LiteralPath (Join-Path $outer '.tools/godot-4.8'))) {
    $outer=Split-Path -Path $outer -Parent
}
$engine=$env:HW43_GODOT
$maker=$env:HW43_BLENDER
if ($outer) {
    if (!$engine) { $engine=Join-Path $outer '.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe' }
    if (!$maker) { $maker=Join-Path $outer '.tools/blender-4.5.16/blender-4.5.16-windows-x64/blender.exe' }
}
Push-Location -LiteralPath $job
try {
  $cache=Join-Path $owner 'work'
  New-Item -ItemType Directory -Path $cache -Force | Out-Null
  foreach ($key in @('APPDATA','LOCALAPPDATA','TMP','TEMP','HOME','BLENDER_USER_RESOURCES','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME')) {
    [Environment]::SetEnvironmentVariable($key,$cache,'Process')
  }
  $env:PYTHONDONTWRITEBYTECODE='1'
  $env:OPENBLAS_NUM_THREADS='1'
  $env:OMP_NUM_THREADS='1'
  $env:GODOT_SILENCE_ROOT_WARNING='1'
  $head=@('--headless','--audio-driver','Dummy','--single-threaded-scene','--path','project','--log-file',(Join-Path $cache '43_engine.log'))
  switch ($Step) {
    '版本' { & $engine --headless --version; & $maker --background --factory-startup --version; node --version }
    '母件' { & $maker --background --factory-startup -t 1 --disable-autoexec --python-exit-code 1 --python sources/43_blend.py }
    '验母件' { & $maker --background --factory-startup -t 1 --disable-autoexec --python-exit-code 1 --python sources/43_check_blend.py }
    '导入' { & $engine @head --import }
    '体验' { & $engine --path project --rendering-driver opengl3 --log-file (Join-Path $cache '43_guest.log') -- --guest }
    '主控取景' { & $engine --path project --rendering-driver opengl3 --log-file (Join-Path $cache '43_capture.log') --script res://tests/43_capture.gd -- --no-save43 --capture43 }
    '机位' { & $engine @head --fixed-fps 60 --quit-after 180 --script res://tests/43_capture.gd -- --no-save43 --plan43 }
    '逻辑' { & $engine @head --script res://tests/verify.gd }
    '账本' { & $engine @head --script res://tests/43_logic.gd }
    '快检' { & $engine @head --script res://tests/verify.gd -- --short43 }
    '输入' { & $engine @head --fixed-fps 60 --quit-after 9800 --script res://tests/43_inputs.gd }
    '长路' { & $engine @head --fixed-fps 60 --quit-after 149000 --script res://tests/43_walk.gd -- --trace43 }
    '环行' { & $engine @head --fixed-fps 60 --quit-after 38000 --script res://tests/43_journey.gd }
    '停水' { & $engine @head --fixed-fps 60 --quit-after 10500 --script res://tests/43_cutoff.gd }
    '引路' { & $engine @head --fixed-fps 60 --quit-after 26000 --script res://tests/43_guide_walk.gd }
    '装配' { & $engine @head --fixed-fps 60 --quit-after 240 --script res://tests/43_contacts.gd }
    '故障' { & $engine @head --fixed-fps 60 --quit-after 240 --script res://tests/43_faults.gd }
    '操控' { & $engine @head --fixed-fps 60 --quit-after 900 --script res://tests/43_controls.gd }
    '音频' { & $engine @head --quit-after 1800 --script res://tests/43_sound.gd -- --mix43 }
    '试玩检查' { & $engine @head --quit-after 30 -- --guest --no-save43 }
    '接收' { node sources/43_pack.mjs check $Version }
  }
  if ($LASTEXITCODE -ne 0) { throw "本组步骤 $Step 返回 $LASTEXITCODE" }
} finally { Pop-Location }
