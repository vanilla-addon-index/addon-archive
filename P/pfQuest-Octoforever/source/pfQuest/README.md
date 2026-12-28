# pfQuest for OctoWoW Forever

Quest helper for the **OctoWoW Forever client** (the modern 70334 client that plays on the Turtle WoW / Octo
server). It shows where quest monsters, items and objects are on the world map and minimap, and it adds a quest
tracker, a database browser (`/db`) and gathering-node tracking.

This repository is the Forever build of pfQuest. The game logic and the quest database are unchanged. A small compatibility
layer (`compat/forever.lua`) lets the 1.12 addon code run on the modern client.

## Install

1. Close the game.
2. Download this repository as a zip and extract it. Rename the folder to `pfQuest`.
3. Download the [pfQuest-turtle](https://octowow.st/git/praxis/pfQuest-turtle/src/branch/master)
   as well. It holds the Turtle WoW quests, items and zones. Rename that folder to `pfQuest-turtle`.
4. Put both folders into `_classic_beta_/Interface/AddOns/`:

   ```text
   _classic_beta_/Interface/AddOns/
     pfQuest/pfQuest.toc
     pfQuest-turtle/pfQuest-turtle.toc
   ```

5. Start the game and enable both addons on the character screen (AddOns button).

OctoWoW client updates also install both folders, so you only need these steps for a manual install.

## Use

| Command | What it does |
| --- | --- |
| `/db` | opens the database browser (search for quests, NPCs, items and objects) |
| `/db config` | opens the settings |
| `/db query` | asks the server which quests you have completed, so the map stops showing them |
| `/db show` | shows or hides the map and minimap nodes |

The first time you log in, pfQuest asks which mode you prefer. Run `/db query` once per character so that
completed quests are hidden.

## What is different from the 1.12 addon

- The map buttons ("All Quests", "Level Range") sit in the top-right corner of the world map.
- The 1.12 quest log window does not exist on this client. Quests are in the quest panel of the map. pfQuest's
  quest-log decorations (level prefixes, database buttons) are therefore off.
- The Blizzard quest areas on the map are generated from the same server spawns that pfQuest uses, so the blue
  areas and the pfQuest dots agree.
- pfQuest does not write any Blizzard global. Because of that it cannot taint secure actions (bars, casting,
  leaving the game).

## Reporting problems

Use the OctoReport tool in the client folder, or open an issue on this repository. Include the Lua error text
(the error window has a copy button) and the zone you were in.

## Credits

All of the actual work is theirs:

- **pfQuest**, by Eric Mauser ([Shagu](https://github.com/shagu/pfQuest)), with contributors. MIT License.
- **pfQuest fork with Turtle and RavenCraft fixes**, maintained by [rivi-s](https://github.com/rivi-s/pfQuest).
  This port builds from that fork.
- **pfQuest-turtle** (Turtle WoW data), by Shagu, rivi-s, Gurky and other contributors
  ([rivi-s/pfQuest-turtle](https://github.com/rivi-s/pfQuest-turtle)).

The OctoWoW port adds only `compat/forever.lua` and `compat/forever-post.lua`, plus one line at the top of each
Lua file (`setfenv(1, pfQuestEnv)`). The converter that builds this repository from the unmodified fork is in
`porting/` (`porting/build.py`). The original LICENSE is kept in this repository.

Want to port another 1.12 addon? See [CONVERTING.md](CONVERTING.md).
