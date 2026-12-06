# Postie

![Postie: the complete mail addon for World of Warcraft](images/postie-banner.png)

A mailbox helper addon for the OctoWoW 1.12 client (Interface 11200). It
opens your mail at a safe pace and makes the Send Mail tab quicker to use.
Works with the standard game interface and with pfUI.

For the OctoWoW Forever client (1.60.1) there is
[Postie-Forever](https://octowow.st/git/vibraloop/Postie-Forever).

## Download

[Download Postie 0.2.8](https://octowow.st/git/vibraloop/Postie-1.12/releases/download/v0.2.8-1.12/Postie-0.2.8-1.12.zip)
· [All releases](https://octowow.st/git/vibraloop/Postie-1.12/releases)

Use the Postie ZIP attached to a release. It holds the add-on and its
`README.txt`, nothing else.

## Install

1. Download the release ZIP.
2. Extract its `Postie` folder into the game's `Interface/AddOns` folder, so
   that you get `Interface/AddOns/Postie/Postie.toc`.
3. Enable Postie in the addon list.

## The tabs of the mailbox

| | |
|---|---|
| **Inbox** | Every mail, and the three Postie buttons. |
| **Auction** | Only mail from the auction house. |
| **Letters** | Only mail with text in it. |
| **Send Mail** | The game's own tab, with Postie's favorites and menus. |
| **Postie** | Postie's settings. |
| **About** | The Postie logo, who made Postie, and for whom. |

The Auction and Letters tabs show the game's own list, with fewer mails in
it. Open All and Money then work on the mails shown there only. When you
open the mailbox again, it returns to the tab you had before.

## The window

Each time the mailbox opens, Postie measures where the window is drawn and
where the page arrows are, and puts its own things in the middle of that.

- With pfUI's skin for the mailbox on, the logo is large, above the list.
- Without it (the game's own window), the logo is small and stands in the
  title bar, where the game's own "Inbox" title would be.

While Postie has something to say (opening mail, the result), a status line
takes the logo's place.

## The sound for new mail

When mail arrives while you play, Postie plays a sound. Ten sounds come with
it, in `Media/Sounds`. The "Mail sound" menu on the Postie tab has Off and
the ten sounds; choosing one plays it at once, and the choice is saved with
your other settings. Mail that is already there when you log in is not
announced.

The game says nothing when it cannot play a file. If you choose a sound and
hear nothing, that client does not play MP3 this way: put a WAV or OGG in
`Media/Sounds` and name it in the list `FILES` in `UI/Sound.lua`.

## Inbox

| | |
|---|---|
| **Open All** | Take the money and items of every mail. |
| **Money** | Take the money of every mail and leave the items. |
| **Select** | Tick mails in the list, then press "Open marked". |

While Postie is opening mail, the Select button reads "Stop".

What Postie never touches:

- letters, that is mail with text and nothing to take
- mail with a Cash on Delivery item, unless you allow it
- auction house mail, if you ask it to
- mail that arrives while it is opening

A mail with both text and an item keeps its letter after the item is taken.
Postie stops by itself if your bags are full or if the mail server reports
an error. The result is printed in the chat window.

## Settings (the Postie tab)

Every change takes effect at once and is saved for your whole account.

- Opening mail: skip Cash on Delivery items, leave auction house mail alone,
  delete emptied mails.
- The sound for new mail: Off, or one of the ten sounds.
- Speed: the pause between steps, 0.1 to 3 seconds (0.5 as standard).
- Menus, sending and look: who the Guild and Friends menus show, a question
  before sending Cash on Delivery, and whether Postie's buttons, menus and
  tick boxes use pfUI's style when pfUI is installed.
- Favorites, with a Remove button and a field to add a name.

## Send Mail tab

- **Contacts**: Favorites, your other characters on this realm, Guild and
  Friends, each as its own list. Choosing a name fills in the To field. A
  long list comes in pages of 30 names.
- **+**: add the name in the To field to your favorites.

Favorites also complete the name while you type in the To field. Before an
item is sent Cash on Delivery, Postie asks you to confirm.

## Commands

```
/postie                        show the settings and the list of commands
/postie options                open the Postie settings tab
/postie about                  open the About tab
/postie tabs                   how wide the six tabs are, and where the row ends
/postie layout                 where Postie placed its things, and on which frame level
/postie logo check             if the logo is missing: fill its place with a colour
/postie logo                   put the picture back and tell about it
/postie open all|money|items   start opening
/postie stop                   stop opening
/postie select                 tick mails to open only those
/postie cod on|off             on: skip Cash on Delivery items (standard)
/postie auction on|off         on: leave auction house mail alone
/postie delete on|off          on: delete emptied mails
/postie delay <seconds>        pause between steps, 0.1 to 10
/postie sendcod on|off         on: ask before sending Cash on Delivery
/postie guild online|all       who the Guild menu shows
/postie friends online|all     who the Friends menu shows
/postie sound on|off           play a sound when mail arrives (on = play)
/postie sound test             play the chosen sound now
/postie sound use <number>     choose a sound, from the list of /postie sound
/postie fav add|remove <name>  edit the favorites
/postie fav list               show the favorites
```

## Source

The addon is in the root of this repository, with `Postie.toc` on
`## Interface: 11200`. It is written in the client's Lua 5.0 dialect.

## Status

Checked outside the game with Lua 5.0: every file parses, and the opening
logic and the whole addon pass their checks against stand-ins for the game's
frames, once with the default interface and once with a stand-in for pfUI.

In the game, by its author, with pfUI's skin for the mailbox on: 0.2.5 was
seen on every tab; the new layout of the window (0.2.7, 2026-12-05) and
the sound for new mail with its menu (0.2.8, 2026-12-06) have been looked
at, heard and found good. The look without pfUI's skin has not been seen
in the game.

If Postie cannot place its things, it says so in the chat window, and
`/postie layout` shows what went wrong.

## Credits

Developed by Apollyx.

Dedicated to Praxis & Noctisidus and the whole ThunderClan Warriors guild.
