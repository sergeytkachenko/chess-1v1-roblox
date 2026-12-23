param(
    [int]$TimeoutSeconds = 300,
    [int]$PauseSeconds = 3
)

$ErrorActionPreference = 'Stop'
$api = 'https://apis.roblox.com/assets/v1'

function Save-Result([string]$Message) {
    $text = ($Message -replace '\s+', ' ').Trim()
    if ($text.Length -gt 300) { $text = $text.Substring(0, 300) + '...' }
    Write-Host $text
    if ($env:GITHUB_OUTPUT) { "result=$text" | Out-File $env:GITHUB_OUTPUT -Append -Encoding utf8 }
}

trap {
    Save-Result "$_"
    break
}

if (-not $env:ROBLOX_API_KEY) { throw 'ROBLOX_API_KEY is not set' }

$request = Join-Path ([IO.Path]::GetTempPath()) 'publish-request.json'
"{`"assetId`": $env:PLACE_ID, `"assetType`": `"Place`", `"published`": true}" | Set-Content -Encoding ascii -NoNewline $request

$answer = curl.exe --silent --show-error --fail-with-body --request PATCH `
    "$api/assets/$env:PLACE_ID" `
    --header "x-api-key: $env:ROBLOX_API_KEY" `
    --form "request=<$request" `
    --form 'fileContent=@ChessGame.rbxlx;type=application/xml' | Out-String
if ($LASTEXITCODE -ne 0) { throw "Roblox refused the upload, curl exit code ${LASTEXITCODE}: $answer" }

$operation = $answer | ConvertFrom-Json
$path = $operation.path
if ($path -notmatch '^operations/[\w-]+$') { throw "Roblox did not return an operation: $answer" }
Write-Host "Roblox accepted the upload, waiting for $path"

$deadline = (Get-Date).AddSeconds($TimeoutSeconds)
while (-not $operation.done) {
    if ((Get-Date) -ge $deadline) {
        throw "Roblox did not confirm the upload in $TimeoutSeconds seconds, the game may still update later. Last answer: $answer"
    }
    Start-Sleep -Seconds $PauseSeconds
    $lines = @(curl.exe --silent --show-error --fail-with-body --max-time 20 `
        --write-out '\n%{http_code}' `
        "$api/$path" `
        --header "x-api-key: $env:ROBLOX_API_KEY")
    $succeeded = $LASTEXITCODE -eq 0
    $status = $lines[-1]
    $answer = ($lines | Select-Object -SkipLast 1) -join "`n"
    if ($status -in '401', '403') {
        throw "Roblox accepted the upload, but ROBLOX_API_KEY may not read its status (HTTP $status), the game may still update: $answer"
    }
    if ($succeeded) {
        try { $operation = $answer | ConvertFrom-Json } catch { Write-Host "Roblox sent an unreadable status, asking again" }
    }
}

if ($operation.error) { throw "Roblox rejected the game: $($operation.error.message) (code $($operation.error.code))" }
if (-not $operation.response.isPublished) { throw "Roblox processed the upload but did not publish it: $answer" }
$version = $operation.response.revisionId
if ($version -notmatch '^\d+$') { throw "Roblox published the game but did not return its version: $answer" }
if ($env:GITHUB_OUTPUT) { "version=$version" | Out-File $env:GITHUB_OUTPUT -Append -Encoding utf8 }
Save-Result "Roblox published version $version"
