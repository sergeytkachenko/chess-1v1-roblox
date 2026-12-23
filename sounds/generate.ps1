# Makes the game sounds with ElevenLabs from prompts.json and saves them here as wav files.
# The key is read from the ELEVENLABS_API_KEY environment variable (see op.env for 1Password) and is never printed or saved.
#   sounds\generate.ps1                       makes only the missing files
#   sounds\generate.ps1 -Only betrayal -Force makes one sound again
param([string[]]$Only, [switch]$Force)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$key = $env:ELEVENLABS_API_KEY
if (-not $key) { $key = [Environment]::GetEnvironmentVariable('ELEVENLABS_API_KEY', 'User') }
if (-not $key) { throw 'ELEVENLABS_API_KEY is not set' }

$utf8 = New-Object System.Text.UTF8Encoding($false)
$prompts = [System.IO.File]::ReadAllText("$PSScriptRoot\prompts.json", $utf8) | ConvertFrom-Json
foreach ($name in $Only) {
    if ($prompts.name -notcontains $name) { throw "Unknown sound: $name" }
}
foreach ($prompt in $prompts) {
    $file = "$PSScriptRoot\$($prompt.name).wav"
    if ($Only -and $Only -notcontains $prompt.name) { continue }
    if ((Test-Path $file) -and -not $Force) { "$($prompt.name): already exists"; continue }

    $body = @{
        text = $prompt.text
        duration_seconds = $prompt.seconds
        prompt_influence = 0.6
        model_id = 'eleven_text_to_sound_v3'
    } | ConvertTo-Json
    try {
        $response = Invoke-WebRequest 'https://api.elevenlabs.io/v1/sound-generation?output_format=wav_44100' `
            -Method Post -Headers @{ 'xi-api-key' = $key } -ContentType 'application/json' `
            -Body $utf8.GetBytes($body) -UseBasicParsing
    } catch {
        $detail = if ($_.ErrorDetails) { $_.ErrorDetails.Message } else { $_.Exception.Message }
        throw "$($prompt.name): ElevenLabs refused: $detail"
    }
    [System.IO.File]::WriteAllBytes($file, $response.Content)
    "$($prompt.name): $([math]::Round($response.Content.Length / 1KB)) KB, cost $($response.Headers['character-cost'])"
}
