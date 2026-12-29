param([string]$GodotPath = $env:GODOT39,[string]$BlenderPath = $env:BLENDER39)
$Source39 = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$Job39 = $Source39
# 在原委托的固定版内直接调用助手时，过程文件仍回到本组工作目录。
if ((Split-Path -Leaf (Split-Path -Parent $Source39)) -eq 'handoff' -and (Test-Path -LiteralPath (Join-Path $Source39 'ready.json'))) {
    $Job39 = [IO.Path]::GetFullPath((Join-Path $Source39 '..\..'))
}
$ToolRoot39 = [IO.Path]::GetFullPath((Join-Path $Job39 '..\..\..\..\..\.tools'))
if (!$GodotPath) { $GodotPath = Join-Path $ToolRoot39 'godot-4.8\Godot_v4.8-stable_win64_console.exe' }
if (!$BlenderPath) { $BlenderPath = Join-Path $ToolRoot39 'blender-4.5.16\blender-4.5.16-windows-x64\blender.exe' }
$Python39 = Join-Path (Split-Path -Parent $BlenderPath) '4.5\python\bin\python.exe'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$OutputEncoding = [Console]::OutputEncoding
foreach ($child39 in @('tmp','roam','local','blend','profile','cache','store')) {
    [void][IO.Directory]::CreateDirectory((Join-Path $Job39 ".local39\$child39"))
}
$env:TEMP = Join-Path $Job39 '.local39\tmp'
$env:TMP = $env:TEMP
$env:APPDATA = Join-Path $Job39 '.local39\roam'
$env:LOCALAPPDATA = Join-Path $Job39 '.local39\local'
$env:BLENDER_USER_RESOURCES = Join-Path $Job39 '.local39\blend'
$env:BLENDER_USER_CONFIG = Join-Path $Job39 '.local39\blend\config'
$env:BLENDER_USER_DATAFILES = Join-Path $Job39 '.local39\blend\data'
$env:BLENDER_USER_SCRIPTS = Join-Path $Job39 '.local39\blend\scripts'
$env:XDG_CACHE_HOME = Join-Path $Job39 '.local39\cache'
$env:XDG_CONFIG_HOME = Join-Path $Job39 '.local39\profile'
$env:XDG_DATA_HOME = Join-Path $Job39 '.local39\store'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$env:OPENBLAS_NUM_THREADS='1'
$env:OMP_NUM_THREADS='1'
$env:OCIO=''
function Invoke-BronzeTest {
    param([string]$LogName,[string[]]$Arguments,[string]$ProjectDirectory=(Join-Path $Job39 'project'))
    if (!(Test-Path -LiteralPath $GodotPath -PathType Leaf)) { throw '未找到 Godot，请通过 -GodotPath 指定本机控制台程序。保留已有记录。' }
    if ($LogName -notmatch '^39_[a-zA-Z0-9_-]+\.log$') {throw '日志名超出本组约定'}
    if (![IO.Path]::GetFullPath($ProjectDirectory).StartsWith($Job39+'\',[StringComparison]::OrdinalIgnoreCase)) {throw '工程须在本组目录内'}
    $result39 = & $GodotPath --headless --path $ProjectDirectory @Arguments 2>&1
    $exit39 = $LASTEXITCODE
    $lines39 = @($result39 | ForEach-Object { $_.ToString().Replace($Job39,'<39>') })
    [IO.File]::WriteAllLines((Join-Path $Job39 "proof\$LogName"), $lines39, [Text.UTF8Encoding]::new($false))
    $lines39 | Select-Object -First 70
    if ($lines39.Count -gt 70) { $lines39 | Select-Object -Last 12 }
    if ($exit39 -ne 0 -or ($lines39 -match 'SCRIPT ERROR|^ERROR:|^WARNING:')) { throw "Godot 检查失败，记录 $LogName，代码 $exit39" }
    if ($Arguments -contains '--check-only') {return}
    if ($Arguments -contains 'res://tests/verify.gd' -and !($lines39 -match '39_VERIFY_PASS')) { throw "缺少验收完成标记，检查 $LogName" }
    if ($Arguments -contains '--plan39' -and !($lines39 -match '39_PLAN_ONLY_PASS')) { throw "缺少机位检查完成标记，检查 $LogName" }
    if ($Arguments -contains 'res://tests/39_reopen.gd' -and !($lines39 -match '39_REOPEN_PASS')) { throw "跨进程复核未结束，检查 $LogName" }
    if ($Arguments -contains '--import' -and !($lines39 -match 'DONE|100%')) { throw "缺少索引结束记录，检查 $LogName" }
}
