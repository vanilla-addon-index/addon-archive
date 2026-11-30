Juggler 1.0.0-octowow.2
Backport of Juggler 1.0.0 for the English OctoWoW 1.12 client.
Work in progress. This backport was developed with AI assistance.

Install
1. Exit OctoWoW. Move any previous Juggler addon folder out of Interface/AddOns.
2. Extract the ZIP into Interface/AddOns. Confirm the result is
   Interface/AddOns/Juggler/Juggler.toc.
3. Enable Juggler in the character-select AddOns list, log in as a Shaman,
   and type /jug. ClassicAPI.dll is optional for your client and is not
   required by this addon.

Shield tracking
Juggler reads Lightning Shield, Water Shield, and Earth Shield from your
player's helpful buffs, including in combat. The bright orbs show the
remaining charges. Above three charges, all three orbs light up and an xN
label gives the total. Storm, Water, and Earth keep independent display
profiles. Earth Shield uses a rocky, leafy orb. When a shield drops, the
display keeps the profile of your last detected shield.

The default pulse lasts two seconds on combat entry with a missing shield
or when a shield is lost in combat. It repeats every 15 seconds while the
shield is confirmed missing and stops when a shield returns. A pulse
already in progress can finish after combat. Refresh fades and the
60-second warning use buff changes and the remaining time the client
reports. Aura detection uses English buff names.

Maelstrom
The original four- and five-stack effects can be previewed with
/jug maelstrom test4 and /jug maelstrom test5. Live effects require a
player buff named Maelstrom Weapon reporting four or more stacks. Live
availability on OctoWoW has not been verified. /jug maelstrom stop clears
the preview.

Commands
/jug or /juggle          Open settings
/jug visuals             Edit orb layout and all three shield profiles
/jug profile earth       Open settings for the Earth Shield profile
/jug combat              Configure the reminder and refresh fade
/jug maelstrom           Configure and preview the Maelstrom effect
/jug unlock              Move the orbs with optional snap-to-grid
/jug lock                Save and lock the position
/jug status              Print the current shield, charges, and detection status
/jug pulse duration 2    Set the pulse to two seconds
/jug reset window        Centre and resize the settings window

Verification
Gameplay and rendering still need a live OctoWoW check. Cast Earth
Shield on yourself and run /jug status. Confirm that the Earth orbs
follow the buff's charges as they are consumed. If you have the talent
that adds charges, check the xN label and confirm it disappears at
three or fewer charges. If the count differs from the in-game buff,
capture the status output and the count shown on the buff.
