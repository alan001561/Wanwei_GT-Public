param(
    [Parameter(Mandatory)][string]$Folder,
    [string]$Suffix = '-0',
    [int]$Columns = 4,
    [int]$Width = 336,
    [int]$CropPercent = 55,
    [string]$Prefix = '*'
)
# Local QA contact sheet. Only recorded frames are read; never touches the release tree.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$rootFrames=(Resolve-Path -LiteralPath $Folder).Path
if ($Columns -lt 1 -or $Width -lt 80 -or $CropPercent -notin 1..100 -or $Suffix -notmatch '^[a-zA-Z0-9_-]*$') {
    throw 'Bad frame selection'
}
$sourceFrames=@(Get-ChildItem -LiteralPath $rootFrames -File -Filter "$Prefix$Suffix.png" |
    Where-Object { !$_.Name.StartsWith('inspect-') } | Sort-Object Name)
if (!$sourceFrames.Count) { throw 'No matching frames' }
$sample=[Drawing.Image]::FromFile($sourceFrames[0].FullName)
$cut=[int]($sample.Width*$CropPercent/100)
$left=[int](($sample.Width-$cut)/2)
$high=[int]($Width * $sample.Height / $cut)
$from=[Drawing.Rectangle]::new($left,0,$cut,$sample.Height)
$sample.Dispose()
$rows=[int][Math]::Ceiling($sourceFrames.Count/$Columns)
$contact=[Drawing.Bitmap]::new(($Columns*$Width),($rows*($high+22)))
$paint=[Drawing.Graphics]::FromImage($contact)
$label=[Drawing.Font]::new('Consolas',11)
try {
    $paint.Clear([Drawing.Color]::FromArgb(15,30,40))
    $paint.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    for ($n=0; $n -lt $sourceFrames.Count; $n++) {
        $frame=[Drawing.Image]::FromFile($sourceFrames[$n].FullName)
        $x=($n%$Columns)*$Width
        $y=[int][Math]::Floor($n/$Columns)*($high+22)
        $to=[Drawing.Rectangle]::new($x,$y,$Width,$high)
        try { $paint.DrawImage($frame,$to,$from,[Drawing.GraphicsUnit]::Pixel) }
        finally { $frame.Dispose() }
        $paint.DrawString($sourceFrames[$n].BaseName,$label,[Drawing.Brushes]::Wheat,$x+5,$y+$high+1)
    }
    $outFrames=Join-Path $rootFrames ("inspect-$Suffix-$CropPercent.png")
    $contact.Save($outFrames,[Drawing.Imaging.ImageFormat]::Png)
    Write-Output $outFrames
} finally {
    $paint.Dispose()
    $label.Dispose()
    $contact.Dispose()
}
