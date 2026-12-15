# pfQuest (turtle)
This AddOn is a [pfQuest](https://github.com/shagu/pfQuest) extension, which adds support for the [TurtleWoW](https://turtle-wow.org/) Private Server. In order to run this extension, the latest version of [pfQuest](https://github.com/shagu/pfQuest) is always required and only enUS-Gameclients are supported.

*Notice: Issues and bugs like "please add quest XYZ" and all other content requests will be silently ignored. This is, because the data is not manually added, but depends on the Turtle-WoW team to release their database to a trusted person that can produce pfQuest-turtle builds.*

If you wish to contribute, please feel free to send a [Pull Requests](https://github.com/shagu/pfQuest-turtle/pulls).

### Regarding 1.18.1

The 1.18.1 data is provided as-is from a scrape of TurtleWoW's database website and is subject to change with the availability of a more complete dataset.

## Install
*The latest version of [pfQuest](https://shagu.org/pfQuest) is required for this module to work.*

1. Download **[pfQuest-turtle](https://github.com/shagu/pfQuest-turtle/archive/master.zip)**
2. Unpack the Zip file
3. Rename the folder "pfQuest-turtle-master" to "pfQuest-turtle"
4. Copy "pfQuest-turtle" into Wow-Directory\Interface\AddOns
5. Restart Wow

## Compact database format

`db/items-turtle.lua`, `db/refloot-turtle.lua`, `db/units-turtle.lua` and
`db/objects-turtle.lua` store loot tables and spawn coordinates as strings
(`[45] = "U:5623=0.02;V:2113=0,3074=0"`, `["c"] = "46.2,9.3,14,25;..."`),
decoded on demand by pfQuest (`dbformat.lua`). This requires a pfQuest that
reads this format. Entries can still be added by hand in the old nested format:
pfQuest reads both. To compact them again, run pfQuest's converter with Lua 5.0
or newer:

    lua ../pfQuest/toolbox/compactdb.lua db/items-turtle.lua db/refloot-turtle.lua db/units-turtle.lua db/objects-turtle.lua
