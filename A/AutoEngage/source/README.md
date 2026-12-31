AutoEngage takes the busywork out of melee. Tick the abilities you want, then just press them. If you don't have a living enemy targeted, AutoEngage picks one for you and starts your auto-attack, then your ability goes off as normal. It works on plain buttons and on macros that cast a ticked ability, so there are no macros to write.

- **Smart targeting:** the physically closest enemy (with UnitXP_SP3), or a raid-mark kill order or the lowest-health mob nearby as the fallback (with SuperWoW). Plain Tab targeting if neither is installed.
- **Target marker:** an arrow or chevrons over the picked mob's nameplate so you can find it in the chaos. It changes color when you're out of melee range and can stay on whatever you target.
- **Training wheels:** with TWThreat, it stops your auto-attack and holds your abilities before you pull threat off the tank, with a snarky warning. It lets you go again once your threat drops. Stop and resume points are adjustable, there's an on/off key, and holding Alt overrides it.
- **One window for everything:** /ae opens the settings with mouseover help on every option.

OctoWoW / Turtle WoW 1.12 client. SuperWoW, UnitXP_SP3 and TWThreat are optional; each one unlocks the features listed above.

## Install
Download the zip from **Releases**, or use Code → Download ZIP and copy the **AutoEngage** folder from inside it into your AddOns folder:

    /path/to/your/OctoWoW/Interface/AddOns/

The folder must be named exactly `AutoEngage`. Fully restart the game (a /reload won't pick up a new addon).

**Optional:** [UnitXP_SP3](https://github.com/allfoxwy/UnitXP_SP3). With it, AutoEngage targets the enemy **physically closest** to you. Without it, it uses the game's normal Tab targeting (an enemy in front of you).

## How it works
When you press a ticked ability:
1. **No target, or it's dead or friendly?** It targets the closest enemy.
2. **Not auto-attacking?** It starts auto-attack. Skipped while in Stealth or Prowl, so openers still work.
3. The ability fires as normal.

Works from your action bars and keybinds, for plain abilities **and macros**. A macro counts if any spell it `/cast`s (or its `#showtooltip`) is ticked. `[conditions]` and `(Rank X)` are ignored when reading it, so `/cast [myrawpower:>=80] Heroic Strike` counts as Heroic Strike.

## Setup
Type `/ae` to open the window:
- **Enabled:** turns the whole addon on or off
- **Auto-target enemy:** turn off to only start auto-attack and never change your target
- **Start auto-attack:** turn off to only target
- **Use UnitXP (closest):** closest enemy with UnitXP, Tab target without
- **Show all my spells:** also list non-melee spells from your spellbook (for Charge-style abilities or anything else)
- **The ability list:** every melee ability for your class, learned or not, so you can set up both specs. Unlearned ones show in grey. Tick the ones you want. **Nothing is ticked by default.**
- **All / None** buttons
- **Mark the mob it picks:** when AutoEngage picks a target for you, it marks that mob's nameplate for a few seconds (nameplates must be on, V key). Styles: **Arrow** (bobbing arrow above it) or **Chevrons** (flashing arrows on both sides). Clicking a style previews it on your current target. It doesn't use raid marks, so it never clashes with your group's icons. With SuperWoW it marks the exact mob.
- **Mark every target that is targeted:** marks whatever you target, however you targeted it, for as long as it's your target.
- The marker is **cyan in melee range and red when you're out of range**. Click the **In range color** / **Out of range color** swatches in the window to pick your own.

Ticks are saved for your account and survive respecs.

## Kill order (needs SuperWoW)
Tick **Use kill order** and click **Set order...** to pick which raid marks to go after and in what order (default Skull, then Cross). When your target dies, the next ability press targets the first ticked mark that's still alive.

When no ticked mark is left, or nothing is marked, it picks the **lowest-health enemy within about 10 yards**, closest first on a tie. If nothing is that close, it falls back to the closest enemy. This reads enemies from nameplates, so keep nameplates on.

## Training wheels
Tick **Training wheels** and when you get within 5% of pulling threat (by default: 105% of the tank's threat in melee range, 125% farther out), AutoEngage stops your auto-attack and **holds your ticked abilities and AutoEngage** until your threat falls another 10% (to about 95%). Two sliders in the window set **Stop at** and **Resume at**, as % of the tank's threat (melee pulls at 110%; ranged pulls later and is adjusted for you). You get a sound and a message letting you know (and giving you a hard time about it).

**On/off key:** click **Set on/off key** in the window and press the key you want; that key then turns training wheels on and off (right-click the button to clear it). WoW can't bind Ctrl, Shift or Alt on their own, so use a combo like Ctrl-T or a mouse button. If the key is already used, it tells you what for and only replaces it if you press it again.

**Override:** hold **Alt** while pressing an ability and training wheels let that press through (`/ae twkey ctrl|shift|none` to change it). There's also a "hold to override" bind in the game's Key Bindings menu under **AutoEngage**.

It reads the threat data **TWThreat** gets from the server, so it needs TWThreat installed and only works in a group against elites and bosses. It never triggers when you're the tank. `/ae threat` shows what it sees.

## Commands
| Command | What it does |
|---|---|
| `/ae` | Open or close the window |
| `/ae on` / `/ae off` | Turn AutoEngage on or off |
| `/ae list` | Show which abilities are ticked |
| `/ae toggle NAME` | Tick or untick one ability, e.g. `/ae toggle Heroic Strike` |
| `/ae add NAME` | Add a spell that isn't in the list (exact spell name) |
| `/ae remove NAME` | Remove a spell you added |
| `/ae killorder` | Turn the kill order on or off |
| `/ae tw` | Turn training wheels on or off |
| `/ae twkey KEY` | Override key: alt, ctrl, shift or none |
| `/ae fixmargin N` | How close to pulling training wheels kick in (default 5%) |
| `/ae resume N` | How much further threat must drop before they let go (default 10%) |
| `/ae threat` | Show your current threat as training wheels see it |
| `/ae marker` | Turn the target marker on or off |
| `/ae style NAME` | Marker style: arrow or chevrons |
| `/ae markall` | Mark every target, not just the ones AutoEngage picks |
| `/ae marktime N` | How many seconds the marker shows after AutoEngage picks a target (default 5) |
| `/ae markcolor R G B` | In-range marker color, 0 to 1 each (default cyan `0.25 0.9 1`) |
| `/ae markfarcolor R G B` | Out-of-range marker color (default red `1 0.25 0.2`) |
| `/ae markrange` | Turn the out-of-range color on or off |

## Class lists
- **Warrior:** Heroic Strike, Cleave, Rend, Hamstring, Thunder Clap, Overpower, Revenge, Sunder Armor, Mortal Strike, Bloodthirst, Whirlwind, Execute, Slam, Shield Bash, Shield Slam, Pummel, Disarm, Mocking Blow, Concussion Blow, Charge, Intercept
- **Rogue:** Sinister Strike, Backstab, Eviscerate, Gouge, Kick, Hemorrhage, Ghostly Strike, Riposte, Kidney Shot, Expose Armor, Rupture, Garrote, Ambush, Cheap Shot
- **Druid:** Maul, Swipe, Claw, Rake, Shred, Ferocious Bite, Rip, Bash, Ravage, Pounce, Feral Charge, Savage Bite
- **Paladin:** Crusader Strike, Holy Strike, Judgement
- **Hunter:** Raptor Strike, Mongoose Bite, Wing Clip, Counterattack
- **Shaman:** Stormstrike

Missing a custom spell? Add it with `/ae add NAME`, or open an issue.

## Notes
- UnitXP's closest enemy can be any mob near you, not only ones already fighting you, so in a crowded area it can pull something extra.
- A macro that only uses `/run CastSpellByName(...)` isn't recognized. Use `/cast`.

## About the code

I'm not a coder. This was made with the help of AI, and I just knew what I wanted it to do.

You don't need to credit me or reference me. Take the code and do whatever you want with it. Use it, change it, make it better, put it in your own addon. I really don't care.

Save the credit for the real coders who actually know what they're doing.
