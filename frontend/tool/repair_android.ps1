# Restores the Android launch themes that the manifest needs (LaunchTheme and NormalTheme).
# Run from the frontend folder:  powershell -ExecutionPolicy Bypass -File tool\repair_android.ps1
# Safe to re-run: files that already define both themes are left alone.
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
$res = 'android\app\src\main\res'
if (-not (Test-Path 'android\app\src\main')) { Write-Error 'android folder not found. Run tool\setup_platforms.ps1 first.' }
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Write-IfNeeded($path, $content, $mustContain) {
  $dir = Split-Path $path
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
  $ok = $false
  if (Test-Path $path) {
    $t = Get-Content $path -Raw
    $ok = $true
    foreach ($m in $mustContain) { if ($t -notmatch [regex]::Escape($m)) { $ok = $false } }
  }
  if ($ok) { Write-Host "OK       $path" }
  else {
    [System.IO.File]::WriteAllText((Join-Path (Get-Location) $path), $content, $utf8)
    Write-Host "Restored $path"
  }
}

$styles = @'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- Shown while the app starts (light mode). -->
    <style name="LaunchTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowBackground">@drawable/launch_background</item>
    </style>
    <!-- Applied once Flutter has drawn its first frame. -->
    <style name="NormalTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowBackground">?android:colorBackground</item>
    </style>
</resources>
'@
$stylesNight = $styles -replace 'Theme.Light.NoTitleBar', 'Theme.Black.NoTitleBar'
$launch = @'
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@android:color/white" />
</layer-list>
'@

Write-IfNeeded "$res\values\styles.xml" $styles @('LaunchTheme', 'NormalTheme')
Write-IfNeeded "$res\values-night\styles.xml" $stylesNight @('LaunchTheme', 'NormalTheme')
Write-IfNeeded "$res\drawable\launch_background.xml" $launch @('layer-list')
Write-IfNeeded "$res\drawable-v21\launch_background.xml" $launch @('layer-list')

Write-Host ''
Write-Host 'Done. Now run:'
Write-Host '  flutter clean'
Write-Host '  flutter build apk --release --dart-define=API_BASE_URL=https://adaptfit-api-yx1i.onrender.com'