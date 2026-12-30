param([string[]]$Cases=@('journey','neighbor_test','recovery_test','doors_test','hill_test','fair_test','trail_test','sound_check','sea_trial'),[string]$Tag='-story')
$ErrorActionPreference='Stop'
$base=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
foreach ($caseName in $Cases) {
  $log=Join-Path $base ('验收\'+$caseName.Replace('/','-')+$Tag+'.log')
  if ((Test-Path -LiteralPath $log) -and (Select-String -LiteralPath $log -Pattern ' PASS' -Quiet) -and -not (Select-String -LiteralPath $log -Pattern '^ERROR:|SCRIPT ERROR|^WARNING:| FAIL' -Quiet)) {Write-Output ('Verified previously '+$caseName);continue}
  Write-Output ('Running '+$caseName)
  & (Join-Path $PSScriptRoot 'verify.ps1') $caseName -Tag $Tag -Limit 72000
  $rc=$LASTEXITCODE
  if ($rc -eq 20){exit 20}
  if ($rc -ne 0 -or -not (Test-Path -LiteralPath $log) -or -not (Select-String -LiteralPath $log -Pattern ' PASS' -Quiet)) { Write-Output ('Inspect '+$caseName);exit 1 }
}
