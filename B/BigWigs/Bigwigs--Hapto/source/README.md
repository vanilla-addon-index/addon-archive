# BigWigs
BigWigs is a World of Warcraft AddOn to predict certain AI behaviour to improve the players performance.<br>
This Modification is built for Patch 1.12.1

## Requirements
| What | Needed for | Without it |
|---|---|---|
| WoW 1.12.1 client (OctoWoW) | everything | - |
| `tools\link-lod-addons.bat` run once, **or** DucielPerf 0.9.28+ with "Nested addon folders" on (see below) | every raid and dungeon boss module | no boss timers or warnings in raids; BigWigs shows a warning popup at login |
| [DucielPerf DLL](https://octowow.st/git/Hapto/DucielPerf) **0.9.27 or newer** (0.9.39 recommended: cones turn with the boss, areas sit exactly on the spell, ground shapes are freed after use, area scans make no garbage), with its `models` module on (default) | danger areas drawn in the world: bombs, novas, breath cones, ground fire... (see [Area drawings](https://octowow.st/git/Hapto/DucielPerf/wiki/Area-drawings)) | BigWigs works normally, areas are simply not drawn |
| [SuperWoW](https://github.com/balakethelock/SuperWoW) | exact cast detection: breath cones, Whirlwinds, Razorgore's egg count, click-to-target bars, vulnerability bars with raid marks | those features fall back to the combat log or are skipped |

Download DucielPerf from its [releases](https://octowow.st/git/Hapto/DucielPerf/releases) and follow its README to install it. Everything that uses a DLL checks for it first: nothing errors when it is missing.

## How to install
Clone https://octowow.st/git/Hapto/Bigwigs.git into your WoW/Interface/AddOns folder as "BigWigs" (or download the repository archive and rename the directory to "BigWigs").

Then make the raid modules visible to the game, either way:
- with the DucielPerf DLL 0.9.28 or newer: turn on **"Nested addon folders"** (settings window, Features tab, or `nestedaddons=1` in `ducielperf.cfg`), then log out to the login screen and back in. Nothing else to run. See [Nested addons](https://octowow.st/git/Hapto/DucielPerf/wiki/Nested-addons).
- without it: **double-click `tools\link-lod-addons.bat`** once and restart the game. It needs no admin rights and no PowerShell; run it again after an update that adds a new raid.

BigWigs checks at login and shows a popup if the modules are not visible, with the fix that applies to you.

The raid boss modules are load-on-demand sub-addons (`Raids\<X>\BigWigs_<X>.toc`, e.g. BigWigs_MC) that are only loaded when you enter their zone, which keeps login fast and memory low. The DLL setting, or the junctions `Interface\AddOns\BigWigs_<X>` made by the `.bat`, let the game see them. Outdoor/world bosses (`Raids\Other`) and battlegrounds still load with the core. To configure a raid's modules outside its zone, open its group under Boss options and click "Load modules".

## Patch notes
See [CHANGELOG.md](CHANGELOG.md) or the [wiki](https://octowow.st/git/Hapto/Bigwigs/wiki/Patch-notes).

## Contributing
If you would like to contribute, just open a pull request.

## Language support
Currently, only english clients are supported. In general, the Addon can work with other languages, but this support is only provided on a best-effort basis. It is much effort to support those languages. Feel free to contribute if you would like to have support for other languages.
