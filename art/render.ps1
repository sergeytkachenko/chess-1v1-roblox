# Renders art/poster.html to poster.png (1920x1080) with the installed Chrome or Edge.
# art/poster.html is written by art/poster.py. The Nano Banana poster is kept as art/poster-nanobanana.jpg.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$browser = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $browser) { throw 'Chrome or Edge is required' }

$output = Join-Path $root 'poster.png'
$profileDir = Join-Path $env:TEMP "chess-poster-$PID"
$page = ([System.Uri](Join-Path $PSScriptRoot 'poster.html')).AbsoluteUri
$arguments = @(
    '--headless=new', '--hide-scrollbars', '--force-device-scale-factor=1', '--window-size=1920,1080',
    '--enable-unsafe-swiftshader', '--virtual-time-budget=20000', "--user-data-dir=`"$profileDir`"",
    "--screenshot=`"$output`"", $page
)
$started = Get-Date
$process = Start-Process $browser -ArgumentList $arguments -PassThru -WindowStyle Hidden
if (-not $process.WaitForExit(120000)) { $process.Kill(); throw 'The browser did not finish in two minutes' }
Remove-Item $profileDir -Recurse -Force -ErrorAction SilentlyContinue
if (-not (Test-Path $output) -or (Get-Item $output).LastWriteTime -lt $started) { throw 'No picture was made' }
"Rendered poster.png, $([math]::Round((Get-Item $output).Length / 1KB)) KB"
