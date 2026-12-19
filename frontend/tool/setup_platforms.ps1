# One-time setup for Windows PowerShell. Run from the frontend folder:
#   powershell -ExecutionPolicy Bypass -File tool\setup_platforms.ps1
# Generates the android/ios/web runner folders around the existing lib/ code, then applies the
# two Android settings AdaptFit needs (INTERNET permission, minSdk 23). Safe to re-run.
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Error 'Flutter is not on PATH. Install it from https://docs.flutter.dev/get-started/install/windows and reopen the terminal.'
}

# Back up our own code so `flutter create` can never replace it.
$backup = Join-Path $env:TEMP ('adaptfit_backup_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $backup | Out-Null
Copy-Item lib, test, pubspec.yaml, analysis_options.yaml -Destination $backup -Recurse -Force

flutter create --platforms=android,ios,web --project-name adaptfit --org com.adaptfit .

# Restore our files over anything the generator touched.
Remove-Item lib, test -Recurse -Force
Copy-Item (Join-Path $backup 'lib') . -Recurse -Force
Copy-Item (Join-Path $backup 'test') . -Recurse -Force
Copy-Item (Join-Path $backup 'pubspec.yaml') . -Force
Copy-Item (Join-Path $backup 'analysis_options.yaml') . -Force

flutter pub get

$manifest = 'android\app\src\main\AndroidManifest.xml'
if (Test-Path $manifest) {
  $text = Get-Content $manifest -Raw
  if ($text -notmatch 'android.permission.INTERNET') {
    $text = $text -replace '(<manifest[^>]*>)', "`$1`n    <uses-permission android:name=`"android.permission.INTERNET`"/>"
    Set-Content $manifest $text -NoNewline
    Write-Host 'Added INTERNET permission to AndroidManifest.xml'
  }
}

foreach ($f in 'android\app\build.gradle', 'android\app\build.gradle.kts') {
  if (Test-Path $f) {
    $t = Get-Content $f -Raw
    $t = $t -replace 'minSdk(Version)?\s*=?\s*flutter\.minSdkVersion', 'minSdk = 23'
    Set-Content $f $t -NoNewline
    Write-Host "Set minSdk 23 in $f"
  }
}

Write-Host ''
Write-Host 'Done. With the backend running (npm run dev in backend):'
Write-Host '  flutter run -d chrome        # web, API at localhost:4000'
Write-Host '  flutter run                  # Android emulator, API at 10.0.2.2:4000'