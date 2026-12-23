$ErrorActionPreference = 'Stop'
$env:ROBLOX_API_KEY = 'test'
$env:UNIVERSE_ID = '2'
$env:PLACE_ID = '1'
$script = Join-Path $PSScriptRoot '../tools/describe.ps1'
$draft = Join-Path ([IO.Path]::GetTempPath()) 'describe-test.txt'
$failed = 0

function global:curl.exe {
    $global:request = $args -join ' '
    $global:sent = [IO.File]::ReadAllText($args[-1].Substring(1))
    $global:LASTEXITCODE = $global:code
    $global:answer
}

function Test-Describe([string]$Name, [string]$Text, [int]$Code, [string]$Expected, [bool]$Sends) {
    $global:code, $global:answer, $global:request, $global:sent = $Code, 'insufficient scope', '', ''
    if ($Text) { [IO.File]::WriteAllText($draft, $Text) }
    try {
        if ($Text) { & $script -DescriptionFile $draft | Out-Null } else { & $script | Out-Null }
        $outcome = 'success'
    } catch {
        $outcome = "failure $_"
    }
    $addressed = if ($Sends) {
        $global:request -like '*--request PATCH https://apis.roblox.com/cloud/v2/universes/2/places/1`?updateMask=description --header x-api-key: test *'
    } else {
        -not $global:request
    }
    if ($addressed -and $outcome -match $Expected) {
        Write-Host "ok   $Name"
    } else {
        Write-Host "FAIL ${Name}: $outcome $global:request"
        $script:failed++
    }
}

$smile = [char]::ConvertFromUtf32(0x1F608)
Test-Describe 'sends a description' "  Chess `"$smile`"`r`nline two`r`n" 0 '^success$' $true
$description = ($global:sent | ConvertFrom-Json).description
if ($description -cne "Chess `"$smile`"`nline two") {
    Write-Host "FAIL keeps quotes, emoji and lines: $global:sent"
    $failed++
}
Test-Describe 'fails when Roblox refuses' 'Chess' 22 '^failure Roblox refused the description, curl exit code 22: insufficient scope' $true
Test-Describe 'refuses a long description' ('x' * 1001) 0 '^failure The game description has 1001 characters' $false
Test-Describe 'refuses an empty description' ' ' 0 '^failure The game description is empty' $false
Test-Describe 'the real description fits' '' 0 '^success$' $true

$lines = [IO.File]::ReadAllLines((Join-Path $PSScriptRoot '../tools/description.txt'))
$decorated = @($lines | Where-Object { $_ -match '[\uD800-\uDFFF\u2190-\u2BFF\uFE0F]' })
if ($decorated.Count -ne 1 -or $decorated[0] -cne $lines[-1]) {
    Write-Host "FAIL emoji only in the last line: $($decorated.Count) lines have them"
    $failed++
}

if ($failed) { throw "$failed description tests failed" }
exit 0
