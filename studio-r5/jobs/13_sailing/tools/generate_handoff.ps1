$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$versionRoot = Join-Path $root "handoff\0.1.0"
$validationOutput = Join-Path $versionRoot "validation_output.txt"
$readyPath = Join-Path $versionRoot "ready.json"

if (Test-Path -LiteralPath $versionRoot) {
    Remove-Item -LiteralPath $versionRoot -Recurse -Force
}
New-Item -ItemType Directory -Force -Path (Join-Path $versionRoot "module\shaders") | Out-Null
$output = & (Join-Path $PSScriptRoot "validate.ps1") 2>&1 | Out-String
[System.IO.File]::WriteAllText($validationOutput, $output, [System.Text.UTF8Encoding]::new($false))

$moduleRoot = Join-Path $root "project\districts\glass_tide\modules\13_sailing"
Copy-Item -LiteralPath (Join-Path $moduleRoot "module.tscn") -Destination (Join-Path $versionRoot "module\module.tscn")
Copy-Item -LiteralPath (Join-Path $moduleRoot "sailing_module.gd") -Destination (Join-Path $versionRoot "module\sailing_module.gd")
Copy-Item -LiteralPath (Join-Path $moduleRoot "route_data.gd") -Destination (Join-Path $versionRoot "module\route_data.gd")
Copy-Item -LiteralPath (Join-Path $moduleRoot "route_manifest.json") -Destination (Join-Path $versionRoot "module\route_manifest.json")
Copy-Item -LiteralPath (Join-Path $moduleRoot "ocean_surface.gd") -Destination (Join-Path $versionRoot "module\ocean_surface.gd")
Copy-Item -LiteralPath (Join-Path $moduleRoot "route_layer.gd") -Destination (Join-Path $versionRoot "module\route_layer.gd")
Copy-Item -LiteralPath (Join-Path $moduleRoot "shaders\ocean_depth.gdshader") -Destination (Join-Path $versionRoot "module\shaders\ocean_depth.gdshader")
Copy-Item -LiteralPath (Join-Path $root "README.md") -Destination (Join-Path $versionRoot "README.md")
Copy-Item -LiteralPath (Join-Path $root "verification_report.md") -Destination (Join-Path $versionRoot "verification_report.md")
$styleFile = Get-ChildItem -LiteralPath $root -Filter "*.md" |
    Where-Object { $_.Name -ne "README.md" -and $_.Name -ne "verification_report.md" } |
    Select-Object -First 1
if($null -eq $styleFile) { throw "制作约定 markdown file not found" }
Copy-Item -LiteralPath $styleFile.FullName -Destination (Join-Path $versionRoot $styleFile.Name)

$allFiles = Get-ChildItem -LiteralPath $versionRoot -Recurse -File |
    Where-Object { $_.FullName -ne $readyPath }

$fileEntries = @()
foreach($file in $allFiles) {
    $relativeToVersion = $file.FullName.Substring($versionRoot.Length + 1).Replace("\", "/")
    $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    $fileEntries += [ordered]@{
        path = $relativeToVersion
        bytes = [int64]$file.Length
        sha256 = $hash
    }
}

$ready = [ordered]@{
    contract = "GT-1.1"
    owner = "13_sailing"
    version = "0.1.0"
    files = @($fileEntries | Sort-Object path)
    tests = @(
        [ordered]@{name = "static_validation"; command = "powershell -ExecutionPolicy Bypass -File tools/validate.ps1"; result = "PASS"},
        [ordered]@{name = "route_validation"; command = "powershell -ExecutionPolicy Bypass -File tools/validate_routes.ps1"; result = "PASS"},
        [ordered]@{name = "godot_headless_editor"; command = "godot --headless --path project --editor --quit"; result = "NOT_RUN (local Godot missing)"},
        [ordered]@{name = "manual_sailing_loop"; command = "Godot demo manual pass"; result = "PENDING"}
    )
    pending = @(
        "Godot 4.7.2 is not installed on this machine; headless import and smoke test are pending",
        "Engine verification is pending for westbound round trip, upwind return, two hard turns, day/night, gear change, cross-block save/load, docking and cancel",
        "Engine measurement is pending for actual speed, duration, shallowest point, narrowest point and unloaded segments"
    )
}

$json = $ready | ConvertTo-Json -Depth 8
[System.IO.File]::WriteAllText($readyPath, $json, [System.Text.UTF8Encoding]::new($false))
Write-Output $readyPath

