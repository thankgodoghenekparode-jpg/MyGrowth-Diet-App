$root = $PSScriptRoot
Set-Location (Join-Path $root "Frontend\mygrowth_app")
flutter build web --release --dart-define=API_BASE_URL=https://mygrowth-diet-app.onrender.com/api/v1
if ($LASTEXITCODE -ne 0) { Write-Host "Build failed"; exit 1 }

Set-Location $root
$webOutput = Join-Path $root "Frontend\mygrowth_app\build\web"
$manifest = Join-Path $webOutput "precache_manifest.json"
if (Test-Path -LiteralPath $manifest) {
  $buildId = (Get-FileHash -LiteralPath $manifest -Algorithm SHA256).Hash.ToLowerInvariant().Substring(0, 16)
} else {
  # Newer Flutter web builds no longer write a precache manifest. Hash the
  # compiled app so every web release gets a fresh service-worker cache.
  $buildId = (Get-FileHash (Join-Path $webOutput "main.dart.js") -Algorithm SHA256).Hash.ToLowerInvariant().Substring(0, 16)
}
$template = Get-Content (Join-Path $root "Frontend\mygrowth_app\scripts\service-worker.js.template") -Raw
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText((Join-Path $webOutput "service-worker.js"), $template.Replace("__BUILD_ID__", $buildId), $utf8NoBom)
Copy-Item (Join-Path $webOutput "*") (Join-Path $root "web-deploy") -Recurse -Force
if (-not (Test-Path -LiteralPath $manifest)) {
  Remove-Item -LiteralPath (Join-Path $root "web-deploy\precache_manifest.json") -Force -ErrorAction SilentlyContinue
}

git add .
git status
