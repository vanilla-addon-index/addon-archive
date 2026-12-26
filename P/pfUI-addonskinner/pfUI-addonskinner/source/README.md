# pfUI Addon Skinner

Apply pfUI styling to supported World of Warcraft addons. This fork adds and updates skins for addons used on vanilla 1.12 with the [brues-code version of pfUI](https://github.com/brues-code/pfUI).

## Installation

1. Install and enable [pfUI](https://github.com/brues-code/pfUI).
2. Download a package from [Releases](https://github.com/thetimel3ss/pfUI-addonskinner/releases) or [download the current main branch](https://github.com/thetimel3ss/pfUI-addonskinner/archive/refs/heads/main.zip).
3. Extract the archive, rename the folder to `pfUI-addonskinner`, and move it into `Interface/AddOns`.
4. Restart or `/reload` WoW and enable **pfUI Addon Skinner** in the game's AddOns list.

## Usage

Skins are applied automatically when the corresponding addon is loaded. In pfUI's settings, open **Thirdparty → Addon Skinner**. Check **Disable Skin** next to an addon to turn off its skin, then use `/reload` to apply the change.

If a skin is missing or only partly applied, enable **Enable Chat Notifications** and use `/reload` to see whether the skinner reports a Lua error.

![Addon Skinner settings in pfUI, with chat notifications and per-addon skin toggles](settings.png)

## Skins added or updated in this fork

| Addon | Coverage |
| --- | --- |
| [Artisan](https://github.com/Otari98/Artisan) | Crafting window and category editor, including search, quantity controls, and scrollbars. Updated for Artisan 3.1.0. |
| [AtlasLoot](https://github.com/Otari98/AtlasLoot) | Item browser, search controls, and Atlas integration panel. Updated for AtlasLoot 4.2.3. |
| [AutoLFM](https://github.com/FSuhas/AutoLFM) | Main window, tabs, role controls, and settings, including the Default Panel selector. |
| [BigWigs](https://github.com/pepopo978/BigWigs) | Edit Layout windows, options menus and submenus, and Close Players. |
| [DoiteAuras](https://github.com/Player-Doite/DoiteAuras) | Main window, aura list, condition editor, import, export, and settings. Updated for DoiteAuras 1.8.7. |
| [LazyWeirdo](https://github.com/thetimel3ss/LazyWeirdo) | Configuration window, dropdown menus, and raid loot settings. |
| [LevelRange](https://legacy-wow.com/vanilla-addons/levelrange/) | Tooltip styling for LevelRange, [LevelRange-Turtle](https://github.com/Tenyar97/LevelRange-Turtle), and [LevelRange-Octo](https://github.com/thetimel3ss/LevelRange-Octo). |
| [Mik's Scrolling Battle Text](https://github.com/brues-code/Vanilla_MikScrollingBattleText) | Options window, profile selector, and auxiliary dialogs. |
| [RABuffs](https://github.com/thetimel3ss/Rabuffs) | Main panel, Configure window, and buff and bar detail panels. |
| [Rinse](https://github.com/Otari98/Rinse) | Settings window, including buttons, sliders, scrollbars, and checkboxes. |
| [StatCompare](https://github.com/thetimel3ss/StatCompare) | Comparison windows and the General and Advance configuration tabs. |
| [TrinketMenu](https://github.com/jrc13245/TrinketMenu) | Equipped slots, trinket swap list, and the Options, Queue, and Profiles panels. |

See [`pfUI-addonskinner.toc`](pfUI-addonskinner.toc) for the full list of bundled skins. Coverage can vary by addon version.

## Contributing

Use the [existing skins](skins/) as examples. Add your skin to `skins/`, register it in [`pfUI-addonskinner.toc`](pfUI-addonskinner.toc), and open a pull request. Include the addon version you tested and the windows or controls the skin covers.

## Credits

- [dein0s](https://gitlab.com/dein0s_wow_vanilla/pfUI-addonskinner)
- [RoadBlock](https://github.com/Road-block/)
- [jrc13245](https://github.com/jrc13245/pfUI-addonskinner)
