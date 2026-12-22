# OctoFaDF

See your target's armor and which debuffs are on it. Made for the OctoWoW **Forever** client.

If you used **aDF** on the 1.12 client, this is the same idea.

## What it does
- Shows your target's **armor** and **resistances**
- Shows the debuffs **you** pick, each in its own spot
- Greyed out = not on the target. Lit up = it's on, with **stacks** and a **timer**
- Works in combat
- Can call it out when a debuff falls off

## Install
1. Download this and put the files in a folder named exactly `OctoFaDF`.
2. Put that folder in your Forever client's `Interface/AddOns` folder.
3. Restart the game all the way. A `/reload` won't find a new addon.

## How to use it
- **Move it:** hold Shift and drag
- **Options:** right-click it, or type `/adf`
- **Pick debuffs:** check the ones you want in the list. There are over 200, sorted by class, and you can search.
- **Change the order:** use the up and down buttons
- **Change the look:** size, icons per row, show or hide armor and resistances, lock it, or hide it when you have no target

## Good to know
- It only tracks debuffs that **players** put on a target. Not debuffs from mobs, and not debuffs on you.
- The Forever client hides debuff info from addons during combat. The icons and timers are still right, because the game draws those. The **"falls off" callouts are a best guess**, so they can be early, late or missed.
- Some of Octo's custom debuffs may be missing. If you find one, let me know its name.

## Credits
The idea and the look come from **aDF (Armor and Debuff Frame)**. The code here is new, because the Forever client works differently.

- [Atreyyo](https://github.com/Atreyyo/aDF): original aDF
- [Zebouski](https://github.com/Zebouski/aDF): Turtle WoW version, with code from [Goffauxs](https://github.com/goffauxs/aDF)
- [Autignem](https://github.com/Autignem/aDF): version 4 rewrite
- Debuff list built with data from [CMaNGOS classic-db](https://github.com/cmangos/classic-db)

I tested it and decided how it should work. Claude did the code.
