# WIM 1.3.12 — Forever port 2

Target: World of Warcraft: Forever 1.60.1 / interface 16001 (Camelot).
Install the WIM folder under `_forever_/Interface/AddOns/`. Replace an older WIM directory rather than merging the two versions. Back up `WTF/Account/.../SavedVariables/WIM.lua` first, especially if replacing a different WIM version.

This is a port of the supplied Vanilla/Turtle WIM source, not an upstream modern WIM release. It retains its original settings structure, four SavedVariables names, history-entry schema, binding IDs, localization files, icon artwork and sound. The old XML-driven windows and global chat function replacements are replaced by native Lua frames and modern chat APIs.

## Commands
- `/wim` — settings
- `/wim open Character Name` — new conversation (supports spaces)
- `/wim reply` — last conversation
- `/wim history [Character Name]` — saved history
- `/wim conversations` — conversation list
- `/wim show`, `/wim hide`, `/wim toggle` — manage windows
- `/wim enable`, `/wim disable`
- `/wim reset` — reset settings, not history
- `/wim reset filters`, `/wim clear history`
- `/wimdebug` — basic version/debug info

Left-click the minimap icon for conversations, right-click for settings. Drag to move. Shift-click the conversation close button to end the session. Enter sends, Tab cycles conversations, Shift+mousewheel scrolls by page.

## Known differences / limitations
- Protected chat data during client chat lockdown is not inspected, copied, saved or suppressed. Such whispers stay in Blizzard chat; they are not recovered automatically afterwards.
- No automatic legacy background `/who` or GM spellbook scanning. Character class/level is best-effort from friend/guild rosters; GM labels use readable message flags. Race and full guild details are not shown.
- Native whisper actions are observed through a secure post-hook when the client exposes SendTell. Default `/w` and `/r` still work normally; use `/wim open` and `/wim reply` to explicitly focus WIM. Incoming/outgoing whisper events populate conversations regardless of which chat was used.
- Shortcut buttons prepare native slash commands for the player to confirm, rather than attempting protected target/trade/inspect actions programmatically. Titan Panel, the original help UI, and the old automatic whisper-name completion were not ported. New settings strings are English; original locale files are retained and used where applicable.
- New installs record everyone by default and preload up to 200 saved messages per conversation. Existing history preferences are preserved; enable Record Everyone and adjust Messages loaded in History settings if upgrading from the older defaults. Incoming/outgoing whispers and manual opens use one case-insensitive peer identity; local realm suffixes are ignored, remote realms remain distinct. Existing split history buckets are merged by timestamp at login; ties preserve the order within each original bucket, but their cross-bucket order is unknowable. Existing retention settings still apply. Saved history from a different WIM major version is not guaranteed compatible. The original Vanilla/Turtle source README is retained for credits and reference; this file describes Forever behavior.
- Lua syntax and conversation-routing regression tests are checked against a mock client. Actual Forever client execution and appearance have not been tested.
