# Builds ChessGame.rbxlx (a Roblox place file) from the Lua sources in src.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)
$script:nextId = 0

function New-Item3D([string]$class, [string]$name, [string]$properties, [string]$children) {
    $script:nextId++
    "<Item class=`"$class`" referent=`"RBX$($script:nextId)`"><Properties><string name=`"Name`">$name</string>$properties</Properties>$children</Item>`n"
}

function New-ScriptItem([string]$class, [string]$name, [string]$path) {
    $source = [System.IO.File]::ReadAllText((Join-Path $root $path), $utf8).Replace("`r`n", "`n")
    if ($source.Contains(']]>')) { throw "$path contains ]]>, which breaks CDATA" }
    New-Item3D $class $name "<ProtectedString name=`"Source`"><![CDATA[$source]]></ProtectedString>" ''
}

function New-PartItem([string]$class, [string]$name, [double[]]$size, [double[]]$position, [uint32]$color, [int]$material, [string]$extra) {
    $cframe = "<CoordinateFrame name=`"CFrame`"><X>$($position[0])</X><Y>$($position[1])</Y><Z>$($position[2])</Z>" +
        '<R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>'
    $properties = "<bool name=`"Anchored`">true</bool>$cframe" +
        "<Vector3 name=`"size`"><X>$($size[0])</X><Y>$($size[1])</Y><Z>$($size[2])</Z></Vector3>" +
        "<Color3uint8 name=`"Color3uint8`">$color</Color3uint8><token name=`"Material`">$material</token>" +
        '<token name="TopSurface">0</token><token name="BottomSurface">0</token>' + $extra
    New-Item3D $class $name $properties ''
}

# Static world: the ground and the spawn point. Everything else is built by MapBuilder when the game starts.
$ground = New-PartItem 'Part' 'Ground' @(300, 4, 300) @(0, -2, 0) 4284783438 1280 ''
$spawn = New-PartItem 'SpawnLocation' 'Spawn' @(10, 0.4, 10) @(0, 0.2, 2) 4292264362 784 '<bool name="Neutral">true</bool><int name="Duration">0</int>'
$workspace = New-Item3D 'Workspace' 'Workspace' '<bool name="StreamingEnabled">false</bool>' ($ground + $spawn)

$shared = New-Item3D 'Folder' 'Shared' '' (
    (New-ScriptItem 'ModuleScript' 'Chess' 'src\shared\Chess.lua') +
    (New-ScriptItem 'ModuleScript' 'Config' 'src\shared\Config.lua') +
    (New-ScriptItem 'ModuleScript' 'CoachVoice' 'src\shared\CoachVoice.lua') +
    (New-ScriptItem 'ModuleScript' 'Phrases' 'src\shared\Phrases.lua') +
    (New-ScriptItem 'ModuleScript' 'PieceBuilder' 'src\shared\PieceBuilder.lua') +
    (New-ScriptItem 'ModuleScript' 'Review' 'src\shared\Review.lua'))
$replicated = New-Item3D 'ReplicatedStorage' 'ReplicatedStorage' '' $shared

$server = New-Item3D 'Folder' 'ChessServer' '' (
    (New-ScriptItem 'Script' 'Main' 'src\server\Main.lua') +
    (New-ScriptItem 'ModuleScript' 'Match' 'src\server\Match.lua') +
    (New-ScriptItem 'ModuleScript' 'ChessAI' 'src\server\ChessAI.lua') +
    (New-ScriptItem 'ModuleScript' 'Coach' 'src\server\Coach.lua') +
    (New-ScriptItem 'ModuleScript' 'Funnel' 'src\server\Funnel.lua') +
    (New-ScriptItem 'ModuleScript' 'LiveCoach' 'src\server\LiveCoach.lua') +
    (New-ScriptItem 'ModuleScript' 'MapBuilder' 'src\server\MapBuilder.lua') +
    (New-ScriptItem 'ModuleScript' 'PuzzleData' 'src\server\PuzzleData.lua') +
    (New-ScriptItem 'ModuleScript' 'Puzzles' 'src\server\Puzzles.lua') +
    (New-ScriptItem 'ModuleScript' 'Stats' 'src\server\Stats.lua'))
$serverScripts = New-Item3D 'ServerScriptService' 'ServerScriptService' '' $server

$client = New-Item3D 'Folder' 'ChessClient' '' (
    (New-ScriptItem 'LocalScript' 'Main' 'src\client\Main.lua') +
    (New-ScriptItem 'ModuleScript' 'Board2D' 'src\client\Board2D.lua') +
    (New-ScriptItem 'ModuleScript' 'Animals' 'src\client\Animals.lua') +
    (New-ScriptItem 'ModuleScript' 'BoardView' 'src\client\BoardView.lua') +
    (New-ScriptItem 'ModuleScript' 'CameraRig' 'src\client\CameraRig.lua') +
    (New-ScriptItem 'ModuleScript' 'Easing' 'src\client\Easing.lua') +
    (New-ScriptItem 'ModuleScript' 'Effects' 'src\client\Effects.lua') +
    (New-ScriptItem 'ModuleScript' 'Hud' 'src\client\Hud.lua') +
    (New-ScriptItem 'ModuleScript' 'HudKit' 'src\client\HudKit.lua') +
    (New-ScriptItem 'ModuleScript' 'HudMotions' 'src\client\HudMotions.lua') +
    (New-ScriptItem 'ModuleScript' 'HudLesson' 'src\client\HudLesson.lua') +
    (New-ScriptItem 'ModuleScript' 'HudPuzzle' 'src\client\HudPuzzle.lua') +
    (New-ScriptItem 'ModuleScript' 'HudReview' 'src\client\HudReview.lua') +
    (New-ScriptItem 'ModuleScript' 'HudTime' 'src\client\HudTime.lua') +
    (New-ScriptItem 'ModuleScript' 'Motions' 'src\client\Motions.lua') +
    (New-ScriptItem 'ModuleScript' 'Sounds' 'src\client\Sounds.lua'))
$playerScripts = New-Item3D 'StarterPlayerScripts' 'StarterPlayerScripts' '' $client
$starterPlayer = New-Item3D 'StarterPlayer' 'StarterPlayer' '<float name="CharacterWalkSpeed">22</float>' $playerScripts

# LightingStyle 0 = Realistic. A property missing here loads as off, so shadows must be switched on explicitly.
# Technology 4 = Future, the old name of the same style. Without it Studio migrates the place to flat lighting.
$lighting = New-Item3D 'Lighting' 'Lighting' '<token name="Technology">4</token><token name="LightingStyle">0</token><bool name="PrioritizeLightingQuality">true</bool><bool name="GlobalShadows">true</bool>' ''

$document = '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" ' +
    'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">' + "`n" +
    $workspace + $lighting + $replicated + $serverScripts + $starterPlayer + '</roblox>'

$null = [xml]$document   # fails here if the XML is malformed
$output = Join-Path $root 'ChessGame.rbxlx'
[System.IO.File]::WriteAllText($output, $document, $utf8)
"Built ChessGame.rbxlx, $([math]::Round((Get-Item $output).Length / 1KB)) KB"
