param([string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$source = Join-Path $ProjectRoot 'brand-source'
$images = Join-Path $ProjectRoot 'assets\images'
$res = Join-Path $ProjectRoot 'android\app\src\main\res'
$board = [System.Drawing.Bitmap]::new((Join-Path $source 'file_00000000d0a891f5afffac6ddc0da1ad.png'))
$mascot = [System.Drawing.Bitmap]::new((Join-Path $source 'file_00000000099c91f58c286a22bfd27846.png'))
if($board.Width -ne 1672 -or $board.Height -ne 941 -or $mascot.Width -ne 1312 -or $mascot.Height -ne 1199) { throw 'Different source artwork dimensions; review crop coordinates first.' }
function Resize-Bitmap([System.Drawing.Bitmap]$bmp,[int]$width,[int]$height,[string]$path) {
    $out=[System.Drawing.Bitmap]::new($width,$height,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g=[System.Drawing.Graphics]::FromImage($out)
    try {
        $g.Clear([System.Drawing.Color]::Transparent)
        $g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $g.DrawImage($bmp,0,0,$width,$height)
        $out.Save($path,[System.Drawing.Imaging.ImageFormat]::Png)
    } finally {$g.Dispose();$out.Dispose()}
}
# The left panel is the exact approved logo (exclude the design-board caption).
$logo=$board.Clone([System.Drawing.Rectangle]::new(40,0,930,850),[System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
Resize-Bitmap $logo 620 567 (Join-Path $images 'fox_beacon_logo.png')
Resize-Bitmap $mascot 760 695 (Join-Path $images 'fox_beacon_mascot.png')
# Crop the right-side launcher icon; transparent rounded corners preserve its shape.
$crop=$board.Clone([System.Drawing.Rectangle]::new(1017,190,596,586),[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$w=$crop.Width; $h=$crop.Height
$icon=[System.Drawing.Bitmap]::new($w,$h,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$graphics=[System.Drawing.Graphics]::FromImage($icon); $graphics.DrawImageUnscaled($crop,0,0); $graphics.Dispose()
$seen=[bool[]]::new($w*$h); $q=[System.Collections.Generic.Queue[int]]::new()
foreach($i in @(0,($w-1),($w*($h-1)),($w*$h-1))) { $q.Enqueue($i);$seen[$i]=$true }
while($q.Count -gt 0) {
    $i=$q.Dequeue();$x=$i % $w;$y=[int][math]::Floor($i/$w);$c=$icon.GetPixel($x,$y)
    # Only remove the pale board connected to external corners, not white artwork.
    if($c.R -lt 115 -or $c.G -lt 105 -or $c.B -lt 100) {continue}
    $icon.SetPixel($x,$y,[System.Drawing.Color]::Transparent)
    foreach($n in @(@{x=$x-1;y=$y},@{x=$x+1;y=$y},@{x=$x;y=$y-1},@{x=$x;y=$y+1})) {
        if($n.x -ge 0 -and $n.x -lt $w -and $n.y -ge 0 -and $n.y -lt $h) {
            $j=$n.y*$w+$n.x
            if(!$seen[$j]){$seen[$j]=$true;$q.Enqueue($j)}
        }
    }
}
$square=[System.Drawing.Bitmap]::new($w,$w,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g=[System.Drawing.Graphics]::FromImage($square);$g.Clear([System.Drawing.Color]::Transparent);$g.DrawImageUnscaled($icon,0,[int](($w-$h)/2));$g.Dispose()
Resize-Bitmap $square 512 512 (Join-Path $images 'fox_beacon_icon.png')
$density=@{'mdpi'=48;'hdpi'=72;'xhdpi'=96;'xxhdpi'=144;'xxxhdpi'=192}
foreach($key in $density.Keys) { $n=$density[$key]; Resize-Bitmap $square $n $n (Join-Path $res "mipmap-$key\fox_beacon_launcher.png") }
# Adaptive icon: Android's mask trims the outer canvas; keep the radio antenna within the safe area.
$adaptive=[System.Drawing.Bitmap]::new(432,432,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g=[System.Drawing.Graphics]::FromImage($adaptive)
$g.Clear([System.Drawing.Color]::Transparent)
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.DrawImage($square,76,76,280,280)
$g.Dispose()
$nodpi=Join-Path $res 'drawable-nodpi';New-Item -ItemType Directory -Path $nodpi -Force|Out-Null
$adaptive.Save((Join-Path $nodpi 'fox_beacon_adaptive_foreground.png'),[System.Drawing.Imaging.ImageFormat]::Png)
$anydpi=Join-Path $res 'mipmap-anydpi-v26';New-Item -ItemType Directory -Path $anydpi -Force|Out-Null
@'
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/fox_beacon_navy" />
    <foreground android:drawable="@drawable/fox_beacon_adaptive_foreground" />
</adaptive-icon>
'@ | Set-Content -Encoding utf8 (Join-Path $anydpi 'fox_beacon_launcher.xml')
@'
<resources><color name="fox_beacon_navy">#001E40</color></resources>
'@ | Set-Content -Encoding utf8 (Join-Path $res 'values\fox_beacon_colors.xml')
$logo.Dispose();$mascot.Dispose();$board.Dispose();$crop.Dispose();$icon.Dispose();$square.Dispose();$adaptive.Dispose()
