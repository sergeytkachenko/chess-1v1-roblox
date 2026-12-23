# Складає картинки плоскої дошки: дошку з двох кольорів і аркуш із фігур у папці pieces.
# Виходять board.png (1024 x 1024) і pieces.png (1020 x 816, прозоре тло). Потрібен Chrome або Edge.
# Після змін обидві картинки треба заново завантажити в Roblox і вписати їхні номери в Config.FLAT.
$ErrorActionPreference = 'Stop'
$browser = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $browser) { throw 'Chrome or Edge is required' }

function Render([string]$name, [int]$width, [int]$height) {
    $output = Join-Path $PSScriptRoot "$name.png"
    $profileDir = Join-Path $env:TEMP "chess-board2d-$PID-$name"
    $page = ([System.Uri](Join-Path $PSScriptRoot "$name.html")).AbsoluteUri
    $arguments = @(
        '--headless=new', '--hide-scrollbars', '--force-device-scale-factor=1', "--window-size=$width,$height",
        '--default-background-color=00000000', '--virtual-time-budget=5000', "--user-data-dir=`"$profileDir`"",
        "--screenshot=`"$output`"", $page
    )
    $started = Get-Date
    $process = Start-Process $browser -ArgumentList $arguments -PassThru -WindowStyle Hidden
    if (-not $process.WaitForExit(120000)) { $process.Kill(); throw 'The browser did not finish in two minutes' }
    Remove-Item $profileDir -Recurse -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path $output) -or (Get-Item $output).LastWriteTime -lt $started) { throw "No picture was made for $name" }
    "Rendered $name.png, $([math]::Round((Get-Item $output).Length / 1KB)) KB"
}

Render 'board' 1024 1024
Render 'pieces' 1020 816
