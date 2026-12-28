param(
    [ValidateSet('before','after')][string]$Stage = 'after',
    [ValidateSet('all','audit','sail','tiles','verify')][string]$Only = 'all'
)
$ErrorActionPreference = 'Stop'
$job = Split-Path -Parent $PSScriptRoot
$godot = [IO.Path]::GetFullPath("$job\..\..\..\..\..\.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe")
if (-not (Test-Path -LiteralPath $godot -PathType Leaf)) { throw '未找到指定 Godot 4.8 控制台' }
$evidence = "$job\build\$Stage"
$sandbox = "$evidence\project"
if ((Split-Path $job -Leaf) -ne '05_celadon') { throw '仅限 05 组' }
if (Get-ChildItem $job -Recurse -Force -Attributes ReparsePoint) { throw '发现重解析点，拒绝复制或写入' }
[IO.Directory]::CreateDirectory("$evidence\profile") | Out-Null
# original 只作回退源；工具脚本置于独立运行副本。
if ($Stage -eq 'before' -and !(Test-Path -LiteralPath "$job\build\original")) {
    Copy-Item -Recurse -LiteralPath "$job\project" -Destination "$job\build\original"
}
$source = if ($Stage -eq 'before') { "$job\build\original" } else { "$job\project" }
[IO.Directory]::CreateDirectory($sandbox) | Out-Null
Get-ChildItem -LiteralPath $source -Exclude '.godot' | Copy-Item -Destination $sandbox -Recurse -Force
Get-ChildItem -LiteralPath "$job\tests" -Filter '*.gd' | Copy-Item -Destination $sandbox -Force
$checks = @('tiles','verify','audit')
if ($Stage -eq 'after') { $checks += 'sail' }
if ($Only -ne 'all') { $checks = @($Only) }
foreach ($check in $checks) {
    $scriptPath = if ($check -in 'tiles','verify') { "res://demo/$check.gd" } else { "res://$check.gd" }
    $psi = [Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = $godot
    $psi.WorkingDirectory = $sandbox
    $psi.CreateNoWindow = $true
    $psi.UseShellExecute = $false
    foreach ($item in @('APPDATA','LOCALAPPDATA','TEMP','TMP')) {
        $psi.Environment[$item] = "$evidence\profile"
    }
    foreach ($arg in @('--headless','--disable-render-loop','--max-fps','60','--quit-after','150','--log-file',
        "$evidence\$check.log",'--path',$sandbox,'--script',$scriptPath,'--',$Stage)) {
        $psi.ArgumentList.Add($arg)
    }
    $run = [Diagnostics.Process]::Start($psi)
    if (!$run.WaitForExit(44000)) {
        $run.Kill($true)
        throw "$check 超过轻测时限"
    }
    $log = Get-Content -LiteralPath "$evidence\$check.log" -Raw -Encoding UTF8
    $endToken = @{tiles='差异 0'; verify='碰撞体 149，错误 0'; audit='审计错误 0'; sail='试航错误 0'}
    if ($run.ExitCode -or $log -match 'ERROR:|SCRIPT ERROR|SHADER ERROR' -or !$log -or !$log.Contains($endToken[$check])) {
        throw "$check 失败：请查 build/$Stage/$check.log"
    }
}
if ($Only -eq 'all') {
    & "$PSScriptRoot\validate.ps1" -JobRoot $job
}
