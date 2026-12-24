# Traitor Chess

[![Play on Roblox](https://img.shields.io/badge/play_on-Roblox-black?logo=roblox)](https://www.roblox.com/games/94036357263849)
[![Version](https://img.shields.io/github/v/tag/sergeytkachenko/chess-1v1-roblox?label=version&color=blue)](https://github.com/sergeytkachenko/chess-1v1-roblox/tags)
[![Visits](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fgames.roblox.com%2Fv1%2Fgames%3FuniverseIds%3D10789375874&query=%24.data%5B0%5D.visits&label=visits&color=blue)](https://www.roblox.com/games/94036357263849)
[![Playing now](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fgames.roblox.com%2Fv1%2Fgames%3FuniverseIds%3D10789375874&query=%24.data%5B0%5D.playing&label=playing%20now&color=brightgreen)](https://www.roblox.com/games/94036357263849)
[![Favorites](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fgames.roblox.com%2Fv1%2Fgames%3FuniverseIds%3D10789375874&query=%24.data%5B0%5D.favoritedCount&label=favorites&color=orange)](https://www.roblox.com/games/94036357263849)
[![Likes](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fgames.roblox.com%2Fv1%2Fgames%2Fvotes%3FuniverseIds%3D10789375874&query=%24.data%5B0%5D.upVotes&label=likes&color=orange)](https://www.roblox.com/games/94036357263849)
[![Build](https://img.shields.io/github/actions/workflow/status/sergeytkachenko/chess-1v1-roblox/publish.yml?branch=main&label=build)](https://github.com/sergeytkachenko/chess-1v1-roblox/actions/workflows/publish.yml)
[![Secret scan](https://img.shields.io/github/actions/workflow/status/sergeytkachenko/chess-1v1-roblox/secrets.yml?branch=main&label=secret%20scan)](https://github.com/sergeytkachenko/chess-1v1-roblox/actions/workflows/secrets.yml)

A Roblox chess game with a secret: one enemy knight or bishop works for you, and one of yours works for them.

![Game cover](thumbnail.png)

## How to play

1. Sit down at a board and play against a friend or a bot.
2. Before the game, secretly pick an enemy knight or bishop. You have 15 seconds, then the game picks for you.
3. From move 5 on, once per game, betray instead of making a move: your traitor stays on its square and changes sides.
4. You cannot betray while your king is in check, or if the traitor would give check at once.
5. After the game, the coach goes through every move with you.

The **Play** button starts a traitor game, **Classic chess** starts regular chess with no traitors. The time key next to it sets the clock: popular times from 1 to 30 minutes, **Custom** (1–60 minutes plus 0–60 seconds per move) or no clock. During a game, the **2D** key swaps the 3D board for a flat one and back.

**Puzzles** gives you positions from the open [Lichess puzzle database](https://database.lichess.org/#puzzles) (CC0): find the best move, ask for a hint, and get harder puzzles as you improve. How it works is in [ADR 0002](docs/adr/0002-lichess-puzzles.md).

**Learn with the coach** starts a calm game against the easy bot. The coach comments on your moves, warns you about threats and gives advice in English, Ukrainian or Spanish.

Why the rules are what they are is in [ADR 0001](docs/adr/0001-traitor-mode.md), how the coach works in [ADR 0003](docs/adr/0003-coach-mode.md).

## What is where

| Path | Contents |
| --- | --- |
| `src/` | All game code, in Luau: `server`, `client` and `shared` |
| `tests/` | Rules, match and interface tests, plus nightly bot games |
| `build.ps1` | Builds `ChessGame.rbxlx`, which Roblox Studio opens |
| `puzzles/` | Picks the puzzles for `src/server/PuzzleData.lua` from the Lichess database |
| `tools/` | Publishing to Roblox, and the game description shown there |
| `.github/workflows/` | Checks, publishing, nightly games, statistics |
| `art/`, `sounds/` | Pictures and sounds, with the scripts that make them |
| `docs/` | Decisions and the design system |

## Quick start

Open `ChessGame.rbxlx` in Roblox Studio and press Test. After changing the code, rebuild it:

```powershell
./build.ps1
```

`make publish` tests `main` on GitHub, publishes the game and its description (`tools/description.txt`) to Roblox and tags the commit with the version number.
