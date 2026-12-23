param([string]$DescriptionFile = (Join-Path $PSScriptRoot 'description.txt'))

$ErrorActionPreference = 'Stop'
$limit = 1000

if (-not $env:ROBLOX_API_KEY) { throw 'ROBLOX_API_KEY is not set' }

$description = [IO.File]::ReadAllText($DescriptionFile).Replace("`r`n", "`n").Trim()
if (-not $description) { throw 'The game description is empty' }
if ($description.Length -gt $limit) { throw "The game description has $($description.Length) characters, the limit is $limit" }

$request = Join-Path ([IO.Path]::GetTempPath()) 'describe-request.json'
[IO.File]::WriteAllText($request, (@{ description = $description } | ConvertTo-Json -Compress))

$answer = curl.exe --silent --show-error --fail-with-body --max-time 60 --request PATCH `
    "https://apis.roblox.com/cloud/v2/universes/$env:UNIVERSE_ID/places/$env:PLACE_ID`?updateMask=description" `
    --header "x-api-key: $env:ROBLOX_API_KEY" `
    --header 'content-type: application/json' `
    --data-binary "@$request" | Out-String
if ($LASTEXITCODE -ne 0) { throw "Roblox refused the description, curl exit code ${LASTEXITCODE}: $answer" }
Write-Host 'Roblox accepted the game description'
