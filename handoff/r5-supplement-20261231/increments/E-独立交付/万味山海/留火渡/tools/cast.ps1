param([string[]]$People=@('chaotang','mixian','daoxiao','xiaolong','naidou','mapo','yuwan','outang','yuebing'))
$ErrorActionPreference='Stop'
$base=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$blender='E:\AI总控中心\项目\ChatGPT\开放世界网站\.tools\blender-4.5.16\blender-4.5.16-windows-x64\blender.exe'
if (-not (Test-Path -LiteralPath $blender)) { throw '需要本机 Blender 4.5.16' }
$env:APPDATA=Join-Path $base 'build\runtime'; $env:LOCALAPPDATA=$env:APPDATA; $env:TMP=Join-Path $base 'build\temp'; $env:TEMP=$env:TMP
$env:BLENDER_USER_RESOURCES=Join-Path $base 'build\runtime\Blender'; $env:PYTHONDONTWRITEBYTECODE='1'; $env:OPENBLAS_NUM_THREADS='1'; $env:OMP_NUM_THREADS='1'
foreach($name in $People) {
 if ($name -notmatch '^[a-z]+$') { throw '人物代号不合法' }
 $mem=Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory
 $disk=Get-PSDrive -Name E
 $space=$disk.Free-[math]::Max(50gb,($disk.Used+$disk.Free)*.15)
 if ($mem.AvailableMBytes -lt 1350 -or ($mem.CommitLimit-$mem.CommittedBytes) -lt 1350mb -or $space -lt 320mb) {Write-Output "资源稍紧，保留已完成的角色。尚未开始 $name"; exit 3}
 $out=Join-Path $base ('build\sculpt-'+$name+'.log')
 Write-Output "生成 $name"
 & $blender --background --factory-startup --disable-autoexec --threads 2 --python-exit-code 2 --python (Join-Path $PSScriptRoot 'sculpt.py') -- $name *> $out
 if ($LASTEXITCODE -ne 0) {Get-Content -LiteralPath $out -Tail 20;exit 2}
 Get-Content -LiteralPath $out -Tail 8
}
