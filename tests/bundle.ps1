# Packs every Lua source and test into one JSON file, so it can be loaded on https://play.luau.org
$root = Split-Path -Parent $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)
$files = @{}
Get-ChildItem "$root\src", "$root\tests" -Recurse -Filter *.lua | ForEach-Object {
    $name = $_.FullName.Substring($root.Length + 1).Replace('\', '/')
    $files[$name] = [System.IO.File]::ReadAllText($_.FullName, $utf8)
}
$json = $files | ConvertTo-Json -Compress
[System.IO.File]::WriteAllText("$PSScriptRoot\bundle.json", $json, $utf8)
"bundled $($files.Count) files"
