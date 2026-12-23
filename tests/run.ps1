# Assembles the test programs from src and tests, then runs them with the Luau command line tool.
param([string]$Luau = 'luau', [string]$OutputDirectory = (Join-Path ([System.IO.Path]::GetTempPath()) 'chess-tests'), [switch]$AssembleOnly,
    [ValidateSet('logic', 'flow', 'client', 'deep')][string[]]$Suites = @('logic', 'flow', 'client'), [string[]]$SuiteArguments = @())
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)
$require = '(?m)^local \w+ = require\(.*\)\s*$'

function Read-Source([string]$path) {
    [System.IO.File]::ReadAllText((Join-Path $root $path), $utf8).Replace("`r`n", "`n")
}

# A module sees the earlier modules as outer locals, so its own require lines are dropped.
function Get-Module([string]$name, [string]$path) {
    $source = [regex]::Replace((Read-Source $path), $require, '')
    "local $name = (function()`n$source`nend)()`n"
}

# The order matters: a module comes after every module it requires.
$review = Get-Module 'Review' 'src/shared/Review.lua'
$coach = Get-Module 'Coach' 'src/server/Coach.lua'
$shared = (Get-Module 'Config' 'src/shared/Config.lua') + (Get-Module 'Chess' 'src/shared/Chess.lua') + $review +
    (Get-Module 'PieceBuilder' 'src/shared/PieceBuilder.lua') + (Get-Module 'ChessAI' 'src/server/ChessAI.lua') + $coach
$live = Get-Module 'LiveCoach' 'src/server/LiveCoach.lua'
$lines = (Get-Module 'Phrases' 'src/shared/Phrases.lua') + (Get-Module 'CoachVoice' 'src/shared/CoachVoice.lua')
$puzzleData = Get-Module 'PuzzleData' 'src/server/PuzzleData.lua'
$match = $live + $puzzleData + (Get-Module 'Puzzles' 'src/server/Puzzles.lua') + (Get-Module 'Match' 'src/server/Match.lua')
$views = (Get-Module 'Easing' 'src/client/Easing.lua') +
    (Get-Module 'Sounds' 'src/client/Sounds.lua') + (Get-Module 'Effects' 'src/client/Effects.lua') +
    (Get-Module 'Motions' 'src/client/Motions.lua') + (Get-Module 'BoardView' 'src/client/BoardView.lua')
$windows = (Get-Module 'Kit' 'src/client/HudKit.lua') + (Get-Module 'Board2D' 'src/client/Board2D.lua') +
    (Get-Module 'HudMotions' 'src/client/HudMotions.lua') + (Get-Module 'Animals' 'src/client/Animals.lua') +
    (Get-Module 'HudLesson' 'src/client/HudLesson.lua') +
    (Get-Module 'HudPuzzle' 'src/client/HudPuzzle.lua') + (Get-Module 'HudReview' 'src/client/HudReview.lua') +
    (Get-Module 'HudTime' 'src/client/HudTime.lua') + (Get-Module 'Hud' 'src/client/Hud.lua')
$main = [regex]::Replace((Read-Source 'src/client/Main.lua'), $require, '')

$programs = [ordered]@{
    logic = (Get-Module 'Chess' 'src/shared/Chess.lua') + "local game = { GetService = function() return {} end }`n" +
        $review + (Get-Module 'ChessAI' 'src/server/ChessAI.lua') + $coach + $puzzleData + $live + $lines + (Read-Source 'tests/logic.lua')
    flow = (Read-Source 'tests/stubs.lua') + $shared + (Get-Module 'SavedStats' 'src/server/Stats.lua') +
        $match.Replace('script.Parent', 'STUB') + $lines + $views + (Read-Source 'tests/flow.lua')
    client = (Read-Source 'tests/stubs.lua') + (Read-Source 'tests/instances.lua') + $shared + $match + $lines + $views + $windows +
        "local CLIENT_MAIN = function()`n$main`nend`n" + (Read-Source 'tests/client.lua')
    deep = (Get-Module 'Chess' 'src/shared/Chess.lua') + "local game = { GetService = function() return {} end }`n" +
        (Get-Module 'ChessAI' 'src/server/ChessAI.lua') + (Read-Source 'tests/deep.lua')
}

New-Item -ItemType Directory -Force $OutputDirectory | Out-Null
$failed = $false
$arguments = if ($SuiteArguments) { @('-a') + $SuiteArguments } else { @() }
foreach ($name in $Suites) {
    $file = Join-Path $OutputDirectory "$name.luau"
    [System.IO.File]::WriteAllText($file, $programs[$name], $utf8)
    if ($AssembleOnly) { continue }
    $output = @(& $Luau $file @arguments)
    $code = $LASTEXITCODE
    "== $name"
    $output | Where-Object { $_ -match 'FAIL|passed' }
    if ($code -ne 0 -or -not ($output -match 'passed \d+, failed 0$')) {
        $failed = $true
        "exit code $code"
        $output | Select-Object -Last 15
    }
}
if ($failed) { exit 1 }
