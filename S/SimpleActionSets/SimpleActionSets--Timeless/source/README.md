# SimpleActionSets

SimpleActionSets saves and restores action bar profiles in World of Warcraft 1.12.1. Switch layouts manually or link them to Brainwasher specializations, with optional macro and key binding restoration.

![screenshot](ss.png?raw=true "screenshot")

## Installation

Place the addon folder in `World of Warcraft/Interface/AddOns/`. If you downloaded a ZIP, rename the extracted folder to `SimpleActionSets`.

## Quick start

1. Arrange your action bars in WoW.
2. Open `/sas` and go to **Action Sets**.
3. Click **Load Live Actions**, then **Save Set As**, and enter a profile name.
4. To switch layouts, select a saved profile and click **Apply Set**.

You can also switch profiles from the minimap menu or with `/sas swap <profile>`.

## Features

- **Action bar profiles** save up to 120 action slots. Rearrange or copy actions in the editor, choose which bars to apply, and control how empty bars and slots are handled.
- **Quick switching** uses the editor, minimap menu, slash command, or the **Previous action set** and **Next action set** key bindings.
- **Brainwasher integration** links action bar profiles to specialization slots and restores the matching layout once the active talent build is confirmed.
- **Autosave and login restore** save bar edits when SaS can identify the active profile. On login and UI reload, SaS waits for talents and spells before restoring the matching profile.
- **Macro support** stores the text, icon, and account or character scope of regular macros used in a profile, including macros that use SuperCleveRoidMacros conditionals. The addon can recreate missing regular macros when the client accepts the saved text.
- **Per-profile key bindings** can be saved and restored after the macros and action bars.
- **Import and export** let you share layouts with their saved macros and key bindings.

### Macros and key bindings

- **Recreate missing macros** is off by default. Enable it in **Options** to recreate a missing regular macro from its saved text. To add macro text to an older profile, save it again from the live bars. If a macro is unavailable or conflicts with an existing one, SaS keeps the current action in that slot and reports it in chat. Recreating macros beyond the standard client limit depends on the client accepting the full text through its macro API. This path still needs in-game verification.
- **SuperMacro references** can restore virtual macros that already exist in [SuperMacro](https://github.com/Monteo/SuperMacro).
- **Save and restore key bindings** is off by default. Enable it in **Options**, configure your keys in WoW, and close the game's Key Bindings window. Use **Load Live Actions** and **Save Set As** to capture the layout and keys. Restoration requires the same WoW binding scope used when saving, either account-wide or character-specific. If a required key is now assigned to a command outside the profile, SaS keeps your current bindings.

### Import and export

Select a saved profile in `/sas`, open **Import / Export**, and press **Ctrl+C** to copy the selected code. To import, paste the code, enter a new profile name, and click **Import**. Select the new profile and apply it when ready.

The code includes saved bars and any stored macro text and key bindings. Importing keeps your active bars, macros, keys, and existing profiles in place. Brainwasher talent links stay with the character.

### Keyboard shortcuts

In WoW’s **Key Bindings** menu, find **Simple Action Sets** and assign **Previous action set** or **Next action set**. The shortcuts cycle through profiles by name and wrap at the end. Brainwasher profiles are included when linked to the active talent build. The cycling shortcuts stay assigned when a profile restores its saved keys.

## Brainwasher setup

1. Activate a saved specialization with BrainwasherPro and arrange its action bars.
2. Open `/sas` → **Action Sets** → **Load Live Actions** → **Save Set As**.
3. Enter `Brainwasher1` for slot 1, `Brainwasher2` for slot 2, and so on through `Brainwasher4`. The chat message confirms the talent link.
4. Repeat for each slot you use, then switch specializations through BrainwasherPro to test the profiles.

Automatic switching requires the active talent build to change.

## Troubleshooting

**The Brainwasher saved my talents, but SaS kept the old profile.** SaS can confirm the save when the same dialog refreshes with a new or changed entry for that slot and the talent totals match. If the dialog closes first or the totals are unchanged, save the bars and link the slot through the editor as shown in **Brainwasher setup**.

**The bars did not switch with my specialization.** Check that the target slot is linked to its current talent build. SaS waits for the matching talents and spellbook to become available before applying the profile. You can also select and apply a saved profile through `/sas`.

## Compatibility

- **Client** · World of Warcraft Vanilla 1.12.1, with OctoWoW and Turtle WoW as project targets.
- **Language** · The interface and supported Brainwasher dialogs are in English.
- **Optional integrations** · Use [BrainwasherPro](https://github.com/thetimel3ss/BrainwasherPro) or [DialogUI](https://github.com/Jslquintero/DialogUI) for the Brainwasher dialog. [SuperCleveRoidMacros](https://github.com/brues-code/SuperCleveRoidMacros) is supported for macros stored in WoW's standard macro slots.

## Credits

- Original addon by [Brodrick (Kirov)](https://web.archive.org/web/20060619062720/http://ui.worldofwar.net:80/ui.php?id=1560).
- This version is based on [KarstenBade’s fork](https://github.com/KarstenBade/SimpleActionSets), which builds on [pepopo978’s fork](https://github.com/pepopo978/SimpleActionSets).
