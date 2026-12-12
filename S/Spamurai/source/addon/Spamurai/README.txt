SPAMURAI - PUBLIC BETA
Just chat. No BS.
Version 0.2.3-beta.1 - Developed by Apollyx

Chat filtering, saved conversations and optional player whisper tabs for the
ordinary OctoWoW / Vanilla client. Lua 5.0.3 / Interface 11200.

QUICK START
-----------
1. Extract the Spamurai folder into <game>/Interface/AddOns. Spamurai.toc must
   be directly inside that folder. Enable Spamurai on the character screen.
2. Log in and click the gold S minimap button, or type /spamurai.
3. Filters chooses which messages to filter. Filters > Filtered messages shows
   recent filtered messages, their senders and the rule that matched.
4. History shows saved messages by person, guild or channel. Select a person
   to search, read, copy or manage their history.
5. Whispers shows saved two-way conversations. To enable automatic live player
   tabs, open Whispers > Whisper settings > Open incoming whispers in player
   tabs, or use /spamurai whispers on. Player tabs are off by default.

Updating an existing installation: replace only the addon folder. Keep your
saved settings and history. Reload or restart to load the new version.

FIVE PAGES
----------
History: recent activity or alphabetical people, message previews, search,
channel/date filters, guild and channel views, copy/export and player settings.
Filters: basic protection, Advanced filtering and Filtered messages review.
Whispers: saved incoming/outgoing conversations, date headings, Copy conversation,
Open whisper tab, Whisper settings and per-player choices.
Settings: recording, storage, appearance, channel mapping and diagnostics.
About: logo, version, developer and optional in-game support.

WHAT "FILTERED MESSAGES" MEANS
------------------------------
It counts messages hidden by Spamurai during this game session, not players
blocked or ignored. Spamurai never adds anyone to WoW's Ignore list.
The saved count is the retained archive on your current realm.
Filtered messages are excluded from long-lived history. The last 200 filtered
messages are available in the session-only review; that review clears on reload.

To review a filter decision:
 - Open Filters > Filtered messages and select an entry.
 - Allow sender: future messages from this player pass through filtering.
 - Turn off this rule: disable that filter category, or remove the matching
   custom phrase, for everyone.
 - Remove: remove this review entry only. It does not change filtering.

Pause protection temporarily lets all chat through. Recording continues while
bypassed; advertisements can therefore be saved. Bypass resets after reload.

FILTER DEFAULTS
---------------
Filtering is on for General, World and Yell. Guild, Whisper and Officer filtering
is off by default. Tab names and channel numbers do not determine the channel;
General and World may share a tab or use separate, renamed tabs.
Guild recruitment, raid advertisements and repeated long messages are enabled.
LFG/LFM filtering is off by default. Your own messages, allowed players, friends
and guild members are exempt; friend/guild exemptions are configurable.
Repeated-message filtering uses the same sender and the same long message,
at least 24 characters, within the configured window (30 seconds by default).
Review ordinary conversation that is caught and adjust the relevant rule.
Built-in recruitment rules primarily match English chat. Custom phrases are
literal text. Custom/localized General and World names can be mapped in Settings.

WHISPER TABS
------------
When enabled, incoming whispers can open a docked player tab beside your normal
chat tabs, with saved earlier whispers for the current character. Select the
player tab and press Enter to reply. Incoming messages do not request typing focus.
Two or more conversations use separate tabs, subject to the client's free slots.
Spamurai leaves occupied chat windows and pfUI's right Loot & Spam panel alone.
If no free slot exists, normal whispers continue through the usual chat path.

Right-click a player tab for Close / Whisper settings. Middle-click closes it
directly. Closing keeps saved history. A new incoming whisper can reopen it if
that player's automatic-opening preference remains enabled.
Use Whispers > Player settings to control automatic opening, recording and
retention for one player. Global recording switches and a shorter player-wide
history limit still apply. /spamurai whisper Name reopens a conversation.

HISTORY, STORAGE AND COPYING
----------------------------
New people are recorded automatically by default; turn this off in Settings
to save only people already opted in. Per-player recording choices persist.
Stopping recording keeps earlier messages. Deleting history keeps that choice.
Delete actions ask for confirmation. Date ranges use YYYY-MM-DD.

Default retention:
 - General, World, Yell: 7 calendar days.
 - Whispers, Guild, Say, Party, Raid and other recorded channels: 30 days.
 - Officer and Other channels are not recorded unless enabled.
 - Up to 500 messages per person and 20,000 per realm by default.
The shortest applicable day limit wins. Count limits can remove old messages
sooner. Storage is bounded and older messages are removed first.
Account history is grouped by realm and records which character saw a message.
Whisper conversations/replay show the current character's own conversations.

Copy conversation exports the retained conversation. Plain text and CSV are
available; links can be retained or reduced to readable text. Click Select text /
Ctrl+C if needed, then copy. Large exports have Previous/Next parts. The saved
Whispers page renders the latest 100 messages; copying includes all retained
messages. Native player tabs replay up to 500 recent saved whispers.

ACCESS AND APPEARANCE
---------------------
Gold S minimap button: left-click toggles Spamurai, right-click opens Settings,
drag moves the button. Settings can hide it; slash commands remain available.
The window has a title drag handle, Smaller/Larger/Center controls and an
optional pfUI appearance. Scrollbars use clear gold thumbs on dark tracks.

Useful commands:
 /spamurai or /spamu              Show/hide Spamurai
 /spamurai history [name]         Open saved history
 /spamurai filters                Open filters
 /spamurai whispers on|off        Enable/disable native player tabs
 /spamurai whisper Name           Open a player's whisper tab
 /spamurai copy Name              Copy a player's retained conversation
 /spamurai settings               Open settings
 /spamurai about                  Open About
 /spamurai center                 Recover window position
 /spamurai bypass on|off          Pause/resume filtering
 /spamurai status                 Version, chat hook and archive totals

PRIVACY AND SUPPORT
-------------------
History stays in local SavedVariables. No server, telemetry or special DLL is
required. Spamurai does not automatically transmit stored conversations.
About > Buy me a coffee can prepare an empty native mail to Apollyx on N'Zoth
at an open mailbox. Existing letters/money/items/COD are protected. Choose the
amount, review and send it yourself; no donation is sent automatically.
Uninstalling the addon folder leaves saved settings/history in place. Do not
delete SavedVariables unless you intend to delete that data.

PUBLIC BETA STATUS
------------------
Designed for standard Vanilla chat, pfUI, or standard chat with Prat. pfUI and
Prat together are not a supported combination. The full compatibility matrix
has not been verified in game; unknown forks may behave differently.
The redesigned UI has been used in the owner's client. On 11 December 2026 the
owner reported personally testing whispers with no duplicate messages. This
confirms that observed test, not every combination of addons or reload scenarios.
The filtering engine, archive and whisper behavior are unchanged in this build;
this release updates wording, beta identification and documentation.
See BETA-TESTS.txt for the remaining focused whisper checks and RELEASE-NOTES.txt
for release details. Report version, client/UI addons, steps and exact Lua error;
avoid posting private conversations or account information in bug reports.
