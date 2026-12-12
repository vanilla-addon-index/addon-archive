<p align="center">
  <img src="docs/images/spamurai.png" alt="Spamurai" width="480">
</p>

# Spamurai

**Just chat. No BS.**

Spamurai combines configurable spam filtering, persistent chat history and optional player whisper tabs in one addon for **OctoWoW / Vanilla**.

Keep your conversations organized, find what someone said yesterday and cut down on recruitment spam—all while keeping your familiar chat interface.

**[Download Public Beta 0.2.3-beta.1](https://octowow.st/git/vibraloop/Spamurai/releases/tag/v0.2.3-beta.1)** · [Report a bug](https://octowow.st/git/vibraloop/Spamurai/issues)

## Cut through the noise

Filter guild recruitment, raid advertisements, LFG/LFM and repeated messages. Choose which channels to protect, add custom phrases and exempt friends, guild members or individual players.

Every filtered message has a reason you can review. Adjust the rule or allow the sender directly from the review list. **Spamurai filters messages; it never adds players to WoW Ignore.** Pause protection whenever you need to.

![Channel and category filters](docs/images/filters.png)

## Keep conversations worth keeping

Browse searchable history by **player, guild or channel**, with recent activity, message previews and date filters.

Control recording and retention per person, clean up old history automatically, and copy or export retained conversations as plain text or CSV.

![Searchable chat history with player conversations](docs/images/history.png)

## Give whispers their own space

Optional **docked player tabs** bring live whispers and saved conversation history together beside your existing chat tabs.

Follow multiple conversations, reply from the selected tab, close and reopen individual conversations, and choose automatic opening and recording preferences for each player. Incoming messages can open a tab without taking your typing focus.

## Make it fit your UI

A dark interface with gold accents, optional **pfUI styling**, clear scrollbars, adjustable window scale and a matching **S minimap button**.

Five focused pages keep everything accessible: **History · Filters · Whispers · Settings · About**.

Advanced filtering offers a configurable repeat window, allowed players, custom phrases and opt-in filtering for Guild, Whisper and Officer chat.

![Advanced filtering controls](docs/images/advanced-filtering.png)

## Keep storage under control

Set how long each channel is retained, adjust per-player and total message limits, and clean up stored history from one place. Older messages are removed automatically when retention or count limits are reached.

![Recording retention and storage settings](docs/images/storage.png)

## Your history stays yours

Local storage. No telemetry, external server or special DLL required. Stored conversations are never transmitted automatically.

## Public Beta

**Version 0.2.3-beta.1** targets the ordinary **OctoWoW / Vanilla client, Interface 11200 and Lua 5.0.3**. It is not a Forever edition.

Designed for standard Vanilla chat, pfUI, or standard chat with Prat. Compatibility testing is ongoing; **pfUI and Prat together are not supported**. The interface and built-in recruitment rules are currently English.

The owner has tested whisper conversations and reports no duplicate messages. Remaining whisper lifecycle and compatibility checks are listed in the included `BETA-TESTS.txt`.

Offline verification: **1,490 core assertions**, **453 UI-model checks**, and syntax checks for **all 29 runtime Lua files**, using Lua 5.0.3. These checks complement real-client testing; they do not establish full client compatibility.

## Install

Download **Spamurai-0.2.3-beta.1.zip** from [Releases](https://octowow.st/git/vibraloop/Spamurai/releases), then extract it into `Interface/AddOns` so that `Interface/AddOns/Spamurai/Spamurai.toc` exists. Use the packaged addon ZIP for installation; the automatic source archive contains the development layout.

Open Spamurai with its minimap button or `/spamurai`. Whisper tabs are optional and can be enabled in the Whispers settings. The included `README.txt` covers individual controls.

## Development

The installable addon is in `addon/Spamurai`. With a Lua 5.0.3 interpreter available, run from the repository root:

```text
lua50.exe tests/run.lua
lua50.exe tests/run_ui.lua
```

Please include your addon version, chat setup, reproduction steps and any Lua errors when reporting a bug. Review screenshots and exported chat before posting them publicly.

---

**Developed by Apollyx**

If you would like to support development, **About → Buy me a coffee** prepares an optional in-game donation mail to **Apollyx on N’Zoth**. You choose the amount and review and send the letter yourself.
