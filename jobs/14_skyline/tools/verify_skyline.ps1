$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot "project"
$reportRoot = Join-Path $jobRoot "reports"
$outputPath = Join-Path $reportRoot "verification_output.txt"
$performancePath = Join-Path $reportRoot "performance_report.json"
New-Item -ItemType Directory -Force -Path $reportRoot | Out-Null

$lines = [System.Collections.Generic.List[string]]::new()
function Add-ReportLine([string]$line) {
    $lines.Add($line)
    Write-Output $line
}

Add-ReportLine "14_skyline verification"
Add-ReportLine ("timestamp_utc=" + [DateTime]::UtcNow.ToString("o"))
Add-ReportLine ("host=" + $env:COMPUTERNAME)

$computer = Get-CimInstance Win32_ComputerSystem
$processor = Get-CimInstance Win32_Processor | Select-Object -First 1
$gpu = Get-CimInstance Win32_VideoController | Select-Object -First 1
$os = Get-CimInstance Win32_OperatingSystem
Add-ReportLine ("device_model=" + $computer.Manufacturer + " " + $computer.Model)
Add-ReportLine ("cpu=" + $processor.Name)
Add-ReportLine ("gpu_adapter=" + $gpu.Name)
Add-ReportLine ("memory_total_gb=" + [Math]::Round($computer.TotalPhysicalMemory / 1GB, 2))
Add-ReportLine ("os=" + $os.Caption + " " + $os.Version)

$godotPath = $null
$godotCommand = Get-Command godot -ErrorAction SilentlyContinue
if ($godotCommand) {
    $godotPath = $godotCommand.Source
} else {
    $sharedRoot = Split-Path (Split-Path (Split-Path $jobRoot -Parent) -Parent) -Parent
    $searchRoot = Join-Path $sharedRoot ".tools"
    $localGodot = Get-ChildItem -LiteralPath $searchRoot -Filter "Godot_v4.8-stable_win64_console.exe" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($localGodot) {
        $godotPath = $localGodot.FullName
    }
}
if (-not $godotPath) {
    throw "Godot executable not found."
}
Add-ReportLine ("godot=" + $godotPath)

$bakeOutput = & $godotPath --headless --path $projectRoot --script res://tools/proxy_bake.gd 2>&1
foreach ($line in $bakeOutput) { Add-ReportLine ([string]$line) }
if ($LASTEXITCODE -ne 0) { throw "Proxy bake failed." }

$benchmarkOutput = & $godotPath --headless --path $projectRoot --script res://tools/benchmark.gd 2>&1
foreach ($line in $benchmarkOutput) { Add-ReportLine ([string]$line) }
if ($LASTEXITCODE -ne 0) { throw "Benchmark failed." }

$jsonLine = $benchmarkOutput | Where-Object { $_ -like "SKYLINE_BENCHMARK_JSON=*" } | Select-Object -Last 1
if (-not $jsonLine) { throw "Benchmark did not return JSON." }
$benchmarkJson = ($jsonLine -replace "^SKYLINE_BENCHMARK_JSON=", "") | ConvertFrom-Json
$report = [ordered]@{
    contract = "GT-1.1"
    owner = "14_skyline"
    measured_at_utc = [DateTime]::UtcNow.ToString("o")
    device = [ordered]@{
        host = $env:COMPUTERNAME
        model = ($computer.Manufacturer + " " + $computer.Model).Trim()
        cpu = $processor.Name
        gpu_adapter = $gpu.Name
        memory_total_gb = [Math]::Round($computer.TotalPhysicalMemory / 1GB, 2)
        os = ($os.Caption + " " + $os.Version)
    }
    benchmark = $benchmarkJson
    scope = [ordered]@{
        tested = @("weather preset switching", "proxy manifest bake", "headless compatibility run", "low detail switch", "anchor interface load")
        not_tested = @("real phone GPU frame time", "nine-district ground collision", "Blender bake")
        note = "Headless results describe the local Godot Compatibility service only; no phone metric is claimed."
    }
}
$report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $performancePath -Encoding UTF8
Add-ReportLine ("performance_report=" + $performancePath)
Add-ReportLine "PASS: local service, proxy bake and headless compatibility benchmark completed."
$lines | Set-Content -LiteralPath $outputPath -Encoding UTF8
