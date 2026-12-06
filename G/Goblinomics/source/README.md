# Goblinomics

**Because you crave the G's.**

![Goblinomics — Auction House assistant and economy addon](.assets/goblinomics_ad.png)

Standalone Auction House and economy addon for the **regular OctoWoW 1.12 client** (Interface 11200). Current version: **0.8.30-m7 — open beta**.

## Download and install

[**Download Goblinomics 0.8.30-m7**](https://octowow.st/git/vibraloop/Goblinomics/releases/download/v0.8.30-m7/Goblinomics-0.8.30-m7.zip) · [All releases](https://octowow.st/git/vibraloop/Goblinomics/releases)

1. Download the named **Goblinomics-0.8.30-m7.zip** release attachment.
2. Extract its **Goblinomics** folder into your game's **Interface/AddOns** folder.
3. Enable Goblinomics, then restart the client or use `/reload` when no auction operation is running.

The repository also contains the addon source at its root. If installing a source archive, name the extracted folder **Goblinomics** and make sure **Goblinomics.toc** is directly inside it.

## Features

- Auction search with a collapsible category tree, rarity/level/usability filters and multiple icon/list views.
- Buying, bidding, My auctions/My bids, multi-selection and queued auction cancellation.
- Inventory selection, partial-stack preparation and posting queues for multiple stacks.
- Full and targeted scans with page progress, bounded saved price history and status reports.
- Observed AH and NPC sell prices in inventory tooltips, with Smart Pricing and partial-stack proposals.
- Price graphs for **7, 14 or 31 days**, per item or per stack, with dated median/range details.
- Cash-flow overview, transactions, observed inventory, cost accounting and reconciliation tools.
- Native WoW styling, optional pfUI appearance and clear persistent selection highlights.

No Auctionator, Auctioneer, aux or pfUI dependency. **Open to everyone**, including characters without a guild. There is no guild or character-name lock.

At an auctioneer, Buy uses the native live search. Away from AH, the database and graphs contain scan observations, not guaranteed live supply or confirmed sales. Graphs retain the latest saved snapshot per day; missing days stay empty. Unknown costs and unsupported fee/invoice information remain explicit. This remains a beta: report issues with the built-in status report after reviewing its contents.

## Latest changes

- Buying at an auctioneer follows the live client list. No timed full-list re-search or saved-scan fallback.
- Native auction updates redraw prices and rows while preserving unchanged selection and scrolling.
- After accepted payment, reuse the updated client list; only a delayed unchanged buffer needs one catch-up search.
- Late seller names fill in automatically. Each purchase and bid still needs explicit confirmation.
- Away from AH, browse the saved database with a clear historical label. Market graphs always show saved observations.

Offline verification: **880 Lua cases on each of two Lua 5.0.3 runtimes**, 52 syntax-checked runtime Lua files and a deterministic 60-file addon package. The owner has supplied native chart screenshots; offline checks do not replace in-game beta testing.

## Credits

Developed by **Apollyx**.

Respect goes to:

- **OctoWow**
- **Praxis for all his dedicated work**
- **ThunderClan Warriors**

Bundled data notices are included in [NOTICES.txt](NOTICES.txt).
