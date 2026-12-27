# ShaguTweaks Extras ClassicAPI: what moved where

Since version 3.7 the modules of Dusk's [ShaguTweaks Extras ClassicAPI](https://octowow.st/git/Dusk/ShaguTweaks-Extras-ClassicAPI) are part of this addon, so you no longer need to install it. This page lists where every module went, what was left out and why.

Copied from Extras commit `8e14bb4` (2026-09-18). Credits and licenses are in `THIRD_PARTY_NOTICES.md`.

> **Replacing VCB (3.13):** its main features are now built in as **Player Auras**. To keep your consolidated and banned buff lists, icons per row and sweep setting, log in once on each character with both addons enabled, then disable VCB and `/reload`. Player Auras stays off while VCB is enabled.

> **Replacing TargetFrameBuff (3.12):** its features are now built in as **Target Auras**. To keep your settings, log in once on each character with both addons enabled, then disable TargetFrameBuff and `/reload`. Target Auras stays off while TargetFrameBuff is enabled.

> **Upgrading to 3.11.5 or newer:** ClassicAPI **1.25.3 or newer** is now required. Update the ClassicAPI DLL *before* installing this version, then fully restart the client (a `/reload` does not load a new DLL). With an older ClassicAPI, ShaguTweaks prints a chat message and stays off.

> **Upgrading to 3.7+:** the modules of the separate *ShaguTweaks Extras ClassicAPI* addon are now built into ShaguTweaks. **Disable or delete `ShaguTweaks-extras`** after updating, otherwise its older copies replace the built-in ones. Your on/off settings carry over. Raid Frames, Bag Item Click, Bag Search Bar and Auction Alt-Buy were not merged. See [where the modules went](#where-the-modules-went), [what was left out and why](#left-out-and-why) and [what was removed later](#removed-later).

## What to do when updating

From 3.8.6, Cooldown Numbers uses ClassicAPI's native countdown text when
`countdownForCooldowns` is enabled. It preserves ShaguTweaks' colors, rounding
and duration threshold. The addon leaves that global CVar unchanged; when it is
off, or the required native APIs are unavailable, the existing Lua renderer
continues to work. Legacy Model indicators retain their sweep and use a native
child for numbers when supported.

For custom-module authors: 3.8.6 removes unused `ShaguTweaks.L` data sections
`bagtypes`, `itemtypes`, `hunterpaging`, `critters`, `dyndebuffs`, `judgements`,
`interrupts`, `resurrections`, `spells`, `debuffs` and `totems`. The `class` and
`customcast` sections remain. Custom modules using the removed tables must
supply their own data or use client APIs.

1. Install this addon (3.7 or newer).
2. Disable or delete the `ShaguTweaks-extras` folder in `Interface\AddOns`. While it stays enabled, its older copies replace the built-in ones, and a message in chat reminds you at login.
3. Your on/off choices carry over, because the modules kept their names.

### Macro Tweaks in 3.9.3

ShaguTweaks no longer registers `/equip`, `/use`, `/startattack`, or
`/stopattack`. Keep your existing macro text if you already use the brues-code
fork, which supplies all four commands and its extended macro conditions. If
you use ClassicAPI alone, use a current build that provides the commands. [SuperCleveRoidMacros](https://github.com/brues-code/SuperCleveRoidMacros) · [Command reference](https://github.com/brues-code/SuperCleveRoidMacros/wiki/Slash-Commands) · [ClassicAPI](https://github.com/brues-code/ClassicAPI)

The **Macro Tweaks** checkbox still filters macro-fired commands from Up Arrow
history and supplies typed `/focus` and `/clearfocus` aliases when they are
missing. SuperCleveRoidMacros supports `[@focus]` and relies on ClassicAPI for
setting and clearing the focus. [SuperCleveRoidMacros focus notes](https://github.com/brues-code/SuperCleveRoidMacros/blob/c65e7fd91dfb348473b38d00282a586fd375fbef/docs/CLASSICAPI-TODO.md)

## Where the modules went

Open the settings with **Esc → ShaguTweaks**.

| Module | Now in category |
|---|---|
| Dragonflight Gryphons | Action Bar |
| Floating Actionbar | Action Bar |
| Hide Macro Text | Action Bar |
| Mouseover Right, Mouseover Right 2 | Action Bar |
| Reagent Counter | Action Bar |
| Center Vertical Actionbar | Action Bar |
| Show Bags, Show Micro Menu | Action Bar |
| Center Text Input Box | Chat & Social |
| Block NPC Spam | Chat & Social |
| Enable Text Shadow | Chat & Social |
| Chat Timestamps | Chat & Social |
| World Chat Hider | Chat & Social |
| Loot Quality | Loot & Items |
| Macro Icons, Macro Tweaks | **Macro** (new category) |
| Buy Em All | **Merchant** (new category) |
| Minimap Framerate & Latency | Minimap & World Map |
| World Map Reveal | Minimap & World Map |
| Cursor Tooltip, Hide Tooltip in Combat, Metric Range | Tooltip |
| Unit Frame Abbreviated Names | Unit Frames |

The textures these modules use (the gryphons and the XP bar) moved to this addon's `img` folder.

## Left out, and why

| Module | Reason |
|---|---|
| **Raid Frames**, with all its options (Show Aggro Indicators, Show Combat Feedback, Use Compact Layout, Show Dispel Indicators, Show Group Headers, Show Healing Predictions, Hide Party Frames, Use As Party Frames) | Not wanted in this fork. I use Puppeteer for Raid/Party/Focus frames. |
| **Bag Item Click** and **Bag Search Bar** | [Bagshui](https://octowow.st/git/OEVG/Bagshui) already has a search box and sends items to trade, the auction house and mail on right-click. |
| **Auction Alt-Buy** | [aux](https://octowow.st/git/Dusk/aux-addon-ClassicAPI) already buys out or cancels with Alt+click on a row. |

## Removed later

| Module | Version | Reason |
|---|---|---|
| **Key-Down Casting** and **Alt Self-Cast** | 3.7.1 | ClassicAPI now has the game's own `ActionButtonUseKeyDown` setting. Type `/console ActionButtonUseKeyDown 1` once instead. Details in the [changelog](../CHANGELOG.md). |
| **Debuff Timer** | 3.8 | Use **Target Auras** (3.12 and newer), which shows target buff and debuff countdowns. |
| **Auto Dismount** | 3.8.1 | ClassicAPI provides Auto Dismount, Auto Stand and Auto Cancel Form. |
| **AoE Loot** | 3.8.6 | ClassicAPI has its own **AoE Loot** key, so no extra addon is needed. Bind it in the game's Key Bindings menu, or in ClassicAPI's AddOn Options under **Bags and Items**. Each press loots every corpse in range that you can loot; it does not run by itself or work while mounted. The old ShaguTweaks setting is retired automatically. |
| **Nameplate Castbar**, **Nameplate Scale** and **Nameplate Class Colors** | 3.8 | Enabling these together with another nameplate addon can cause conflicts because both addons modify the same nameplates. Use one dedicated nameplate addon instead; alternatives are listed below. |

### Nameplate alternatives

Choose one to handle your nameplates:

- [BlizzNameplatesPlus](https://github.com/Wurmschwanz/BlizzNameplatesPlus) for a similar Blizzard-like appearance.
- [UnitPlates](https://github.com/Redbu11dev/UnitPlates) for more detailed nameplates.
- [ShaguPlates](https://github.com/Dinkleberrrg/ShaguPlates) for extensive customization.


## Chat colors in 3.11.3

ClassicAPI's **Social > Show Class Color** settings now control sender-name colors by chat type. ShaguTweaks' **Social Colors** styles Who, Guild, Friends, and player links in the message body. If sender names lose their class colors after upgrading, enable the desired chat types in ClassicAPI.

Enable **Name Suggestions** under ShaguTweaks' **Chat & Social** to show ClassicAPI's suggestions in the chat input. Type part of a name after a supported slash command such as `/w` or `/invite`, then click a suggestion to fill it in. ClassicAPI's **Name Suggestions** settings control ranking, matching when editing inside a name, and command filtering.
