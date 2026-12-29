param(
    [ValidateSet('Verify','Index','Plan','Models','Full','Guest','Capture')][string]$Mode='Verify',
    [string]$Engine=$env:GODOT39,
    [switch]$GraphicsSlot
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '39_env.ps1') -GodotPath $Engine
if (!(Test-Path -LiteralPath $GodotPath -PathType Leaf)) {throw '找不到本机 Godot 控制台程序，请用 -Engine 给出路径'}
if ($Mode -in @('Guest','Capture') -and !$GraphicsSlot) {throw '图形试玩和取样留给总控排期。本次未启动图形运行。'}
$runId39=Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$tag39="39_$runId39"
$work39=Join-Path $Job39 ".local39\review_$runId39"
if ($Mode -eq 'Guest') {
    $name39=Split-Path $Source39 -Leaf
    $work39=Join-Path $Job39 ".local39\guest_$name39"
}
$p39=Join-Path $work39 'project'
$original39=Join-Path $Source39 'project'
$files39=Get-ChildItem -File -Recurse -LiteralPath $original39 | Where-Object {
    $_.FullName.Substring($original39.Length+1) -notmatch '(^|[\\/])\.' -and $_.Extension -in @('.gd','.gdshader','.tscn','.godot','.39map','.39mesh','.39snd','.json','.uid')
}
if (($files39 | Where-Object Extension -eq '.39mesh').Count -ne 98) {throw '运行件不足，未启动复验'}
if (!(Test-Path -LiteralPath $p39)) {
    foreach ($file39 in $files39) {
        $leaf39=$file39.FullName.Substring($original39.Length+1)
        $to39=Join-Path $p39 $leaf39
        [void][IO.Directory]::CreateDirectory((Split-Path $to39 -Parent))
        [IO.File]::Copy($file39.FullName,$to39,$false)
    }
} else {
    # 试玩副本跨次保留私档，工程如有差异不覆盖。
    foreach ($file39 in $files39) {
        $to39=Join-Path $p39 $file39.FullName.Substring($original39.Length+1)
        if (!(Test-Path -LiteralPath $to39) -or (Get-FileHash -LiteralPath $to39).Hash -ne (Get-FileHash -LiteralPath $file39.FullName).Hash) {
            throw '试玩副本与原件不同，已保留现场和私档。请从不同版本目录启动。'
        }
    }
}
Write-Output ('本组复验副本 '+$work39.Substring($Job39.Length+1))
if ($Mode -in @('Index','Full')) {
    # 只有脚本、着色器、文本场景和自读二进制。母件不进入索引工程。
    Invoke-BronzeTest -ProjectDirectory $p39 -LogName "${tag39}_index.log" -Arguments @('--import')
}
if ($Mode -in @('Models','Full')) {
    Invoke-BronzeTest -ProjectDirectory $p39 -LogName "${tag39}_models.log" -Arguments @('--script','res://tests/39_models.gd')
}
if ($Mode -in @('Verify','Full')) {
    Invoke-BronzeTest -ProjectDirectory $p39 -LogName "${tag39}_verify.log" -Arguments @('--script','res://tests/verify.gd')
    $firstLog39=[IO.File]::ReadAllText((Join-Path $Job39 "proof\${tag39}_verify.log"),[Text.Encoding]::UTF8)
    $ch39=[regex]::Match($firstLog39,'39_RECOVERY_CHANNEL (v[0-9]+_[0-9]+)').Groups[1].Value
    if (!$ch39) {throw '缺少跨进程验收通道'}
    Invoke-BronzeTest -ProjectDirectory $p39 -LogName "${tag39}_reopen.log" -Arguments @('--script','res://tests/39_reopen.gd','--',$ch39)
    $track39=[regex]::Match($firstLog39,'res://\.guest39/39_traces/(39_routes_walk[0-9]+_[0-9]+\.csv)').Groups[1].Value
    if (!$track39) {throw '缺少轨迹名称，保留本轮记录'}
    [IO.File]::Copy((Join-Path $p39 ".guest39\39_traces\$track39"),(Join-Path $Job39 "proof\${tag39}_routes.csv"),$false)
}
if ($Mode -in @('Plan','Full')) {
    Invoke-BronzeTest -ProjectDirectory $p39 -LogName "${tag39}_plan.log" -Arguments @('--script','res://tests/39_capture.gd','--','--plan39')
}
if ($Mode -eq 'Guest') {
    & $GodotPath --path $p39 --rendering-driver opengl3 -- --guest
    if ($LASTEXITCODE -ne 0) {throw "试玩退出异常 $LASTEXITCODE"}
}
if ($Mode -eq 'Capture') {
    $result39=& $GodotPath --path $p39 --rendering-driver opengl3 --script res://tests/39_capture.gd -- --slot39 2>&1
    $exit39=$LASTEXITCODE
    $lines39=@($result39 | ForEach-Object {$_.ToString().Replace($Job39,'<39>')})
    [IO.File]::WriteAllLines((Join-Path $Job39 "proof\${tag39}_capture.log"),$lines39,[Text.UTF8Encoding]::new($false))
    $lines39
    if ($exit39 -ne 0 -or ($lines39 -match 'SCRIPT ERROR|^ERROR:|^WARNING:') -or !($lines39 -match '39_CAPTURE_DONE')) {throw '图形取样未通过，保留日志与已取得样本'}
}
