# Danger areas: to do

Area drawing goes through `Plugins/Areas.lua` and the DucielPerf DLL
(`DP_*` functions). Without the DLL nothing is drawn and nothing errors.

Radii come from the client's Spell.dbc (patch-O.mpq), using the 1.12 SpellRadius
indexes: 8 = 5 yd, 9 = 20, 10 = 30, 11 = 45, 12 = 100, 13 = 10, 14 = 8, 15 = 3,
18 = 15, 19 = 18, 20 = 25, 21 = 35, 29 = 6. Checked against the wiki: Living Bomb
explosion 18, Rain of Fire 10, Molten Ground 5.

How to add one:
- **Ground area** (spell effect 27, a server-side area): one line in
  `groundSpells` in `Plugins/Areas.lua`, with the zone. Size and position come
  from the server.
- **On a unit**: in the module, `self:DrawArea(key, who, spec, duration)` where
  the mechanic is detected, `self:RemoveArea(key)` when it ends, and a
  `drawareas` toggle in `toggleoptions`.

## Done (first pass, check in game)

| Raid | Spell | ID | How | Size |
|---|---|---|---|---|
| MC | Living Bomb (Geddon) | 20475 | circle on the bomb until it fades | 18 yd (Explosion 20476) |
| MC | Inferno (Geddon) | 19695 | circle on Geddon while Inferno is up | 20 yd (damage 19698) |
| MC | Fire Nova (Incindis) | 42037 | circle on Incindis during the 4.5 s cast (SuperWoW), else 5.5 s after Quaking Stomp | 15 yd |
| BWL | Rain of Fire (Blackwing Warlock) | 19717 | ground area | server (10 yd) |

To check in game: sizes match the real hits, shapes follow the unit, nothing is
left behind after a wipe, a kill or `/reload`, and the frame rate holds with
several ground areas at once.

## Remaining patch-O spells (other raids)

### Ground areas (one line each in `groundSpells`)

| Raid | Spell | ID | Module |
|---|---|---|---|
| Naxx | Rain of Fire (Faerlina) | 28794 | Faerlina |
| Naxx | Chill (Sapphiron blizzard) | 28547 | Sapphiron |
| AQ40 | Toxin (Viscidus) | 25989 | Viscidus |
| AQ40 / other | Blizzard | 26607, 51180, 57657 | Twins, Sapphiron, Azuregos, Ostarius |
| TMH | Rain of Destruction | 41372 | Selenaxx |
| Kara Upper | Ignite Rock | 51298 | Rupturan |
| ? | Ignite Earth | 52040 | not tracked |
| ? | Volley of Arrows | 49047 | not tracked |

### On a unit (module code)

| Raid | Spell | ID | patch-O model | Module |
|---|---|---|---|---|
| AQ40 | Explode Bug | 804 | 10 yd X | Twins |
| AQ20 / AQ40 | Explode (Anubisath) | 25698 | 4 yd flame | Guardians, Defenders |
| AQ40 | Quake (dirt mounds) | 26093 | 8 yd | Ouro |
| TMH | Seed of Corruption | 33046 | 15 yd | Karrsh |
| TMH | Dream Fever | 34772 | 12 yd | Kronn |
| TMH | Withered Defiling | 52796 | 12 yd jagged green | Timbermaw trash |
| Kara Upper | Mark of the Highlord | 51166 | 18 yd | Kruul |
| Kara Upper | Overflowing Hatred | 51203 | 10 yd flame | Sanv Tas'dal |
| Kara Upper | Guided Ley-Beam | 52011 | 35 yd | Incantagos |
| Kara Upper | Corruption of Medivh | 52674 | 15 yd | Echo of Medivh |
| Kara Upper | Overflowing Arcana | 57646 | 10 yd | Kara trash |
| ? | Flames of Purgation | 36825 | 10 yd flame | not tracked |

patch-O model names give a width, not a radius (Living Bomb's model is 35 yd
wide for an 18-yd explosion): take the radius from the spell data instead.

## MC/BWL mechanics not drawn by patch-O

Decided and implemented 2026-11-21. Breath cones (Shadow Flame, Wing Buffet, Flame Breath) are drawn by the Areas plugin from SuperWoW cast events, not by the boss modules. Sizes from Spell.dbc, checked against positions in the
Chronicle logs (`UNIT_STATE` carries x, y, z) where enough samples exist.

### Done (second pass, check in game)

| Raid | Mechanic | ID | When / shape | Size | Evidence |
|---|---|---|---|---|---|
| MC | Molten Ground (after Living Bomb) | 44060 | ground area, one line in `groundSpells` | 5 yd (server) | wiki + Spell.dbc |
| MC | Arcane Explosion (Shazzrah) | 19712 | circle on Shazzrah for the whole fight (instant, no cast to catch); follows him through Blink | 20 yd | hits stop at ~20 yd in the logs |
| MC | Wrath of Ragnaros | 20566 | circle on Ragnaros from "Knockback Soon - Melee Out!" until "Knockback - Melee In!" | 25 yd | hits reach 25 yd in the logs |
| BWL | Alchemist's Fire explosion | 36736 | circle on the afflicted player for the 8 s debuff, moves with the fire when it jumps | 6 yd | Spell.dbc only (no position samples) |
| BWL | Burning Adrenaline explosion (Vael) | 23620 debuff, 23478 explosion | circle on the player for the 20 s debuff | 10 yd | Spell.dbc 10 yd; hits measured up to ~9.5 yd |
| BWL | Flame Breath (Vael) | 23461 | 120° frontal cone on Vael during the cast | 45 yd | angle assumed same as Shadow Flame |
| BWL | Shadow Flame (Ebonroc, Flamegor, Firemaw, Nefarian) | 22539 | 120° frontal cone on the boss during the 2 s cast | 45 yd | hits up to 60-70° off facing, misses from 90°: ±60° |
| BWL | Wing Buffet (Ebonroc, Firemaw, Flamegor) | 23339 | 120° frontal cone during the 1 s cast | 20 yd | angle assumed same as Shadow Flame |
| BWL | Blast Wave (Broodlord) | 23331 | circle on Broodlord when cast | 20 yd | Spell.dbc |

Cones: the DLL's `shape = "cone"` with `angle = 120` and `turn = true`
(DP_AttachModel's turn flag) already covers these, no DLL change needed.
Vael's breath on this server is 23461, not the 18435 of the original game.

### Dropped

| Mechanic | Why |
|---|---|
| Hand of Ragnaros (Sulfuron, 19780) | not important enough |
| Panic (Magmadar, 19408) | 45 yd: too large to help |
| Earthquake (Golemagg, 19798) | cast once per kill, at 0-4% health, 0.1-3 s before he dies |
| War Stomp (Razorgore, 24375) | not wanted |
| Shadowflame Jet zones (Firemaw) | already shown in game |
| Bellowing Roar (Nefarian, 22686) | 35 yd: too large to help |
| Chromaggus's breaths | whole room (100 yd) |

## Black Morass (test run before raids)

Done 2026-11-21. Each one exercises a path the MC/BWL code uses.

| Mechanic | ID | What is drawn | Size | Same path as |
|---|---|---|---|---|
| Death & Decay (Echo of the Lich King, Epochronos fight) | 11433 | ground area | 8 yd (server) | Rain of Fire, Molten Ground |
| Sand Breath (Time-Lord Epochronos) | 20717 | 120° cone during the 2 s cast | 20 yd | Shadow Flame, Wing Buffet, Flame Breath |
| Blinding Sand (Drifting Avatar of Sand) | 57104 | circle on the boss during the 2.5 s cast | 10 yd (hits up to ~10.8) | cast watcher, circle |
| Whirlwind (Temporal Dust trash) | 17207 | circle on the mob for 2 s after the instant cast (one hit, 15576, when the buff ends) | 8 yd (hits up to ~8) | cast watcher, instant |
| Whirlwind (Infinite Rift-Lord) | 24236 | circle on the Rift-Lord for 3.1 s after the instant cast (hit 15589 comes 2.1-3.0 s later) | 8 yd (hits up to ~7) | cast watcher, instant |
| Cowering Roar (Antnormi) | 16096 | circle on Antnormi from the "bellowing roar" emote until the fear | 10 yd (fears up to ~9.8) | Inferno, Wrath of Ragnaros |
| Entangling Roots (Mossheart) | 20699 | circle on Mossheart from 3 s before the roots are due until the yell | 25 yd | Broodlord's Blast Wave |

Not drawn: Contagion of Rot (Rotmaw) spreads to nearby players but its range is
not in the spell data.

## Onyxia's Lair

patch-O draws one thing here: Rain of Fire (19717) from the Onyxian Hatchers
(~75 casts per run). Done 2026-11-21: same ground-area line as BWL, now also
watched in Onyxia's Lair.

### Done 2026-11-21 (check in game)

| Mechanic | ID | Drawn | Size | Evidence |
|---|---|---|---|---|
| Flame Breath (Onyxia) | 18435 | 120° cone during the 2 s cast | 45 yd | angle taken from Shadow Flame (same targeting); Onyxia's logs have too few samples |
| Wing Buffet (Onyxia) | 18500 | 120° cone during the 1 s cast | 20 yd | same |
| Fireball (Onyxia, phase 2) | 18392 | circle on her target during the 3 s cast | 8 yd | Spell.dbc |
| Heated Ground (Deep Breath) | 22191-22202 | ground areas | server | all 12 placed along her flight line when she starts |
| Deep Breath band | - | 40 yd wide band along the line through the Heated Ground areas, 4 s | ±20 yd | hits up to ~20 yd either side of her path; sweep 2.6-3.1 s |
| Deep Breath prediction | - | faint band from the spot she hovers at (phase 2) along that spot's breath line, redrawn when she moves; removed while the real band is up | ±20 yd | 8 hover spots, each always breathed the same line (37 breaths in the Nov 1-Dec 3 logs; the 8th, at (-65.8, -213.8), was first inferred 10 yd off). Needs DP_UnitWorldPosition and someone targeting her |
| Fire Nova (Onyxian Warder) | 20203 | circle from 12.8 s after a Warder's nova until its next one | 20 yd | recast every 14.0-15.9 s; hits stop at 20 yd (2,700 samples). First nova not drawn |

The Deep Breath band shows when she starts the sweep (the Heated Ground
appears then), so warning time depends on where you stand along the path. If
the "takes in a deep breath" emote comes earlier, a pre-warning would need the
direction before she moves.

### Still to do

| Mechanic | ID | Needs |
|---|---|---|
| ~~Tail Sweep~~ | 15847 | done: 90° cone behind Onyxia (phases 1 and 3) and Vaelastrasz, 30 yd; hits up to 40-45° off straight behind, none past 50 (DLL `rotation`) |
| Quaking Stomp (Axelus) | 36883 | a timer from the logs, like the Warders' Fire Nova |

Dropped: Eruption (Lava Fissures) - not wanted. Skipped: Bellowing Roar
(18431, whole room), Flaming Cleave and Mini Flame Breath (trash, instant, melee range).

## Future candidates (pass over all modules, 2026-11-21)

Spells the boss modules react to, looked up in Spell.dbc for an area (ground
area, cone, circle around the caster, explosion on a player). Not planned yet:
pick from here later. Already-done mechanics and the patch-O list above are left out.

### Checked against Chronicle logs (real spell ids and casters)

| Zone | Caster | Mechanic | ID | Cast | Shape / size | How |
|---|---|---|---|---|---|---|
| UBRS | Onyxian Whelp, Rage Talon Flamescale | Mini Flame Breath, Fireball Volley | 52992, 15285 | instant | small cone / 20 yd | probably not worth it |

### Not checked (no logs for these zones; matched by spell name only)

Ids may be wrong where several spells share the name: confirm from a log before
implementing.

| Zone | Module | Mechanic | Likely shape |
|---|---|---|---|
| Naxxramas | Anub'Rekhan | Locust Swarm (28786) | 30 yd around him |
| Naxxramas | Anub'Rekhan | Impale (26025, 28783) | line to a target |
| Naxxramas | Sapphiron | Tail Sweep (15847) | cone behind, like Onyxia's (KeepArea) |
| Naxxramas | Grobbulus | Mutating Injection / poison clouds | circle on the player; ground areas |
| Naxxramas | Heigan | eruption zones | floor sections, needs positions |
| Naxxramas | Kel'Thuzad | Shadow Fissure, Frost Blast | ground area; circle on players |
| Naxxramas | Four Horsemen | Meteor (28884), Holy Wrath | split circle on the target; chain |
| AQ40 | Ouro | Sweep (26103) 30 yd around, Sand Blast (cone) | circle; cone |
| AQ40 | Battleguard Sartura | Whirlwind (26686) | 10 yd around her |
| AQ40 | Anubisath Defender | Meteor, Shadow Storm, Thunderclap | circles around the caster |
| AQ40 | Anubisath Warder | Dust Cloud, Fear, Silence | circles around the caster |
| AQ20 | Buru | egg Explosion | circle on each egg |
| TMH | Peroth'arn | Whirlwind (26686), Dirk of the Beast (ground) | circle; ground list |
| TMH | Timbermaw trash | Ursol's Command, Roar of the Ursa | circles |
| UBRS | Rend Blackhand | Whirlwind; Freeze (cone) | circle; cone |
| UBRS | General Drakkisath | Flamestrike; Conflagration | ground; circle on player |
| World | Azuregos | Manastorm (21097) | ground area |

Left out on purpose: whole-room spells (Bellowing Roar, Panic, Fear 45 yd...),
buffs and shouts, pets' auras, and the "Conflagration" proc (52984) seen on
almost every mob.

## BWL additions (2026-11-21, from raid feedback)

| Mechanic | ID | Drawn | Size | Evidence |
|---|---|---|---|---|
| Flamestrike cast (Death Talon Hatcher, Blackwing Spellbinder) | 22275 | fixed circle where the caster's target stands at cast start, for the 2 s cast | 5 yd | hits within ~5 yd of that spot |
| Flamestrike fire | 22275 | ground area | server (5 yd) | ticks every 2 s for 8 s |
| War Stomp (Death Talon Wyrmguard) | 24375 | circle from 7.5 s after a stomp until the next | 15 yd | recast every 8-14 s; hits up to ~15 yd |
| Brood Power: Bronze (on the tank) | 22291, spin 22311 | circle on the tank, refreshed by each spin hit | 10 yd | spins every 1 s for ~4.5-5 s; hits stop at 10 yd |
| Acid Bomb (Ezzel) | 30195 | ground area | server (10 yd) | two at a time, ticks every 1 s for ~5 s |
| Earthquake (Ezzel) | 37099 | ground area | server (10 yd) | Spell.dbc |

### Waiting on the DLL

| Mechanic | ID | Needs |
|---|---|---|
| ~~Bomb (Blackwing Technician)~~ | 22334 | done: thrown at where the Technician's target stood at cast start (as players handle it: a kiter keeps moving); fixed 5 yd circle there for the 1.5 s cast + 2.2 s flight. Reads its target with DucielPerf DP_UnitTarget when available, else needs someone to target or mouse over the Technician |

Not drawn: Growing Flames (22442), the Death Talon Hatcher's own aura hitting
everyone within 15 yd every 2 s; could be a permanent circle on each Hatcher if wanted.

## ZG and Karazhan (K10) review (2026-11-21)

patch-O.mpq has no danger-zone decal for either raid: everything below would be
new. Data: 19 ZG and 4 K10 Chronicle logs (the "Tower of Karazhan" logs are the
10-player halls: Moroes, Grizikil, Araxxna; no Kruul or Ley-Beam), ranked by how
many players each NPC spell hit, then Spell.dbc for the shape. Sizes in yards
from the SpellRadius index; "measured" means hit distances checked in the logs.

### Ground areas: done 2026-11-21, check in game (`groundSpells`)

| Zone | Caster | Spell | ID | Size |
|---|---|---|---|---|
| ZG | High Priest Venoxis | Poison Cloud | 23861 | 8 |
| ZG | Son of Hakkar (on death) | Poisonous Blood | 24320 | 8 |
| ZG | Hakkari Shadow Hunter (trash) | Volley | 22908 | 8 |
| ZG | Voodoo Slave (trash) | Rain of Fire | 24669 | 8 |
| ZG | Mad Servant (Hazza'rah, Edge of Madness) | Flamestrike (fire after the hit) | 24612 | 5 |
| K10 | Grizikil | Grellkin Rain of Fire | 57093 | 20 |
| K10 | Grellkin Primalist (trash) | Lightning Storm | 57088 | 8 |

### Cast watcher: done 2026-11-21 except Brood Venom Volley, check in game

| Zone | Caster | Spell | ID | Cast | Shape | Notes |
|---|---|---|---|---|---|---|
| ZG | Razzashi Adder (trash) | Venom Spit | 24011 | 2 s | 30 yd cone | removed 2026-11-24 after a ZG run (in the way more than it helped) |
| ZG | Gurubashi Bat Rider (trash) | Unstable Concoction | 24024 | 3 s | 10 yd | measured: lands where the rider was when the cast **started** (0-10 yd from there, 13-34 yd from where it is at the end), so `DrawAt` the caster's start position, like the Technician bombs. 210 casts, 58 finish |
| ZG | Gahz'ranka | Frost Breath | 16099 | 2 s | 20 yd cone | |
| ZG | Mad Servant | Flamestrike | 24612 | 2 s | 5 yd at the target | like the BWL Hatcher (`atCasterTarget`) |
| K10 | Lord Blackwald II, Dark Rider Champion | Reaver Storm | 57066 | 1.5 s | 8 yd around the caster | |
| K10 | Brood Queen Araxxna, Skitterweb Venomfang | Brood Venom Volley | 57063 | 1.5 s | 35 yd around | nearly the whole fight area: a faint circle at most |

### Instant, around the mob: only with a timer, or always shown

| Zone | Caster | Spell | ID | Shape | Notes |
|---|---|---|---|---|---|
| K10 | Clawlord Howlfang | Terrifying Presence | 57083 | 10 yd around | **done 2026-11-21**: pulsed every second; 99% of debuffed players within 10 yd. Drawn for the whole fight by the module |
| K10 | Shadowbane Ragefang (trash) | Claw Flurry | 57081 | 8 yd cone in front | measured (hits stop at 7). The most player hits in K10 (1966). Instant: a cone kept on each Ragefang (KeepArea), needs cones that turn (DLL followFacing) |
| ZG | Gurubashi Blood Drinker (trash) | Blood Leech | 24437 | 20 yd around | measured (hits stop at 19-20); 2120 hits. Kept circle while it is in combat |
| ZG | Bloodlord Mandokir | Whirlwind | 15589 | 8 yd around | the module already times it: draw in its window |
| ZG | Gurubashi Headhunter (trash) | Whirling Trip | 24048 | 10 yd around | |
| ZG | Gurubashi Berserker | Thunderclap | 15588 | 10 yd around | the module already times it |
| ZG | Mad Voidwalker | Shadow Shock | 24616 | 15 yd around | Edge of Madness |
| ZG | High Priest Venoxis | Holy Nova | 23858 | 15 yd around | the module already times it |
| ZG | High Priestess Jeklik | Sonic Burst | 23918 | 30 yd around | |
| ZG | Gahz'ranka | Gahz'ranka Slam | 24326 | 30 yd (Spell.dbc) | the module already times it |
| K10 | Moroes | Smoke Bomb | 57096 | 15 yd at a spot | the spot is not in the logs: check in game where it lands |
| K10 | Phantom Servant | Phantom Scream | 57062 | 15 yd around | the module already times it |
| K10 | Shadowbane Alpha (trash) | Shadowbane Roar | 57079 | 20 yd around | fear |
| K10 | Shattercage Magiskull (trash) | Arcane Explosion | 25679 | 10 yd around | |

### On a player

| Zone | Spell | ID | Shape |
|---|---|---|---|
| ZG | Corrupted Blood (Hakkar) | 24328 | 10 yd around each afflicted player (it spreads to anyone that close) |

### Not worth drawing

Poison Bolt Volley (Mar'li, 30 yd), Shadow Bolt Volley (Hakkari Shadowcaster,
30 yd) and Force Punch (Thekal, 45 yd) cover the whole fight area; Axe Flurry
(Gurubashi Axe Thrower, 5 yd) and Gouge (Renataki, Zath, 8 yd) are melee range;
Grizikil's Flamewave (57092, 10 yd) is the hit of a moving wave with no spell
area or cast to place it (watch it in game first).

## World bosses (2026-11-22)

No combat log of these fights: ids and sizes from Spell.dbc only. Check with a
first Chronicle log of each kill.

Done: dragons' Tail Sweep (kept cone), Emeriss Volatile Infection (10 yd on the
player), Taerar Poison Cloud (24840, ground), Azuregos Frost Breath (21099, cast
cone) and Manastorm (21097, ground), Kazzak's Mark (15 yd on the player),
Ostarius Blizzard (51180, 57657, ground).

To check or add with a log:
| Boss | Mechanic | Why not yet |
|---|---|---|
| Ostarius | Rain of Fire, Earthquake, Conflagration, Sonic Burst | several spells share each name: the ids he casts are unknown |
| Emeriss | Putrid Mushroom spore clouds (Spore Cloud 24871, 10 yd) | mushrooms are mobs: a circle on each, needs their name |
| Emerald Dragons | Noxious Breath (24818, instant cone) | instant: only with its timer |
| Azuregos | Arcane Vacuum (21147, 30 yd around) | instant: only with its timer |
| Nerubian Overseer | Web Spray, Poison Cloud | ids unknown |
| Taerar | Arcane Blast (22940, 10 yd around) | instant: only with its timer |

## Blackwing Lair notes (2026-11-23)

- Vaelastrasz: his Flame Breath cone (23461) did not show in a raid while the other
  cones did. In the logs 62 casts start but only 28 finish (SuperWoW START then
  FAIL removes the cone at once). Check in game before changing anything.
- Suppression Room traps: done (DucielPerf 0.9.59 DP_ScanGameObjects; armed =
  state 1 per the server script go_engin_suppression, 15 yd). Check in game that
  a rogue's disarm turns the circle off (`/dperf go watch suppression device`).
- Firemaw floor zones: World Markers placed, shown through walls during the fight
  (SetWorldMarkersOnTop, DucielPerf 0.9.59).
