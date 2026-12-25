param(
    [string]$Source = 'tools/branding/fox_beacon_icon_source.png'
)

# Package the approved image without redrawing it. Android's adaptive mask
# crops an inset of its 108dp layers; keep the complete fox and antenna in it.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$sourcePath = if ([IO.Path]::IsPathRooted($Source)) { $Source } else { Join-Path $root $Source }
$original = [Drawing.Bitmap]::new((Resolve-Path -LiteralPath $sourcePath).Path)

function Write-Png([Drawing.Bitmap]$Image, [string]$RelativePath) {
    $destination = Join-Path $root $RelativePath
    $Image.Save($destination, [Drawing.Imaging.ImageFormat]::Png)
}

function New-Canvas([int]$Size) {
    $bitmap = [Drawing.Bitmap]::new($Size, $Size, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    return $bitmap
}

function Resize-Icon([Drawing.Bitmap]$Image, [int]$Size, [string]$Path) {
    $bitmap = New-Canvas $Size
    $graphics = [Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.Clear([Drawing.Color]::Transparent)
        $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $graphics.DrawImage($Image, [Drawing.Rectangle]::new(0, 0, $Size, $Size))
        Write-Png $bitmap $Path
    } finally {
        $graphics.Dispose()
        $bitmap.Dispose()
    }
}

try {
    if ($original.Width -ne $original.Height -or $original.Width -lt 512) {
        throw 'The approved icon must be a square PNG at least 512 pixels wide.'
    }
    $size = $original.Width
    $rounded = New-Canvas $size
    $canvas = [Drawing.Graphics]::FromImage($rounded)
    $shape = [Drawing.Drawing2D.GraphicsPath]::new()
    $brush = [Drawing.TextureBrush]::new($original)
    try {
        # Round only the tile corners for the in-app and legacy images.
        # Keep the whole original composition within that tile.
        $radius = [int]($size * 0.19)
        $diameter = 2 * $radius
        $shape.AddArc(0, 0, $diameter, $diameter, 180, 90)
        $shape.AddArc($size - $diameter, 0, $diameter, $diameter, 270, 90)
        $shape.AddArc($size - $diameter, $size - $diameter, $diameter, $diameter, 0, 90)
        $shape.AddArc(0, $size - $diameter, $diameter, $diameter, 90, 90)
        $shape.CloseFigure()
        $canvas.Clear([Drawing.Color]::Transparent)
        $canvas.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $canvas.FillPath($brush, $shape)

        Resize-Icon $rounded 512 'assets/images/fox_beacon_icon.png'
        $densities = @{ mdpi = 48; hdpi = 72; xhdpi = 96; xxhdpi = 144; xxxhdpi = 192 }
        foreach ($density in $densities.Keys) {
            Resize-Icon $rounded $densities[$density] "android/app/src/main/res/mipmap-$density/fox_beacon_launcher.png"
        }
    } finally {
        $brush.Dispose()
        $shape.Dispose()
        $canvas.Dispose()
        $rounded.Dispose()
    }

    # 432px corresponds to the full 108dp layer at xxxhdpi. Center the
    # approved square in the layer, with a dark navy matte matching its edges.
    $adaptive = New-Canvas 432
    $graphics = [Drawing.Graphics]::FromImage($adaptive)
    try {
        $navy = [Drawing.Color]::FromArgb(1, 27, 63)
        $graphics.Clear($navy)
        $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $graphics.DrawImage($original, [Drawing.Rectangle]::new(86, 86, 260, 260))
        Write-Png $adaptive 'android/app/src/main/res/drawable-nodpi/fox_beacon_adaptive_foreground.png'
        [IO.File]::WriteAllText(
            (Join-Path $root 'android/app/src/main/res/values/fox_beacon_colors.xml'),
            '<resources><color name="fox_beacon_navy">#011B3F</color></resources>' + [Environment]::NewLine
        )
    } finally {
        $graphics.Dispose()
        $adaptive.Dispose()
    }
} finally {
    $original.Dispose()
}
