# Sets the display name to "AdaptFit" on Android and web (the generated files use "adaptfit").
# Run from the frontend folder: powershell -ExecutionPolicy Bypass -File tool\apply_branding.ps1
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

function Edit($path, $pairs) {
  if (-not (Test-Path $path)) { return }
  $t = Get-Content $path -Raw
  foreach ($p in $pairs) { $t = $t -replace $p[0], $p[1] }
  Set-Content $path $t -NoNewline
  Write-Host "Updated $path"
}

Edit 'android\app\src\main\AndroidManifest.xml' @(, @('android:label="[^"]*"', 'android:label="AdaptFit"'))
Edit 'web\index.html' @(
  @('<title>[^<]*</title>', '<title>AdaptFit</title>'),
  @('(name="apple-mobile-web-app-title"\s+content=")[^"]*"', '$1AdaptFit"'),
  @('(name="description"\s+content=")[^"]*"', '$1Adaptive strength training for athletes with disabilities."')
)
Edit 'web\manifest.json' @(
  @('"name":\s*"[^"]*"', '"name": "AdaptFit"'),
  @('"short_name":\s*"[^"]*"', '"short_name": "AdaptFit"'),
  @('"description":\s*"[^"]*"', '"description": "Adaptive strength training for athletes with disabilities."'),
  @('"background_color":\s*"[^"]*"', '"background_color": "#0A1A44"'),
  @('"theme_color":\s*"[^"]*"', '"theme_color": "#2B5BEA"')
)
Write-Host 'Done.'
