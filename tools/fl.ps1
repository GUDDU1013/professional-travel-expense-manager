$ProjectRoot = Split-Path -Parent $PSScriptRoot
$env:PUB_CACHE = Join-Path $ProjectRoot ".tooling\pub_cache"
$env:GRADLE_USER_HOME = Join-Path $ProjectRoot ".tooling\gradle"
$env:FLUTTER_SUPPRESS_ANALYTICS = "true"
$FlutterBat = Join-Path $ProjectRoot ".tooling\flutter\bin\flutter.bat"
& $FlutterBat @args
exit $LASTEXITCODE
