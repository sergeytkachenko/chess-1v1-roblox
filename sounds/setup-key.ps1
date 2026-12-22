# Asks for the ElevenLabs key, saves it in the user's environment variable and makes the sounds.
# The key is typed hidden and is never printed or written to the project.
$ErrorActionPreference = 'Stop'
$secret = Read-Host 'Paste the ElevenLabs key and press Enter' -AsSecureString
$key = [Net.NetworkCredential]::new('', $secret).Password.Trim()
if (-not $key) { throw 'Nothing was pasted, run the command again' }
[Environment]::SetEnvironmentVariable('ELEVENLABS_API_KEY', $key, 'User')
$env:ELEVENLABS_API_KEY = $key
'The key is saved. Making the sounds...'
& "$PSScriptRoot\generate.ps1"
'Done.'
