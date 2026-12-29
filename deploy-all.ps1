param(
  [string]$Message = "update",
  [switch]$SkipFrontend
)

$root = $PSScriptRoot

if (-not $SkipFrontend) {
  Set-Location (Join-Path $root "Frontend\mygrowth_app")
  flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings
  if ($LASTEXITCODE -ne 0) { Write-Host "Analyze found errors. Fix them first."; exit 1 }

  flutter build web --no-pub --release --dart-define=API_BASE_URL=https://mygrowth-diet-app.onrender.com/api/v1
  if ($LASTEXITCODE -ne 0) { Write-Host "Build failed"; exit 1 }

  Set-Location $root
  $webOutput = Join-Path $root "Frontend\mygrowth_app\build\web"
  $manifest = Join-Path $webOutput "precache_manifest.json"
  if (Test-Path -LiteralPath $manifest) {
    $buildId = (Get-FileHash -LiteralPath $manifest -Algorithm SHA256).Hash.ToLowerInvariant().Substring(0, 16)
  } else {
    $buildId = (Get-Content (Join-Path $webOutput ".last_build_id") -Raw).Trim()
  }
  $template = Get-Content (Join-Path $root "Frontend\mygrowth_app\scripts\service-worker.js.template") -Raw
  $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
  [System.IO.File]::WriteAllText((Join-Path $webOutput "service-worker.js"), $template.Replace("__BUILD_ID__", $buildId), $utf8NoBom)
  Copy-Item (Join-Path $webOutput "*") (Join-Path $root "web-deploy") -Recurse -Force
  if (-not (Test-Path -LiteralPath $manifest)) {
    Remove-Item -LiteralPath (Join-Path $root "web-deploy\precache_manifest.json") -Force -ErrorAction SilentlyContinue
  }
}

Set-Location $root
git add .

$staged = git diff --cached --name-only
if (-not $staged) { Write-Host "Nothing to commit."; exit 0 }

if ($staged | Select-String -Pattern '(^|/)\.env$') {
  Write-Host "A plain .env file is staged. Aborting."
  git reset
  exit 1
}

git commit -m $Message
git push
if ($LASTEXITCODE -ne 0) { Write-Host 'PUSH FAILED. Run git push again.'; exit 1 }
Write-Host 'Done. Vercel and Render are redeploying.'

