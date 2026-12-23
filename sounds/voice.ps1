# Makes the coach's voice for the game review with ElevenLabs.
# Every line of Review.LINES (src\shared\Review.lua) becomes sounds\voice\<name>.wav. Then all of them are glued
# into one file, sounds\coach.wav: that one is uploaded to Roblox, and the game plays a part of it for each line.
# The script prints where each line starts and stops; paste that into Config.VOICE.lines.
# The voice, the model and its settings are in sounds\voice.json.
# The key is read from the ELEVENLABS_API_KEY environment variable (see op.env for 1Password) and is never printed or saved.
#   sounds\voice.ps1                    makes only the missing lines and glues the file
#   sounds\voice.ps1 -Only x_w -Force   makes one line again
#   sounds\voice.ps1 -Voices            lists the voices of the account
#   sounds\voice.ps1 -Stay <folder>     afterwards waits for <folder>\request.txt (the same arguments, or "stop")
#                                       and answers in <folder>\reply.txt: several runs with one 1Password approval
param([string[]]$Only, [switch]$Force, [switch]$Voices, [string]$Stay)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$key = $env:ELEVENLABS_API_KEY
if (-not $key) { $key = [Environment]::GetEnvironmentVariable('ELEVENLABS_API_KEY', 'User') }
if (-not $key) { throw 'ELEVENLABS_API_KEY is not set' }

$root = Split-Path $PSScriptRoot -Parent
$clips = "$PSScriptRoot\voice"
$utf8 = New-Object System.Text.UTF8Encoding($false)
$plain = [Globalization.CultureInfo]::InvariantCulture
$GAP = 0.5   # seconds of silence between the lines
$LEAD = 0.1  # and before the first one

Add-Type -TypeDefinition @'
using System;

// Sound as 16-bit mono samples.
public static class CoachVoice
{
    public static short[] Samples(byte[] data, int offset)
    {
        short[] result = new short[(data.Length - offset) / 2];
        Buffer.BlockCopy(data, offset, result, 0, result.Length * 2);
        return result;
    }

    public static int Peak(short[] samples)
    {
        int peak = 1;
        foreach (short sample in samples)
        {
            peak = Math.Max(peak, Math.Abs((int)sample));
        }
        return peak;
    }

    // Cuts the silence at both ends and fades the tail out.
    public static short[] Trim(short[] samples, int rate)
    {
        int quiet = Peak(samples) / 50;
        int first = 0, last = samples.Length - 1;
        while (first < last && Math.Abs((int)samples[first]) <= quiet) first++;
        while (last > first && Math.Abs((int)samples[last]) <= quiet) last--;
        first = Math.Max(0, first - rate / 50);
        last = Math.Min(samples.Length - 1, last + rate / 8);
        short[] result = new short[last - first + 1];
        Array.Copy(samples, first, result, 0, result.Length);
        int fade = Math.Min(rate / 25, result.Length);
        for (int i = 0; i < fade; i++)
        {
            int at = result.Length - fade + i;
            result[at] = (short)(result[at] * (fade - i) / fade);
        }
        return result;
    }

    public static byte[] Pcm(short[] samples, double gain)
    {
        short[] loud = new short[samples.Length];
        for (int i = 0; i < samples.Length; i++)
        {
            loud[i] = (short)Math.Max(-32767, Math.Min(32767, Math.Round(samples[i] * gain)));
        }
        byte[] result = new byte[loud.Length * 2];
        Buffer.BlockCopy(loud, 0, result, 0, result.Length);
        return result;
    }

    public static byte[] Wav(byte[] pcm, int rate)
    {
        byte[] file = new byte[44 + pcm.Length];
        Text("RIFF", file, 0); Number(36 + pcm.Length, file, 4); Text("WAVE", file, 8);
        Text("fmt ", file, 12); Number(16, file, 16);
        file[20] = 1; file[22] = 1; // plain samples, one channel
        Number(rate, file, 24); Number(rate * 2, file, 28);
        file[32] = 2; file[34] = 16; // two bytes a sample
        Text("data", file, 36); Number(pcm.Length, file, 40);
        Buffer.BlockCopy(pcm, 0, file, 44, pcm.Length);
        return file;
    }

    static void Text(string text, byte[] file, int at)
    {
        for (int i = 0; i < text.Length; i++) file[at + i] = (byte)text[i];
    }

    static void Number(int value, byte[] file, int at)
    {
        BitConverter.GetBytes(value).CopyTo(file, at);
    }
}
'@

function Invoke-Eleven([string]$Method, [string]$Path, $Body) {
    $request = @{ Uri = "https://api.elevenlabs.io$Path"; Method = $Method; Headers = @{ 'xi-api-key' = $key }; UseBasicParsing = $true }
    if ($Body) {
        $request.ContentType = 'application/json'
        $request.Body = $utf8.GetBytes(($Body | ConvertTo-Json -Depth 6 -Compress))
    }
    try {
        return Invoke-WebRequest @request
    } catch {
        $detail = if ($_.ErrorDetails) { $_.ErrorDetails.Message } else { $_.Exception.Message }
        throw "ElevenLabs refused ${Method} $(($Path -split '\?')[0]): $detail"
    }
}

function Show-Voices {
    $next = ''
    do {
        $path = '/v2/voices?page_size=100'
        if ($next) { $path += "&next_page_token=$next" }
        $page = $utf8.GetString((Invoke-Eleven 'GET' $path).RawContentStream.ToArray()) | ConvertFrom-Json
        foreach ($voice in $page.voices) {
            $labels = $voice.labels
            '{0} | {1} | {2} | {3} {4} {5} | {6} | {7}. {8}' -f $voice.voice_id, $voice.name, $voice.category,
                $labels.gender, $labels.age, $labels.accent, $labels.use_case, $labels.description, $voice.description
        }
        $next = $page.next_page_token
    } while ($page.has_more -and $next)
}

# The coach's lines, in the order they stand in Review.LINES.
function Read-Lines {
    $lua = [IO.File]::ReadAllText("$root\src\shared\Review.lua", $utf8)
    $block = [regex]::Match($lua, '(?s)Review\.LINES = \{(.*?)\r?\n\}').Groups[1].Value
    $found = [regex]::Matches($block, '(?m)^\s*(\w+) = "([^"]*)",')
    if ($found.Count -eq 0) { throw 'No lines found in Review.LINES' }
    foreach ($match in $found) {
        [pscustomobject]@{ name = $match.Groups[1].Value; text = $match.Groups[2].Value }
    }
}

function New-Clips($Lines, $Config, [string[]]$Only, [bool]$Force) {
    $rate = [int]$Config.rate
    New-Item -ItemType Directory -Force $clips | Out-Null
    foreach ($line in $Lines) {
        $file = "$clips\$($line.name).wav"
        if ($Only -and $Only -notcontains $line.name) { continue }
        if ((Test-Path $file) -and -not $Force) { continue }
        $body = @{ text = $line.text; model_id = $Config.model_id; voice_settings = $Config.settings }
        $response = Invoke-Eleven 'POST' "/v1/text-to-speech/$($Config.voice_id)?output_format=pcm_$rate" $body
        $samples = [CoachVoice]::Trim([CoachVoice]::Samples($response.RawContentStream.ToArray(), 0), $rate)
        [IO.File]::WriteAllBytes($file, [CoachVoice]::Wav([CoachVoice]::Pcm($samples, 1), $rate))
        '{0}: {1} s, cost {2}' -f $line.name, ($samples.Length / $rate).ToString('0.00', $plain), $response.Headers['character-cost']
    }
}

# Glues the lines into sounds\coach.wav, equally loud, and prints where each one is.
function Join-Clips($Lines, $Config) {
    $rate = [int]$Config.rate
    $sounds = @{}
    $peak = 1
    foreach ($line in $Lines) {
        $file = "$clips\$($line.name).wav"
        if (-not (Test-Path $file)) { throw "No audio for the line $($line.name)" }
        $bytes = [IO.File]::ReadAllBytes($file)
        if ([BitConverter]::ToInt32($bytes, 24) -ne $rate) { throw "$($line.name).wav has another sample rate: make it again with -Force" }
        $sounds[$line.name] = [CoachVoice]::Samples($bytes, 44)
        $peak = [Math]::Max($peak, [CoachVoice]::Peak($sounds[$line.name]))
    }
    $gain = [Math]::Min(4.0, 0.89 * 32767 / $peak) # the loudest place is at -1 dB
    $stream = New-Object IO.MemoryStream
    $lead = New-Object byte[] ([int]($rate * $LEAD) * 2)
    $silence = New-Object byte[] ([int]($rate * $GAP) * 2)
    $stream.Write($lead, 0, $lead.Length)
    $table = @()
    foreach ($line in $Lines) {
        $start = $stream.Length / 2 / $rate
        $pcm = [CoachVoice]::Pcm($sounds[$line.name], $gain)
        $stream.Write($pcm, 0, $pcm.Length)
        $stop = $stream.Length / 2 / $rate
        $stream.Write($silence, 0, $silence.Length)
        # A little wider than the line itself: the silence around it is long enough.
        $table += "`t`t`t{0} = {{ {1}, {2} }}," -f $line.name,
            [Math]::Max(0.0, $start - 0.02).ToString('0.00', $plain), ($stop + 0.05).ToString('0.00', $plain)
    }
    $file = [CoachVoice]::Wav($stream.ToArray(), $rate)
    [IO.File]::WriteAllBytes("$PSScriptRoot\coach.wav", $file)
    'coach.wav: {0} s, {1} KB, voice {2}' -f ($stream.Length / 2 / $rate).ToString('0.0', $plain), [Math]::Round($file.Length / 1KB), $Config.voice_name
    'Paste into Config.VOICE.lines:'
    $table
}

function Invoke-Run([string[]]$Only, [bool]$Force, [bool]$Voices) {
    if ($Voices) {
        Show-Voices
        return
    }
    $config = [IO.File]::ReadAllText("$PSScriptRoot\voice.json", $utf8) | ConvertFrom-Json
    if (-not $config.voice_id) { throw 'Choose a voice first: put its id into sounds\voice.json (see -Voices)' }
    $lines = @(Read-Lines)
    foreach ($name in $Only) {
        if ($lines.name -notcontains $name) { throw "Unknown line: $name" }
    }
    New-Clips $lines $config $Only $Force
    Join-Clips $lines $config
}

if (-not $Stay) {
    Invoke-Run $Only ([bool]$Force) ([bool]$Voices)
    return
}

New-Item -ItemType Directory -Force $Stay | Out-Null
$request, $reply = "$Stay\request.txt", "$Stay\reply.txt"
$arguments = @{ Only = $Only; Force = [bool]$Force; Voices = [bool]$Voices }
$idle = [Diagnostics.Stopwatch]::StartNew()
while ($true) {
    if ($arguments) {
        $answer = New-Object System.Collections.Generic.List[string]
        try {
            Invoke-Run @arguments | ForEach-Object { $answer.Add([string]$_) }
        } catch {
            $answer.Add("FAILED: $($_.Exception.Message)")
        }
        [IO.File]::WriteAllText("$reply.tmp", ($answer -join "`n"), $utf8)
        Move-Item -Force "$reply.tmp" $reply
        $arguments = $null
        $idle.Restart()
    }
    if ($idle.Elapsed.TotalMinutes -gt 40) { break }
    Start-Sleep -Milliseconds 500
    if (Test-Path $request) {
        $tokens = ([IO.File]::ReadAllText($request, $utf8)).Trim() -split '\s+'
        Remove-Item $request
        if ($tokens[0] -eq 'stop') { break }
        $arguments = @{ Only = @(); Force = $false; Voices = $false }
        for ($i = 0; $i -lt $tokens.Count; $i++) {
            switch ($tokens[$i]) {
                '-Force' { $arguments.Force = $true }
                '-Voices' { $arguments.Voices = $true }
                '-Only' { $i++; $arguments.Only = @($tokens[$i] -split ',') }
            }
        }
    }
}
'The voice script has stopped.'
