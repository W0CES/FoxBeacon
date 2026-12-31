# Regenerate the standalone public policy page from the same Markdown file
# that is bundled in Fox Beacon. Run after editing PRIVACY.md.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$source = Get-Content -LiteralPath (Join-Path $root 'PRIVACY.md') -Raw -Encoding UTF8
$body = foreach ($paragraph in ($source.Trim() -split '\r?\n\s*\r?\n')) {
    $clean = $paragraph.Trim()
    if ($clean.StartsWith('# ')) {
        '<h1>' + [System.Net.WebUtility]::HtmlEncode($clean.Substring(2)) + '</h1>'
    } elseif ($clean.StartsWith('## ')) {
        '<h2>' + [System.Net.WebUtility]::HtmlEncode($clean.Substring(3)) + '</h2>'
    } else {
        $encoded = [System.Net.WebUtility]::HtmlEncode($clean)
        $encoded = $encoded -replace '\*\*(.+?)\*\*', '<strong>$1</strong>'
        $encoded = $encoded -replace '`([^`]+)`', '<code>$1</code>'
        '<p>' + $encoded + '</p>'
    }
}
$header = @'
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Fox Beacon Privacy Policy</title>
<style>
:root { color-scheme: light dark; }
body { margin: 0; font: 1rem/1.65 system-ui, sans-serif; }
main { max-width: 760px; margin: auto; padding: 32px 24px 64px; }
h1 { line-height: 1.2; font-size: 2rem; border-bottom: 3px solid #e67e39; padding-bottom: 14px; }
h2 { font-size: 1.25rem; margin-top: 2em; line-height: 1.35; }
p { margin: 0 0 1em; overflow-wrap: anywhere; }
code { font-size: .93em; }
</style>
</head>
<body><main>
'@
$footer = '</main></body></html>'
$output = Join-Path $root 'docs/privacy.html'
[System.IO.File]::WriteAllText($output, ($header + "`n" + ($body -join "`n") + "`n" + $footer + "`n"), (New-Object System.Text.UTF8Encoding($false)))
Write-Host "Generated $output"
