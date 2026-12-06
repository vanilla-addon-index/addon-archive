Postie 0.2.8

A mailbox helper for the 1.12.1 client.  It opens your mail at a safe pace
and makes the Send Mail tab quicker to use.  Works with the standard game
interface and with pfUI.


THE TABS OF THE MAILBOX

Inbox        Every mail, and the three Postie buttons.
Auction      Only mail from the auction house.
Letters      Only mail with text in it.
Send Mail    The game's own tab, with Postie's favorites and menus.
Postie       Postie's settings.
About        The Postie logo, who made Postie, and for whom.

The Auction and Letters tabs show the game's own list, with fewer mails in
it.  Open All and Money then work on the mails shown there only.  When you
open the mailbox again, it returns to the tab you had before.

You can also type /postie options to open the settings, or /postie about to
open the About tab, anywhere.  If the six tabs look wrong, /postie tabs says
how wide each one is and where the row ends.  If anything else looks out of
place, /postie layout says where Postie measured the window and on which
frame level it drew its own things.


THE WINDOW

Each time the mailbox opens, Postie measures where the window is drawn and
where the page arrows are, and puts its own things in the middle of that.
  - With pfUI's skin for the mailbox on, the logo is large, above the list.
  - Without it (the game's own window), the logo is small and stands in the
    title bar, where the game's own "Inbox" title would be.
While Postie has something to say (opening mail, the result), a status line
takes the logo's place.


NEW MAIL SOUND

When mail arrives while you play, Postie plays a sound.  It does not play
for mail that is already there when you log in.

The menu "Mail sound" on the Postie tab, at the right of "Opening mail",
has Off and the ten sounds.  Choosing a sound plays it at once, so that you
hear it.  /postie sound off turns it off, and /postie sound test plays the
chosen sound.

The game says nothing when it cannot play a file.  If you hear nothing after
/postie sound test, this client does not play that file: put a wav or an ogg
in Media\Sounds instead.

More sounds: put the file in Interface\AddOns\Postie\Media\Sounds and write
its name in the list FILES in UI\Sound.lua.  /postie sound lists them with
numbers, and /postie sound use <number> chooses one.


INBOX

Open All      Take the money and items of every mail.
Money         Take the money of every mail and leave the items.
Select        Tick mails in the list, then press "Open marked".

While Postie is opening mail, the Select button reads "Stop".

What Postie never touches:
  - letters, that is mail with text and nothing to take
  - mail with a Cash on Delivery item, unless you allow it
  - auction house mail, if you ask it to
  - mail that arrives while it is opening

A mail with both text and an item keeps its letter after the item is taken.
Postie stops by itself if your bags are full or if the mail server reports
an error.  The result is printed in the chat window.


SETTINGS (the Postie tab)

Every change takes effect at once and is saved for your whole account.

Opening mail
  Skip Cash on Delivery items          never pay for an item
  Leave auction house mail alone       auction mail is not opened
  Delete emptied mails                 delete a mail with nothing left
  New mail sound (menu, right)    Off, or one of the ten sounds; choosing plays it
Speed
  Pause between steps                  0.1 to 3 seconds, 0.5 as standard
Menus, sending and look
  Guild menu: only members online
  Friends menu: only friends online
  Ask before sending Cash on Delivery
  Use pfUI's style for Postie's buttons and menus
      Off: Postie's buttons, menus and tick boxes keep the game's own gold
      style, even when pfUI is installed.  Takes effect after /reload.
      The tabs always follow the mailbox.  For the whole mailbox in the
      game's own style, turn off pfUI's skin for the mailbox in pfUI's own
      settings.
Favorites
  Your favorites, with a Remove button and a field to add a name.
  Reset settings puts the checkboxes and the pause back, and keeps the
  favorites.


SEND MAIL TAB

The logo is small here, in the band at the top.  To the right of it, above
the address line:

Contacts     Favorites, your other characters on this realm, Guild and
             Friends, each as its own list.  Choosing a name fills in the
             To field.  A long list comes in pages of 30 names.
+            Add the name in the To field to your favorites.

Favorites also complete the name while you type in the To field.
Before an item is sent Cash on Delivery, Postie asks you to confirm.


COMMANDS

/postie                        show the settings and the list of commands
/postie options                open the Postie settings tab
/postie about                  open the About tab
/postie tabs                   - how wide the six tabs are, and where the row ends
/postie layout                 - where Postie placed its things, and on which frame level
/postie logo check             - if the logo is missing: fill its place with a colour
/postie logo                   - put the picture back and tell about it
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
/postie sound on|off           on: play a sound when mail arrives
/postie sound test             play the sound now
/postie sound use <number>     choose another sound, from the list of /postie sound
/postie fav add|remove <name>  edit the favorites
/postie fav list               show the favorites


NOTES

Nothing happens before you press a button or type a command.

If Postie cannot place its things, it says so in the chat window, once.
/postie layout shows what went wrong and where everything stands.

If Postie cannot play the sound, it says why in the chat window.
