# pfQuest-turtle for OctoWoW Forever

Turtle WoW quests, NPCs, items, objects and zones for **pfQuest on the OctoWoW Forever client**. It also adds
Turtle's interface extras: party progress, nameplate objectives and loot panels.

It needs the Forever build of pfQuest. Install
[pfQuest](https://octowow.st/git/praxis/pfQuest/src/branch/master); that README has the
full install steps and commands.

## Install

1. Install pfQuest first.
2. Download this repository as a zip and extract it. Rename the folder to `pfQuest-turtle`.
3. Put it next to pfQuest in `_classic_beta_/Interface/AddOns/`. Enable both addons on the character screen.

## Credits

- Data and code: **pfQuest-turtle** by Eric Mauser ([Shagu](https://github.com/shagu)), [rivi-s](https://github.com/rivi-s/pfQuest-turtle),
  Gurky and the other contributors. MIT License; the original LICENSE is kept in this repository.
- The only OctoWoW change is one line at the top of each Lua file (`setfenv(1, pfQuestEnv)`), so the files run in
  pfQuest's compatibility environment. The converter is in the `porting/` folder of the pfQuest repository.

How to port your own 1.12 addon: see [CONVERTING.md](https://octowow.st/git/praxis/pfQuest/src/branch/master/CONVERTING.md).
