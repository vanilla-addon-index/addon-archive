# Atlas-CFM_Core

The on-demand half of [Atlas-CFM](https://git.duciel.dev/duciel/Atlas-CFM), the dungeon map, loot and quest browser for World of Warcraft 1.12: maps, loot browser, quest panel, search and all the data tables. It is LoadOnDemand and loads the first time Atlas is used, which keeps login and /reload fast.

It does nothing on its own: **both addons are required**.

## Installation

1. Install [Atlas-CFM](https://git.duciel.dev/duciel/Atlas-CFM) in `Interface\AddOns\Atlas-CFM`.
2. Install this repository in `Interface\AddOns\Atlas-CFM_Core`. With git, from `Interface\AddOns`:
   `git clone https://git.duciel.dev/duciel/Atlas-CFM_Core.git`
   From a ZIP download, rename the extracted folder to exactly `Atlas-CFM_Core`; `Atlas-CFM_Core.toc` must be directly inside it.
3. Enable both addons on the character selection screen. Update both at the same time.

The profession, set and quest data are nested addons in `Packs\`. The game only sees them with the "Nested addon folders" setting of [DucielPerf](https://git.duciel.dev/duciel/DucielPerf) (`nestedaddons=1` in `ducielperf.cfg`).

## More

Usage, options and technical notes are in the [Atlas-CFM README](https://git.duciel.dev/duciel/Atlas-CFM) and its `SPLIT-README.txt`. Same license as Atlas-CFM.
