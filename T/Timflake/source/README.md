# Timflake

Hands in the repeatable Winter Veil quest **Winterveil Magic** at **Tiny Timflake** in one go, for
**TurtleWoW / WoW 1.12.1 (Vanilla)**.

One right click on him starts it. After that the addon completes the quest, takes the reward and
talks to him again, snowball after snowball, until the world buff shows up. A thousand snowballs
take about three minutes this way, compared with a thousand clicks without it. At the Winter Veil vendor it
also offers to fill your bags back up to 1000 Snowballs.

<img src="screenshots/timflake.png" alt="Tiny Timflake: Yes, that's exactly what I need! More snow, give me more!" width="100%">

*Tiny Timflake, a few hundred snowballs into a run.*

## What's new — v0.1.0 · 2026-12-09

- **First release.** Hand-in loop at Tiny Timflake that stops on the world buff, and a
  Snowball refill at the vendor with a confirm popup.

## Screenshots

| Snowball refill at the vendor | Quark, the Snowball vendor |
| :---: | :---: |
| <img src="screenshots/refill-popup.png" alt="Fill up Snowballs: buy 795, then 1000 in your bags. 1g 59s. Buy / Cancel" width="100%"> | <img src="screenshots/quark.png" alt="Quark, Winter Veil Vale" width="60%"> |

The popup tells you how many Snowballs it would buy, how many you would then have in your bags and
what that costs. Nothing is bought until you click **Buy**.

## Features

**The hand-in loop**: right-click Tiny Timflake once. While you have Snowballs, the addon then

1. completes **Winterveil Magic**,
2. takes the reward and closes the window,
3. talks to him again and starts the next hand-in.

When it stops, it prints one line with the reason, how many it handed in, how long that took and
the rate, for example `no Snowballs left (1000 handed in, 3:09, 5.3/s)`.

**It stops on its own** when

- **the world buff appears**: a known world buff, or any new buff with at least 30 minutes left,
  announced in chat with its name and duration;
- **the Snowballs run out**;
- **you enter combat**;
- **another NPC answers** (you clicked someone else);
- **he stops answering**, usually because you walked out of reach.

To go on after a stop, right-click him again. If the server sends a reply late, the addon picks up
from the progress or reward window that is still open.

**Snowball refill**: at a merchant that sells Snowballs (Quark in Winter Veil Vale) a native confirm
popup offers to buy up to **1000 Snowballs**. If your normal bags or your money don't allow that
many, it offers as many as they do. It buys one bundle first to measure how many Snowballs a bundle
gives, then buys in batches of ten. It stops when you close the merchant, on an error, or when the
server stops answering.

**Nothing else**: no slash commands, no saved settings, no options. At any other NPC or quest the
addon does nothing.

## Requirements

- **ClassicAPI** for the loop. Talking to Tiny Timflake again after each reward uses its
  `InteractUnit`. Without ClassicAPI the addon still completes the quest and takes the reward
  for you, but each hand-in needs your own right click on him.
- The Snowball refill needs nothing extra.

## Installation

Copy the `Timflake` folder into `Interface\AddOns\` and enable it at character select, or install
it through the launcher from this repository.

## License

MIT, see [LICENSE](LICENSE).
