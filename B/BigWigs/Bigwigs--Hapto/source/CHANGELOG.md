# Patch notes

OctoWoW fork of BigWigs (from the prodigeomix/pepopo978 forks), hosted at
https://octowow.st/git/Hapto/Bigwigs. Newest first. "Not tested in game" means
the change was checked against combat logs but not yet seen in a raid.

## 2026-12-04

Not tested in game.
- Areas: the circle around a player who has a dangerous debuff went away with the
  mob that put it, while the debuff was still on them. When a module's fight ends
  (boss killed, trash mob dead, wipe, module turned off) every area it drew was
  removed, including those. Areas around a player now say which debuff they show
  (new `aura` field of the spec) and outlive the fight: they go when the debuff
  fades from that player (combat log), the player dies or goes out of sight, or
  their duration ends. Shapes on the mobs themselves (cones, novas, Tail Sweeps,
  followed mobs) still go with the fight. Done for Alchemist's Fire (BWL
  Alchemists), Living Bomb (Geddon), Conflagration (Razorgore), Burning Adrenaline
  (Vaelastrasz), Volatile Infection (Emeriss) and Mark of Kazzak. `/bwareasdebug`
  lists these areas (debuff, player, owner, time left, kept after the fight or
  not) and the last ones kept after a fight and how they went.
- Blackwing Alchemists: the first Alchemist of a pack to die ended the module
  ("Blackwing Alchemist dies." is the module's own name), which removed the fire
  circles and left the other Alchemists' fires without warnings until someone
  targeted one again. It now ends only when no living Alchemist is left around
  (DucielPerf's mob list, else the group's targets), like the other trash modules.
- Razorgore: his first Conflagration of phase 3 had no cone. The Areas plugin draws
  a recurring spell (`every`) only as a prediction made from the cast before it, so
  the first cast of each mob was never drawn unless a "first cast after the pull"
  window was given, and Razorgore's pull is minutes before he is free. The module
  now asks the Areas plugin (new `ExpectCast`) to draw the cone on him from phase 3
  until it comes, for up to 13 s (2.1-6.1 s after the 20th egg in the Chronicle
  logs, but 8.1 and 11.9 s in the two replay recordings: the first version drew it
  for 6.5 s only, gone before the cast in the replay). If Razorgore still shows
  friendly or can't be found when phase 3 starts, it is tried again every 0.25 s.
  `/bwareasdebug` tells whether it was drawn, and `/bwrazordebug` (new) when phase
  3 and his first Conflagration came.
- Razorgore: phase 3 also starts from the 20th Destroy Egg cast (SuperWoW), not only
  from the emote (0.2 s later in the recordings). Its "Conflagration
  CD" bar at phase 3 was a 5 s bar with a broken icon (a `Bar` given both ends of an
  interval): now a 2-12 s interval bar, skipped if the Conflagration already came. The
  first War Stomp bar of phase 3 is set 10 s after his first Conflagration (every
  kill in the logs).
- Areas, first casts after a pull, measured on the Chronicle logs: Death Talon
  Wyrmguard War Stomp (7.8-8.0 s, 94 pulls), Cone of Fire of Ancient Core Hounds
  (4-7 s) and Flameguards (11-14.3 s), Majordomo's Blast Wave (9.9-10.0 s). Their
  first one was never drawn before. New `firsts` field for spells cast by several mobs.
- Areas, first casts after a pull: Smoldaris' first Gout of Flame window ran to
  14 s, the logs have it up to 14.1 s: now 14.5. Lava Elementals' first Pyroclast
  Barrage is drawn from 4.5 s instead of 6 (most come 4.7-9.7 s after the pull).
- Areas, Emerald Dragons' Dream Fog clouds (and Garr's Firesworn): a mob followed by
  name (TrackMobAreas) kept no shape once its first one was lost. The mob was marked
  as drawn as soon as the draw was asked for, so a shape the DLL refused, a draw that
  waited for its unit longer than 30 s, or a shape dropped while the cloud was out of
  sight for a moment was never drawn again: the clouds, which wander off and come
  back, ended up with none. Every scan now draws again the shape of a followed mob
  that has none.
- Areas: Dream Fog clouds are summoned creatures (GUID 0xF140...) for which UnitExists
  is false, so their circle waited for a unit that "did not exist" until the draw ran
  out. Followed mobs (TrackMobAreas) are now attached by the GUID the DLL's creature
  scan gives, without that check (seen with /bwareasdebug on Emeriss, 2 clouds found,
  both "exists false").
- Areas: `/bwareasdebug` lists what the mob tracking sees around you (creature names the
  DLL gives, followed mobs, whether each has its shape), to find out why a cloud
  gets none.

- Onyxia, Deep Breath prediction: the faint band was missing when she hovers at
  the far-south spot. Its position was guessed (10 yd off the real one, past the
  5 yd match range); now taken from the Nov-Dec logs. Not tested in game.

## 2026-11-27

- Areas: cleave range circles are off by default (too much clutter). Turn them
  back on with "Draw cleave range" in the Areas plugin. A profile that already
  saved this option keeps its setting.

## 2026-11-25

Not tested in game.
- Garr: Eruption's range (15 yd) is drawn under each Firesworn once it is at 20%
  health or less, until it dies and explodes. The logs show Eruption only on death
  (80 casts in 10 MC logs, 90% of the hits within 14.7 yd). New option "Draw
  Eruption" in the Garr module.
- Areas: mobs followed by name (TrackMobAreas) can be limited to the ones under a
  health %, checked every scan (0.25 s) instead of every second.

## 2026-11-24

After the 24 Nov ZG. Not tested in game.
- Areas: nothing is drawn for a mob on our side, i.e. enslaved by a warlock or
  mind-controlled (ZG's Mad Servant imps and their Flamestrike, cast or left on the
  ground). Checked when it casts, before each predicted cast and at its pull; what
  was drawn on it goes when it turns friendly. Areas cast by players (the tank's
  Brood Power: Bronze spin) and by hostile mobs nobody can target are unchanged.
- ZG: Razzashi Adder's Venom Spit cone removed.
- Mandokir: the next Whirlwind is a window, 18.4-22.6 s after the last one (10 in
  the ZG logs, median 21), instead of a fixed 20. Its range (8 yd; hits seen up to
  7.3) is now drawn by BigWigs: from 3 s before the first is due, then from 1 s
  before each next window, and while he winds it up, until the hit 2.1 s later.
  The circle seen in the 24 Nov ZG, late and lingering, was patch-O's spell decal,
  not BigWigs. Option "Draw Whirlwind".

- Dark Reaver of Karazhan: the raid leader marks each Lurking Shadow as it appears
  (Skull, Cross, Square... skipping marks on players and living shadows) and
  announces it in raid warning with its mark and class, e.g. "{skull} SHAMAN
  Lurking Shadow!". Options "Mark the Lurking Shadows" and "Announce the Lurking
  Shadows". The shadow is found among nearby mobs (DucielPerf), raid targets and
  nameplates; with several new ones, the one next to the player named in the
  emote. Not found within 6 s: announced without a mark. Needs SuperWoW to mark.
  Not tested in game (no log of this fight).

From the MC, Onyxia and BWL accuracy check against the November Chronicle logs.
Not tested in game.
- Onyxia: the phase 3 fear bar is a window, 15.5-31 s after the cast (fears came
  17-29 s apart; the bar said 16.5). New Flame Breath bar: 10-19 s after the pull,
  then 9-18 s after each breath; dropped while she flies.
- Vaelastrasz: Flame Breath comes 3.8-8 s after the cast (bar was 5-10, so it
  opened after the earliest breaths). Over half his breath casts fail: the logs
  count from cast starts.
- Onyxia, Deep Breath band: 36 yd either side (was 40); 18 yd behind where she
  starts (hits seen up to 15.5) and 30 past the far end. The band now knows which
  end she starts from.
- Baron Geddon: Living Bomb bar, 15.5-19.5 s after the pull, then 11.9-14.8 s.
- Incindis: Quaking Stomp + Fire Nova bar, 24-30 s after the pull, then 25-29.5 s
  (only 4 repeats seen).
- New danger areas: Molten Giant's Smash (10 yd) and Molten Destroyer's Massive
  Tremor (13 yd), from their first cast after the pull and then before each next
  one; Flamewaker Healer's Shadow Shock (20 yd), Flamewaker Elite / Majordomo
  Blast Wave (10 yd), Cone of Fire (20 yd, 120°) and Death Talon Wyrmkin's Blast
  Wave (10 yd) before each next one; Sulfuron's Flame Spear (10 yd on its target,
  from the cast until it lands); Intense Cold (8 yd) kept on each Blackwing
  Alchemist while it pulses; Cindarion's Flame Breath (45 yd cone) during the cast,
  width not measurable from the logs.

- Timers corrected from the MC and BWL Chronicle logs (1-23 Nov, 10 pulls each):
  Lucifron's Shadow Shock comes every 6 s (bar was 10-20 s); Broodlord's first
  Mortal Strike at 25 s (bar was 30, so it ended 5 s after the hit); Sulfuron's
  first Hand of Ragnaros at 6 s (bar and area were 2 s early). Not tested in game.
- Tools: chronicle_areas.py `timings` lists each spell a boss casts with its first
  cast after the pull and its recast; debuffs (fears) count as hits, and spells
  asked for with --spell are measured whoever casts them (Living Bomb).
- Onyxia, Deep Breath: the band has diagonal warning stripes (3 yd every 10 yd)
  to stand out on the lair's floor; the faint prediction has them too, with a
  dashed edge. Needs DucielPerf 0.9.63; older DLLs draw the plain band as before.
  Not tested in game.
- Tools: `tools/chronicle_areas.py` measures mob abilities from Chronicle logs
  (D:\OctoWoW\CustomData): hit distances from the caster and its target, angles
  off its facing, cast and recast times, players hit per cast. `compare` checks
  the cast areas Areas.lua draws against them, `missing` lists multi-player hits
  BigWigs doesn't mention. Positions at each hit are interpolated (logged once a
  second); no verdict under 30 samples. `tools/spell_table.ps1` writes
  `tools/spell_table.tsv` (spell names and client radii, from Spell.dbc) for it.
  First findings, not acted on: Onyxia's Fireball splash reaches 15-20 yd for a
  quarter of its hits (drawn 8); Intense Cold, Brood Power: Black, Blast Wave
  and Nefarius' Shadow Bolt Volley are not drawn in BWL.

## 2026-11-23

After the 22 Nov raids. Not tested in game.
- Onyxia, Deep Breath: the band is twice as wide (40 yd either side of the line;
  the logs show hits up to 35 yd from it, and players were hit outside the old
  20 yd band). It turns bright at her "takes in a deep breath" emote, when the
  cast starts, instead of when the fire comes ~5 s later. Once the breath comes,
  its band stays where it went until the fire on the ground is gone, instead of
  moving to her next spot after 4 s.
- Magmadar: Lava Bomb fire drawn on the ground, 5 yd where the bombed player (or
  totem) stood, for 15 s (the logs show burns caught up to ~15 s after a bomb).
- Ragnaros: the Wrath of Ragnaros knockback range is laid over the ground at his
  spot instead of a flat circle on him.
- Emerald Dragons (Emeriss, Lethon, Taerar, Ysondre): Noxious Breath, a faint
  45 yd 120° cone kept in front of the dragon (it is instant, every 9-11 s), and
  a 3 yd circle following each Dream Fog cloud (its sleep range). Spell data
  only, no log of these fights yet.
- Taerar: at each split the three Shades of Taerar get raid marks (Skull, Cross,
  Square), set by the raid leader or an assist. Option "Mark the Shades".
- Onyxia: the module failed to load since Tail Sweep was added (AceLocale error
  "drawareas_desc is likely misspelled for locale enUS"): its first locale, zhCN,
  lacked the new option's text, and AceLocale checks every locale against the
  first one. With the module half loaded, "Onyxia engaged" still showed but
  nothing of the fight ran: no Tail Sweep, no Deep Breath warning or bright band,
  no phases. The zhCN locale has those keys now.
- Onyxia: Tail Sweep, Flame Breath and Wing Buffet are laid over the ground under
  her instead of lying flat at her feet, where the lair's uneven floor hid most of
  them. A ground shape can't turn, so it is laid again when she has moved 2 yd or
  turned 8° (at most every 0.3 s, checked 4 times a second). Any area can ask
  for this with `ground = true` in its spec. Flat as before without the DLL's ground
  shapes. Fireball circles on players stay flat. Not tested in game.
- Areas (branch areas/ground-everywhere, being checked for frame cost over several
  raids): every area on a player or a mob is laid over the ground and refitted
  by the DLL as the unit moves (DP_AttachGroundShape, after 1 yd or 8°, every
  100 ms at most), not only Onyxia's cones. New option "Lay unit areas on the
  ground" (on) to go back to flat shapes; a spec can stay flat with
  `ground = false`. Without DP_AttachGroundShape, flat as before (the Lua re-lay
  stays for areas that set `ground = true` themselves).
- Areas, `ground = true` shapes (Onyxia's cones): with DucielPerf's new
  DP_AttachGroundShape the DLL keeps the shape on the unit and fits it to the
  ground again itself (after 1 yd or 8°, every 100 ms at most, from cached rays),
  so it follows her smoothly instead of catching up every 0.3-0.5 s. Older DLLs
  keep the re-lay from Lua. Not tested in game.
- Onyxia, Deep Breath: the band (and its prediction) goes 30 yd past both ends of
  the fire line, so ~130 yd long instead of ~75: in game the breath went much
  further than the band showed. Length not measured yet; 30 is a first guess.
- Areas: a shape drawn on a player or a mob (or laid on the ground under one,
  such as Ragnaros' knockback range or a Flamestrike/Bat Rider circle while it is
  cast) is removed as soon as that unit dies or despawns, within a quarter of a
  second, instead of staying up until its timer or the end of the fight. Nothing
  is drawn on a unit that is already dead. A hunter's Feign Death does not count
  as a death. Kept areas (Tail Sweep cones) come back if the unit is seen alive again.
- Cleave range: a circle (8 yd, 10 for Razorgore, Flamewaker Elites, Onyxia and
  Onyxian Flamespawn) around the current target of every mob that cleaves in MC,
  BWL and Onyxia's Lair, moved when the target changes. A cleave hits its target
  and the units nearest to it, not a cone in front of the mob (server source);
  sizes from where the cleaves hit in the logs. Option "Draw cleave range" in the
  Areas plugin. Needs DucielPerf 0.9.28+.
- Axelus: each Onyxian Warder that spawns gets a raid mark (Square, Moon,
  Triangle, Diamond, Circle, Star), set by the raid leader or an assist. Never
  Skull or Cross (the Searing Chains marks) and never a mark already on a player,
  another Warder or due back to a chained player. Option "Mark Onyxian Warders".

### Molten Core (from the 10 MC logs, Nov 1-22)
- Firelord: the Lava Spawns get raid marks as they appear (Skull first, then
  Cross, Square...): never a mark on a player or another Lava Spawn; a mark on
  another mob is taken, they are the kill priority. New Firelord module, option
  "Mark Lava Spawns". Raid leader or assist.
- Ancient Core Hound: each hound casts its random ability 12-15 s after it enters
  combat (logs: 38 of 54). With DucielPerf, each hound now gets its own 12 s bar
  from its own pull, named after its raid mark, instead of one bar for the pull.
- Lava Elemental, Pyroclast Barrage: every 12-15 s, a 20 yd 120° cone (hits
  within 60° of its facing). Drawn 11-15 s after each one, and the first one from
  6 s after that elemental's pull until it comes (at most 15 s).
- Baron Geddon: a faded Inferno range (20 yd) during "Inferno Soon", before the
  bright one when it starts.
- Sulfuron Harbinger: Hand of Ragnaros comes 2-6 s after the pull, then every
  12.3-15 s (mostly ~14), not 12: timer fixed. Its range (10 yd, hits stop at
  ~10) is drawn on him from 3 s before it is due until it lands.
- Golemagg: once the Core Ragers are unchained, each dog's mark (Square, Moon,
  Triangle or Diamond, whichever is free) follows the player it targets.
  Option "Mark the Core Ragers' targets". Raid leader or assist.
- Smoldaris: Gout of Flame, an 8 s channel of a 120° cone in front of him (hits
  within 60° of his facing, up to 36 yd; Spell.dbc 50 yd), first 11-13 s after
  the pull then every 11-15 s. Drawn while it lasts, 10-15 s after each, and the
  first one 9-14 s after his pull.
  Cover Fire hits the whole room (100 yd), so it is not drawn.
- Basalthar: Wide Backhand hits his target and the players behind him (within
  45° of straight behind, up to ~10 yd): a 90° cone behind him, kept for the whole
  fight (no one should stand there). Twin Golems option "Draw Danger Areas".
- Sorcerer-Thane Thaurissan: his Rune of Power is laid on the ground (8 yd).
- Magmadar: his fear (Panic) range, 45 yd (feared players up to 44-45 yd in the
  logs), kept on him for the fight, for ranged and healers only.
- Ragnaros: the knockback range is now drawn for melee and tanks only.
- Areas: big ranges can be limited to some roles. New setting "Your role" in the
  Areas plugin: auto (from your class and the talent tree with the most points; a
  Feral druid is a tank in Bear Form, else melee) or tank, melee, ranged, healer.

### Blackwing Lair (from the 10 BWL logs, Nov 1-22)
- Razorgore: Fireball Volley's range (45 yd) during its 2 s cast; Conflagration,
  a 30 yd 120° cone in front (hits within 60° of his facing), drawn 15-20 s after
  each (every 16-25 s); War Stomp (15 yd), which comes exactly 10 s after a
  Conflagration, drawn 7.5-10.5 s after each; and a 5 yd circle on every player
  hit by Conflagration (they burn those near them) while it lasts.
- Wyrmguards: the spinning tank's circle (Brood Power: Bronze) is now cyan, so it
  is not confused with the orange War Stomp range.
- Ebonroc: each Shadowflame Spark's mark (Square, Moon, Triangle, Diamond, Circle
  or Star) follows the player it targets. Option "Mark the Sparks' targets".
  Raid leader or assist.
- Firemaw: a World Marker on each Shadowflame Jet (floor zone) while it is up.
  Option "World markers on floor zones". Raid leader or assist. With DucielPerf
  0.9.59+ everyone sees the world markers through walls and the boss during the
  fight.
- Nefarian: his Bellowing Roar (fear) range, 35 yd (feared up to ~35 yd in the
  logs), kept on him from the landing, for ranged and healers only.
- Suppression Room: a light 15 yd circle on the ground under each armed
  Suppression Device (DucielPerf 0.9.59+ lists them). From the server script: an
  armed device slows everyone within 15 yd every 6 s; a disarmed one re-arms by
  chance (1 in 5 every 6 s); all are off once Broodlord is dead.

## 2026-11-22

### Danger areas for world bosses
From the client's spell data only (no combat log of these fights yet), so
sizes may need adjusting after a first kill. Not tested in game.

| Boss | Mechanic | Drawn |
|---|---|---|
| Emeriss, Lethon, Taerar, Ysondre | Tail Sweep | 30 yd 90° cone behind the dragon for the whole fight (same spell as Onyxia's) |
| Emeriss | Volatile Infection | 10 yd around each infected player while it lasts |
| Taerar | Poison Cloud | ground area (10 yd) |
| Azuregos | Frost Breath | 30 yd 120° cone during the cast |
| Azuregos | Manastorm | ground area (8 yd) |
| Lord Kazzak | Mark of Kazzak | 15 yd explosion range around the marked player while marked |
| Ostarius | Blizzard | ground area (10 yd) |

### Less garbage (shorter garbage-collection freezes)
A PerfLog trace of a 59-minute BWL raid showed BigWigs making 63 MB of garbage
(up to 65 KB/s on Ezzel Darkbrewer), which the game collects in 100-270 ms
freezes. Not tested in game yet.
- Threat plugin: TWThreat packets (several a second in a raid) are no longer
  split into tables and strings, and no debug text is built with debug off. The
  last packet is read in place, only for what a module asks for.
- Timer bars: the time text is only rebuilt when it changes (at most 10 times a
  second, instead of every frame for every bar).
- Danger areas: the 4-a-second scan reuses its tables; unit names are no
  longer rebuilt on every lookup; a boss nobody targets is searched for among
  nearby mobs once a second instead of 4 times. With DucielPerf 0.9.39 or newer
  (`DP_ScanAreaEffects`), the spell-area list is filled in place too, with only
  the spells BigWigs watches.
- Boss syncs: the text of a sync dropped by the throttle is no longer copied.

## 2026-11-21

### Danger areas (new, needs the DucielPerf DLL 0.9.27+)
A new **Areas** plugin draws danger zones in the world through the
[DucielPerf](https://octowow.st/git/Hapto/DucielPerf) DLL, replacing the
danger-zone decals of patch-O.mpq. Without the DLL nothing is drawn and nothing
errors. DucielPerf 0.9.31 or newer is recommended: cones turn with the boss
(0.9.29), areas sit exactly on the spell (0.9.30) and ground shapes are freed after use (0.9.31). Sizes come from the client's spell data, checked against player
positions in Chronicle combat logs.

Options: Areas plugin (draw areas, ground areas, cast areas, test) and a
"Draw Danger Areas" toggle in each boss module that draws.

| Where | Mechanic | Drawn |
|---|---|---|
| MC | Living Bomb (Baron Geddon) | 18 yd around the bomb until it goes off |
| MC | Molten Ground | ground area left by the bomb (5 yd) |
| MC | Inferno (Baron Geddon) | 20 yd around Geddon while it lasts |
| MC | Fire Nova (Incindis) | 15 yd around Incindis during the cast |
| MC | Arcane Explosion (Shazzrah) | 20 yd around Shazzrah for the whole fight |
| MC | Wrath of Ragnaros | 25 yd from "Melee Out" until "Melee In" |
| Onyxia's Lair | Rain of Fire (Onyxian Hatcher) | ground area (10 yd) |
| Onyxia's Lair | Fire Nova (Onyxian Warder) | 20 yd before each Warder's next nova (from its second one) |
| Onyxia's Lair | Flame Breath (Onyxia) | 45 yd 120° cone during the cast |
| Onyxia's Lair | Wing Buffet (Onyxia) | 20 yd 120° cone during the cast |
| Onyxia's Lair | Tail Sweep (Onyxia) | 30 yd 90° cone behind her in phases 1 and 3 (needs a DucielPerf build with shape `rotation`) |
| Onyxia's Lair | Fireball (Onyxia, phase 2) | 8 yd around her target during the cast |
| Onyxia's Lair | Deep Breath | while she hovers in phase 2, a faint band where a breath from her spot would go; bright when she breathes, plus the Heated Ground it leaves |
| BWL | Bomb (Blackwing Technician) | 5 yd where the Technician's target stood when the throw started, until it lands |
| BWL | Rain of Fire (Blackwing Warlock) | ground area (10 yd) |
| BWL | Flamestrike (Death Talon Hatcher, Blackwing Spellbinder) | 5 yd at the spot it is cast on, for the cast; then the 8 s fire it leaves |
| BWL | Burning Adrenaline (Vaelastrasz) | 10 yd around the player |
| BWL | Flame Breath (Vaelastrasz) | 45 yd 120° cone during the cast |
| BWL | Tail Sweep (Vaelastrasz) | 30 yd 90° cone behind him (needs a DucielPerf build with shape `rotation`) |
| BWL | Blast Wave (Broodlord) | 20 yd while it can come |
| BWL | Alchemist's Fire (Blackwing Alchemist) | 6 yd around each afflicted player |
| BWL | Acid Bomb and Earthquake (Ezzel Darkbrewer) | ground areas (10 yd) |
| BWL | Shadow Flame (Ebonroc, Flamegor, Firemaw, Nefarian) | 45 yd 120° cone during the cast |
| BWL | Wing Buffet (Ebonroc, Flamegor, Firemaw) | 20 yd 120° cone during the cast |
| BWL | War Stomp (Death Talon Wyrmguard) | 15 yd before each Wyrmguard's next stomp (from its second one) |
| BWL | Brood Power: Bronze (Wyrmguard, on the tank) | 10 yd around the spinning tank while it spins |
| ZG | Venom Spit (Razzashi Adder) | 30 yd 120° cone during the cast |
| ZG | Frost Breath (Gahz'ranka) | 20 yd 120° cone during the cast |
| ZG | Unstable Concoction (Gurubashi Bat Rider) | 10 yd on the ground where the bat was when the cast started, for the cast |
| ZG | Flamestrike (Mad Servant) | 5 yd at the spot it is cast on, for the cast; then the fire it leaves |
| ZG | Poison Cloud (Venoxis), Poisonous Blood (Son of Hakkar), Volley (Hakkari Shadow Hunter), Rain of Fire (Voodoo Slave) | ground areas (8 yd) |
| Karazhan (10) | Terrifying Presence (Clawlord Howlfang) | 10 yd around him for the whole fight |
| Karazhan (10) | Reaver Storm (Lord Blackwald II, Dark Rider Champion) | 8 yd around the caster during the cast |
| Karazhan (10) | Grellkin Rain of Fire (Grizikil), Lightning Storm (Grellkin Primalist) | ground areas (20 yd, 8 yd) |
| Black Morass | Whirlwind (Temporal Dust, Infinite Rift-Lord) | 8 yd until the hit |
| Black Morass | Entangling Roots (Mossheart) | 25 yd shortly before it is due |
| Black Morass | Blinding Sand (Drifting Avatar of Sand) | 10 yd during the cast |
| Black Morass | Cowering Roar (Antnormi) | 10 yd from the emote until the fear |
| Black Morass | Sand Breath (Time-Lord Epochronos) | 20 yd 120° cone during the cast |
| Black Morass | Death & Decay (Echo of the Lich King, Epochronos fight) | ground area (8 yd) |

Nefarian: during the Shaman class call, the Corrupted Totems get raid marks
(Fire Nova Skull, Healing Stream Cross, Windfury Square, Stoneskin Moon), set by
the raid leader or an assist. Option "Mark Corrupted Totems".

With DucielPerf, bosses and totems are found among the mobs around you
(`DP_GetNearbyCreatures`), so boss circles and totem marks no longer need anyone
to target them; Technician bombs and Flamestrikes read the caster's target with
`DP_UnitTarget` (0.9.28). Without the DLL, targets and mouseover are used as before.

Cones, the Black Morass cast areas, Onyxia's Fireball and the Warders' Fire Nova need SuperWoW. Planned next:
`documentation/AREAS_TODO.md`.

Areas at a fixed spot (Flamestrike and bomb casts) are laid over the ground like
the server's ground areas, so they follow slopes and steps; areas on a player or
a mob stay flat so they can move with it. DucielPerf 0.9.31 or newer frees these
ground shapes once they are gone, so there is no limit over a raid; with an older
build, past 900 in a session they are drawn flat.

Fixes the same day, after a first test in Black Morass:
- The Whirlwinds were not drawn: they are channeled spells, which SuperWoW
  reports differently from instant casts.
- Boss circles were not drawn in a 5-player party: the boss is now also found
  through party members' targets, and the drawing waits until someone targets it.

### Install check
- At login, a popup (and a chat line) warns when raid module packs are missing
  (link script not run, or run before a pack was added) or disabled in the
  AddOns list, and says how to fix it.
- New `tools\link-lod-addons.bat`: double-click it to link the raid module
  packs. It replaces the PowerShell script in the instructions, which Windows
  often refuses to run ("scripts are disabled on this system").

## 2026-11-20
- Razorgore: Destroy Egg cooldown is 7 s, not 10 s (measured over 152 casts).

## 2026-11-18

### Raid modules load on demand
- Each raid folder is now a load-on-demand sub-addon (`BigWigs_MC`,
  `BigWigs_BWL`...) loaded when you enter its zone: Lua loaded at login goes
  from 3.8 MB to 2.2 MB. Outdoor bosses and battlegrounds still load with the core.
- **Run `tools\link-lod-addons.ps1` once** (right-click, Run with PowerShell)
  and restart the game, or the raid modules are not found.
- Each raid has a "Load modules" button under Boss options to configure it
  outside its zone.

## 2026-11-15: first OctoWoW release
Starting point: the prodigeomix fork plus OctoWoW patches.

- Timers retuned from server scripts and combat logs: Molten Core, Onyxia,
  Zul'Gurub, Karazhan; Golemagg's rager enrage; Thaurissan's Arcane Barrage.
- Faster aura scanning; World Markers plugin (needs a world markers DLL).
- Razorgore: exact egg count from SuperWoW cast events (interrupted casts no
  longer count), shared between raiders.
- Firemaw: Flame Buffet timer on by default, retimed from logs (1.7-3 s).
- Blackwing Alchemist: Alchemist's Fire marking by the raid leader or an
  assist; never uses Skull, Cross or a mark on a mob; the mark follows the fire
  when it jumps; two players afflicted at once are no longer missed.
- Death Talon Wyrmguard and Overseer: vulnerability read from the mob's buff
  (SuperWoW), one bar per mob showing its raid mark; click the bar to target it.
- Bars: modules can show a raid mark beside a bar.
