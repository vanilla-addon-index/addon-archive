# Juggler for OctoWoW

Juggler is a Shaman addon that shows your Lightning Shield and Water Shield charges as glowing orbs and reminds you when your shield drops in combat. This is a backport of Juggler 1.0.0 from WoW: Forever to the English OctoWoW 1.12 client.

**Backport version** `1.0.0-octowow.1`

## Project status

**Work in progress.** The backport passed Lua 5.0.3 syntax checks and tests with simulated WoW 1.12 APIs. Shield tracking in combat, reminder timing, and visual effects still need verification in the live OctoWoW client. Features and behavior may change as testing continues.

**AI-assisted development.** AI tools were used to help develop this backport.

## Features

- Track Lightning Shield and Water Shield charges, including in combat. The display lights one orb per charge up to three, then shows the total as `xN` for higher counts.
- Customize the separate **Storm** (Lightning Shield) and **Water** profiles, including orb layout and depletion order. Move the display with optional snap-to-grid positioning.
- Get a two-second pulse by default if you enter combat without a shield or lose it during combat. The reminder repeats every 15 seconds while you stay in combat and the shield is confirmed missing. It stops when you regain a shield.
- Enable or disable the refresh fade. The display flashes three times at 60 seconds remaining when the client reports the buff duration.
- Preview four- and five-stack Maelstrom Weapon animations. Live effects require the client to report the `Maelstrom Weapon` buff with at least four stacks. Live availability on OctoWoW is still unverified.

## Installation

Use an English OctoWoW 1.12 client. Juggler runs without `ClassicAPI.dll`.

1. Exit OctoWoW. If you already have Juggler installed, move the old `Juggler` folder outside `Interface/AddOns`.
2. Extract `Juggler-v1.0.0-OctoWoW.zip` into `Interface/AddOns`. The manifest should be at `Interface/AddOns/Juggler/Juggler.toc`.
3. Launch OctoWoW and enable **Juggler** in the **AddOns** menu at character selection.
4. Log in as a Shaman, cast Lightning Shield or Water Shield, and type `/jug` to open settings.

## Slash commands

| Command | What it does |
| --- | --- |
| `/jug` or `/juggle` | Open the settings window. |
| `/jug visuals` | Edit the Storm and Water profiles and orb layout. |
| `/jug combat` | Configure the missing-shield reminder and refresh fade. |
| `/jug unlock` | Move the shield display. |
| `/jug lock` | Save and lock the display position. |
| `/jug status` | Print shield detection, the current charge count, and Maelstrom status in chat. |
| `/jug maelstrom` | Open Maelstrom settings. |
| `/jug maelstrom test4` or `/jug maelstrom test5` | Preview the corresponding four- or five-stack effect. |
| `/jug maelstrom stop` | End the Maelstrom preview. |
| `/jug reset window` | Recenter the settings window and restore its default size. |

## Reporting issues

Include your OctoWoW client version and language, the Juggler version, steps to reproduce, and any Lua error text. For shield tracking issues, also include the output of `/jug status`, the charge count shown on the in-game buff, and whether you were in combat.
