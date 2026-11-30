# pfUI-Clique

A pfUI module that binds **left click**, **right click**, **middle click**, **mouse wheel up** and **mouse wheel down** on every pfUI unit frame (player, target, party, raid, pet, focus, ...) to a spell from your spellbook, optionally behind a modifier key. The spell is cast on the unit of the frame under the cursor.

## Install

Put the `pfUI-Clique` folder in `Interface\AddOns`. Requires pfUI (ClassicAPI build).

## Usage

pfUI settings → **Thirdparty → Click Spells**. Each binding has:

- **Spell**: the spell name. Type it in (e.g. `Flash Heal(Rank 3)` for a specific rank), or press **Choose Spell** to open a searchable list of your spellbook (type to filter, mouse wheel to scroll, Enter picks the first match).
- **Modifier**: None, Shift, Alt or Ctrl. With a modifier, the spell only casts while it is held, and the plain click keeps pfUI's default (left targets, right opens the menu). A wheel binding with a modifier leaves camera zoom alone until the modifier is held.
- **Clear**: removes the spell.

Chat: `/clickspells` (or `/pfcs`)

- `/clickspells` lists the bindings
- `/clickspells left Flash Heal(Rank 3)` sets a spell
- `/clickspells left shift` sets a modifier (`shift`, `alt`, `ctrl`, `none`)
- `/clickspells wheelup clear` removes a spell

Keys: `left`, `right`, `middle`, `wheelup`, `wheeldown`. Bindings are saved per character.

## Notes

- An unbound button keeps pfUI's behaviour. Where a binding uses the same button and modifier as pfUI's own Click Casting page, this module's binding wins.
- Unit frames take the mouse wheel only while a wheel spell can fire, so camera zoom over frames works otherwise.
- With the Clique addon loaded, clicks are left to Clique and only the wheel is bound.
