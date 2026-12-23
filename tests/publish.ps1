$ErrorActionPreference = 'Stop'
$env:ROBLOX_API_KEY = 'test'
$env:PLACE_ID = '1'
$env:GITHUB_OUTPUT = Join-Path ([IO.Path]::GetTempPath()) 'publish-test-output'
$script = Join-Path $PSScriptRoot '../tools/publish.ps1'
$failed = 0

function global:curl.exe {
    $global:requests += , ($args -join ' ')
    $index = [Math]::Min($global:requests.Count, $global:answers.Count) - 1
    $code, $body, $status = $global:answers[$index]
    $global:LASTEXITCODE = $code
    $body
    if ($args -contains '--write-out') { $status }
}

function Test-Publish([string]$Name, [object[]]$Answers, [string]$Expected, [int]$Requests) {
    $global:answers = $Answers
    $global:requests = @()
    Set-Content $env:GITHUB_OUTPUT '' -Encoding utf8
    try {
        & $script -TimeoutSeconds 2 -PauseSeconds 0 | Out-Null
        $outcome = 'success'
    } catch {
        $outcome = 'failure'
    }
    $result = "$outcome " + (Get-Content $env:GITHUB_OUTPUT -Raw).Trim()
    $count = $global:requests.Count
    $upload, $polls = $global:requests
    $addressed = $upload -like '*PATCH https://apis.roblox.com/assets/v1/assets/1 --header x-api-key: test *' -and
        -not ($polls | Where-Object { $_ -notlike '* https://apis.roblox.com/assets/v1/operations/a-1 --header x-api-key: test' })
    if ($addressed -and $result -match $Expected -and ($Requests -eq 0 -or $count -eq $Requests)) {
        Write-Host "ok   $Name"
    } else {
        Write-Host "FAIL $Name ($count requests): $result"
        $script:failed++
    }
}

$accepted = 0, '{"path":"operations/a-1","done":false}', '200'
$published = 0, '{"path":"operations/a-1","done":true,"response":{"revisionId":"7","isPublished":true}}', '200'
$rejected = 0, '{"path":"operations/a-1","done":true,"error":{"code":3,"message":"bad\nfile 100%"}}', '200'
$saved = 0, '{"path":"operations/a-1","done":true,"response":{"revisionId":"7"}}', '200'
$unnumbered = 0, '{"path":"operations/a-1","done":true,"response":{"isPublished":true}}', '200'
$outage = 22, 'service unavailable', '503'
$maintenance = 0, '<html>maintenance</html>', '200'
$forbidden = 22, 'insufficient scope', '403'
$unauthorized = 22, 'invalid key', '401'
$long = 22, ('x' * 1000), '500'

Test-Publish 'waits until Roblox publishes' @($accepted, $accepted, $accepted, $published) '^success version=7\s+result=Roblox published version 7$' 4
Test-Publish 'accepts an immediate confirmation' @(, $published) '^success version=7\s+result=Roblox published version 7$' 1
Test-Publish 'survives a short outage' @($accepted, $outage, $published) '^success version=7\s+result=Roblox published version 7$' 3
Test-Publish 'survives an unreadable status' @($accepted, $maintenance, $published) '^success version=7\s+result=Roblox published version 7$' 3
Test-Publish 'fails at once when the key may not read the status' @($accepted, $forbidden) '^failure result=Roblox accepted the upload, but ROBLOX_API_KEY may not read its status \(HTTP 403\).*insufficient scope.*$' 2
Test-Publish 'fails at once when the key is rejected' @($accepted, $unauthorized) '^failure result=Roblox accepted the upload, but ROBLOX_API_KEY may not read its status \(HTTP 401\).*invalid key.*$' 2
Test-Publish 'fails when the upload is refused' @(, $outage) '^failure result=Roblox refused the upload, curl exit code 22: service unavailable.*$' 1
Test-Publish 'shortens a long reason' @(, $long) '^failure result=Roblox refused the upload.{275}\.\.\.$' 1
Test-Publish 'fails without an operation' @(, (0, '{}')) '^failure result=Roblox did not return an operation.*$' 1
Test-Publish 'fails when Roblox rejects the game' @($accepted, $rejected) '^failure result=Roblox rejected the game: bad file 100% \(code 3\).*$' 2
Test-Publish 'fails when Roblox does not return the version' @($accepted, $unnumbered) '^failure result=Roblox published the game but did not return its version.*$' 2
Test-Publish 'fails when the version is not published' @($accepted, $saved) '^failure result=Roblox processed the upload but did not publish it.*$' 2
Test-Publish 'fails when Roblox stays silent' @(, $accepted) '^failure result=Roblox did not confirm the upload in 2 seconds.*$' 0
Test-Publish 'fails when the status stays unavailable' @($accepted, $outage) '^failure result=Roblox did not confirm.*service unavailable.*$' 0

if ($failed) { throw "$failed publish tests failed" }
exit 0
