$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$Root38 = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
Set-Location -LiteralPath $Root38
$Owner38 = if ((Split-Path -Leaf (Split-Path -Parent $Root38)) -eq 'handoff') { [IO.Path]::GetFullPath((Join-Path $Root38 '..\..')) } else { $Root38 }
$Tools38 = [IO.Path]::GetFullPath((Join-Path $Owner38 '..\..\..\..\..\.tools'))
$Godot38 = if ($env:GODOT38) { $env:GODOT38 } else { Join-Path $Tools38 'godot-4.8\Godot_v4.8-stable_win64_console.exe' }
$Blender38 = if ($env:BLENDER38) { $env:BLENDER38 } else { Join-Path $Tools38 'blender-4.5.16\blender-4.5.16-windows-x64\blender.exe' }
$Python38 = if ($env:PYTHON38) { $env:PYTHON38 } elseif (Get-Command node.exe -ErrorAction SilentlyContinue) {
    [IO.Path]::GetFullPath((Join-Path (Split-Path -Parent (Get-Command node.exe).Source) '..\..\python\python.exe'))
} elseif (Get-Command python.exe -ErrorAction SilentlyContinue) { (Get-Command python.exe).Source } else { 'python' }
foreach ($subDir in @('work','work\temp','work\config','work\home','work\state','proof')) {
    [void][IO.Directory]::CreateDirectory((Join-Path $Root38 $subDir))
}
$env:APPDATA = Join-Path $Root38 'work\config'
$env:LOCALAPPDATA = $env:APPDATA
$env:USERPROFILE = Join-Path $Root38 'work\home'
$env:HOME = $env:USERPROFILE
$env:TEMP = Join-Path $Root38 'work\temp'
$env:TMP = $env:TEMP
$env:BLENDER_USER_CONFIG = $env:APPDATA
$env:BLENDER_USER_DATAFILES = $env:APPDATA
$env:BLENDER_USER_SCRIPTS = $env:APPDATA
$env:PYTHONDONTWRITEBYTECODE = '1'
$env:PYTHONUTF8 = '1'
$env:OMP_NUM_THREADS = '1'
$env:OPENBLAS_NUM_THREADS = '1'
function Invoke-OrchardHeadless {
    param([string[]] $RunArgs, [string] $LogName = '38_check')
    if (-not (Test-Path -LiteralPath $Godot38 -PathType Leaf)) { throw '请在进程变量 GODOT38 传入本机 Godot 控制台可执行文件路径。' }
    & $Godot38 --headless --path project --log-file (Join-Path $Root38 "work\$LogName.log") @RunArgs 2>&1 |
        ForEach-Object { "$_" -replace [regex]::Escape($Root38), '<本组>' -replace [regex]::Escape(($Root38 -replace '\\','/')), '<本组>' -replace "`e\[[0-9;]*[a-zA-Z]",'' } |
        Tee-Object -FilePath (Join-Path $Root38 "proof\$LogName.txt")
    if ($LASTEXITCODE -ne 0) { throw "无窗口运行失败，见 proof/$LogName.txt" }
    if (Select-String -LiteralPath (Join-Path $Root38 "proof\$LogName.txt") -Pattern '(^|\s)(SCRIPT ERROR|ERROR|WARNING):|^失败\s' -Quiet) { throw "有脚本错误、告警或失败项，见 proof/$LogName.txt" }
}
