# PallyPower, OctoWoW edition

Paladin blessing assignments and casting for the 1.12 client, made for OctoWoW. Based on PallyPower TW Edition 1.066
(Aznamir; originally Sneakyfoot; Turtle WoW update with the Shaman column by Rake/Xerron).

## What it does

- Shows every paladin in your party or raid, the blessings each one knows (rank and talent) and which blessing each
  paladin gives to each class.
- The buff bar shows your own assignments: how many players of each class still need your blessing, who is dead or out
  of range, and how long your blessing has left.
- Warns you before your blessings run out (time and sound can be changed in Options).

## Changes in the OctoWoW edition

- **Normal blessings.** Paladins below level 52, who have no Greater Blessings yet, can use PallyPower too. Left-click on
  the buff bar casts the Greater Blessing on the whole class; right-click casts the normal blessing on one player. Without
  the Greater Blessing, or without Symbols of Kings, left-click casts the normal blessing. Each player gets a 10-minute
  timer, shown in the tooltip.
- **Works alone too.** Out of a group the buff bar shows one button for yourself: Might, or the first blessing you know.
  Turn the mouse wheel over it to pick another blessing; your choice is kept. "Show the buff bar when not in a group" in
  Options turns this off.
- **One key for everything.** Bind "Cast Next Needed Blessing" (or use `/pp buff`): each press blesses the class or player
  that needs it most, then refreshes blessings that are about to run out.
- **Auto-assign.** The leader or an assistant presses Auto (or `/pp auto`) and every paladin gets a blessing for every
  class, using talents and each class's order. Change the order with `/pp prio`.
- **Works in battlegrounds.** Assignments are shared with the battleground raid.
- **Auto Self Cast safe.** A blessing never lands on you by mistake when the client's Auto Self Cast option is on.
- **Symbols of Kings.** The bar title turns red when you have fewer than 10, and you are told when they run low or run out.
- **Report** (`/pp report`) lists which classes get each blessing.
- Blessings are recognized by their icon, so every client language works.
- Players who still run an older PallyPower keep syncing with you; they just do not see normal blessings.

## Commands

| Command | What it does |
|---|---|
| `/pp` | Show or hide the assignment window |
| `/pp buff` | Cast the blessing that is needed most |
| `/pp auto` | Assign blessings to every paladin (leader or assistant) |
| `/pp prio` | Show the auto-assign order |
| `/pp prio <class> <blessings>` | Change it, for example `/pp prio warrior kings might` |
| `/pp prio reset` | Back to the default order |
| `/pp report` | Post the assignments to your group |
| `/pp bar` | Show or hide the buff bar |

Key bindings (Key Bindings menu, "Pally Power"): Toggle Buff Bar, Report Assignments, Cast Next Needed Blessing,
Auto-Assign Blessings.

## In the assignment window

- Click a class slot in a paladin's row to cycle through the blessings that paladin knows; the mouse wheel goes both ways.
  Shift-click sets every class at once. Right-click clears the slot.
- Gold ranks are Greater Blessings, grey ranks are normal blessings.
- You can change your own row; the leader and assistants can change everyone's.

## Install

Install it from OctoLauncher's addon list, or copy the folder to `Interface\AddOns\PallyPower` in your client.

## Tests

The `tests` folder runs the addon outside the game against a stand-in for the 1.12 API (needs Lua 5.0):

    lua50 tests/run.lua . [folder with the original PallyPower]

With the second folder given, it also checks that the original PallyPower still reads the messages this edition sends.
