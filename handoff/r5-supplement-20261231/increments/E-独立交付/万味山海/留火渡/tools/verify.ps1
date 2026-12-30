param([Parameter(Mandatory=$true,Position=0)][string]$Case,[string]$Tag='', [switch]$Draw,[string]$Size='1280x720',[int]$Limit=0,[string[]]$Options=@(),[switch]$Assemble)
$ErrorActionPreference='Stop'
$base=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$env:APPDATA=Join-Path $base 'build\runtime';$env:LOCALAPPDATA=$env:APPDATA;$env:TEMP=Join-Path $base 'build\temp';$env:TMP=$env:TEMP
$mem=Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory
$drive=Get-PSDrive E
$margin=$drive.Free-[math]::Max([int64](50GB),[int64](($drive.Used+$drive.Free)*.15))
$head=$mem.CommitLimit-$mem.CommittedBytes
Write-Output ('Memory '+$mem.AvailableMBytes+' MB, commit headroom '+[Math]::Round($head/1MB)+' MB, disk margin '+[Math]::Round($margin/1MB)+' MB')
if ($mem.AvailableMBytes -lt 1024 -or $margin -lt 341MB -or $head -lt 850MB){Write-Output 'Taking a lighter task while memory is in use.';exit 20}
if ($Draw) {
 $gpuInfo=(& nvidia-smi --query-gpu=utilization.gpu,memory.free --format=csv,noheader,nounits) -split ', '
 Write-Output ('GPU '+$gpuInfo[0]+' %, available '+$gpuInfo[1]+' MiB')
 if ([int]$gpuInfo[0] -gt 85 -or [int]$gpuInfo[1] -lt 1600 -or $head -lt 1300MB) { Write-Output 'Other scenes are rendering.';exit 20 }
}
if ($Assemble){ python -B -X utf8 (Join-Path $PSScriptRoot 'assemble_story.py'); if ($LASTEXITCODE -ne 0){exit $LASTEXITCODE} }
$file=Join-Path $base ('build\'+$Case.Replace('/','-')+$Tag+'.txt')
& (Join-Path $PSScriptRoot 'test.ps1') $Case -Tag $Tag -Limit $Limit -Draw:$Draw -Size $Size -Options $Options *> $file
$rc=$LASTEXITCODE
Get-Content -Encoding utf8 $file -Tail 11
if ($Case -eq 'import') {python -B -X utf8 (Join-Path $PSScriptRoot 'collect.py')}
if (Select-String -Path $file -Pattern '^ERROR:|SCRIPT ERROR|^WARNING:|^FATAL' -Quiet) {
 Select-String -Path $file -Pattern '^ERROR:|SCRIPT ERROR|^WARNING:|^FATAL' -Context 0,1 | Select-Object -First 5
 exit 1
}
exit $rc
