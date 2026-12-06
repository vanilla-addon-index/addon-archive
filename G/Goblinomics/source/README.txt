Goblinomics 0.8.30-m7 - OctoWoW 1.12 open beta (Interface 11200)
Because you crave the G's.

LIVE AND SAVED DATA
At an auctioneer, Buy shows only the current AH search, never saved scan rows.
The list follows native AH update events; there is no timed server re-search.
Unchanged selection and scrolling stay stable. Missing seller/item metadata gets
brief local rereads, without querying the server. Aged pages are checked against
the actual native buffer at preview and confirmation, without an age-only reload.
After accepted exact payment, the existing client list is used as soon as the
purchased occurrence disappears or the bid changes. Only if the client buffer
fails to reflect the action does one catch-up search wait for native permission.
The current native page stays visible during that catch-up; pending rows cannot
be bought. New terms/categories/pages, another AH visit and failed reads clear the
old display. Every purchase and bid still needs explicit confirmation.
Away from AH, Buy shows the saved price database, explicitly marked historical.
Market and price graphs always describe saved observations, not live supply.

OPEN BETA
Available to all characters, with or without a guild. No character-name
exceptions, guild checks or membership-related suspensions remain.
Existing saved data and all explicit auction confirmations are preserved.

INSTALL AND OPEN
Extract Goblinomics into Interface/AddOns. No other AH addon, pfUI, ClassicAPI,
DLL, account or network service is required. Activate with normal login/reload.
This is the 1.12 build, not Forever. /goblinomics opens the workspace;
/goblinomics ledger opens bookkeeping anywhere; /goblinomics deals opens Deals.
Goblinomics is the main AH at an auctioneer; Settings / ... offers Default AH.

AUCTION HOUSE
Buy: collapsible categories, native filters, four list densities, sorts/groups,
saved searches/shopping and advanced AND/OR/NOT filters. Recipe/tooltip data
is cached on demand. Unknown fields never match, even under NOT.
One-click scans show pages / reported total. Missing owners, partial coverage
and changing pages remain explicit. Cancel/pause stop safely. Successful price
preparation plays the requested double AH sound. Repeated raw scans retire old
market observations without deleting financial records.
Sell groups actual bags (e.g. 60 materials into three 20-stacks). Choose price,
quantity and duration; Create explicitly approves the proposed queue. Each
stack, funds and deposit budget is revalidated; ambiguous outcomes stop without
retry. The loaded owner list is checked locally between stacks; only a cold
AH visit needs an initial owner request. Queue status shows confirmed/planned
counts and unknown outcomes. Buy/bid require individual confirmation.
Historical unknown cancellations stay reviewable but do not block new buys.
Accepted exact payments release the action; item delivery stays unverified.
Unaccepted or unlinked purchase/bid outcomes still require explicit review.
Identical listings can be bought at the chosen row after a full page recheck.
My auctions: right-click a listing for actions. Ctrl-click toggles selection;
Shift-click selects a range in the displayed order. Select same item or all
own auctions from the menu (up to 100). Cancel selected opens a count/item
preview with deposit/cost warnings. One confirmation approves the batch.
Identical own stacks are supported. Each cancellation needs both the server
message and exactly one matching owner-list removal, regardless of row order.
Remaining selected rows are rebound to their current indices before each call;
one catch-up owner request after acceptance if the cache stayed unchanged or
the remaining rows and reported total disagree. A manual My auctions refresh
also requests one fresh owner list when its cached counts disagree. Neither
path treats a partial list as successful cancellation or retries the action.
The current list displays automatically after the cancellation finishes.
An old uncertain cancellation stays recorded but does
not block explicit withdrawal of a freshly observed active own listing.
Stop queue or leave this view to stop after the current action. Uncertain
responses stop without retry; review them before another batch. A reload
never resumes the queue. Returns/fees remain unverified until reconciled.
Market has eight explained strategies, dated observations/history and separate
manual/listed/confirmed gross-sale memory. Listings do not prove demand.
Market -> Deals (also Settings / ...) shows NPC arbitrage, AH resale and DE
scenarios for the captured search page. Set cut %, floor/ceil rounding and
unrecovered fees explicitly; no universal 5%. DE is an owner-estimated net
material value for that exact variant, not a bundled probability database.
Missing data stays unknown; review returns to Buy without purchasing.

FINANCE
Finance opens on Overview: money in, money out, net cash change and this
character's current cash. Twelve category groups show incoming and outgoing
cash separately; click a category for its transactions. Today, last 7 days,
this month, all time/custom dates and character/realm scopes share the ledger.
Recent activity grows with the available space. Review uncategorized opens
the original movements for explicit classification; it never guesses a source.
Transactions, Inventory, Results, Mail and Imports remain separate tabs.
Overview includes transfers and deposits as cash movements, not final fees or
profit. Group-filtered transactions/exports show each whole matching cash
movement, including its original split explanations. Existing data is retained.

Cash flow records actual signed balance changes once, categories/components,
period/character/realm scopes and copyable export. Cash flow is not profit.
Inventory has last-observed bags/bank/mail/alts/active AH, separately labeled;
never sum stale snapshots as simultaneously current stock. Weighted-average
basis preserves rational unknown origin and copper residuals. Blank opening
cost means unknown; actual 0 means known zero. Review other custody before
replacing opening basis. Fully posted accounted stock remains selectable.
Realized net uses confirmed actual sale consideration. Unknown cost gives
unknown profit. Unrealized spread covers priced known-cost quantities before
fees using observations, not live truth. Transfers/crafting record completed
facts only; they do not move, send or craft items. Sale net excludes returned
deposits; cash components explain an existing entry without adding it again.
Finance -> Mail -> AH receipt sender rules can approve genuine no-reply AH
sender/stationery conventions for this character/client. A unique accepted own
buy + matching recorded cash + exact attachment decrease + bag gain within
8 seconds can record receipt cost once. Observe bags/mail first. Partial,
combined, identical, COD or unsupported evidence stays manual. No collection.
A sender rule does not provide authenticated seller-invoice evidence.

NPC VALUES AND IMPORTS
NPC values are one static item-ID lookup; genuine zero differs from unknown.
No vendor history or recurring scans. Save actual values in Inventory -> More
stock actions. Optional ClassicAPI ByID fallback requires independently saved
positive and genuinely unsellable zero samples and explicit matching review.
Only missing values use that adapter. No third-party price database is shipped.
Imports previews already loaded source globals from seven addons. Review,
Apply, repeat unchanged and Undo. Legacy summaries/candidates remain separate
from own prices, cash and sales. Use compatible settings separately creates an
AFP saved local filter or consistent IntensityAH fallback duration; it does
not execute foreign strategies. Undo preserves later edits. Disabled sources
do not expose their saved files automatically in game.

APPEARANCE, STATUS AND STORAGE
WoW and optional pfUI skins, fixed-end native buttons, normal/maximized data
areas and owner artwork. Price tooltips is optional/off initially; methods
are chained. Bottom Status log and Report for testing are local/copyable.
Nothing is sent automatically; no telemetry or chat-history collection.
Cash/corrections/stock/mail/terminal intents archive losslessly in 250-record
chunks. Old rows remain editable/exportable. Target 500 active (up to 750 before
next slice), 50000 records/history; 2000 pools/100 characters, 1000 native mails
per batch, 10000 imported records/retained changes, 20 source and 20 settings
runs. Capacity/precision errors preserve finance and stop visibly, never prune.
SavedVariables save on normal logout/reload, not crash-proof arbitrary writes.
Do not downgrade to 0.7 for ongoing accounting after archives have been made.

ACCEPTANCE LIMITS
New archive/receipt/metadata/vendor behavior is offline-tested, not yet verified
live in 1.12. Neutral/custom fee/duration semantics, structured seller invoices
and unique auction identity remain unverified. Automatic seller/refund/COD/alt/
crafting attribution is unsupported without genuine evidence; explicit Finance
review works. No verified DE distribution or extra translation is supplied.
English fallback is delivered. Full architecture/tests/owner steps/checkpoint
are in HANDOVER.md and docs/COMPLETION_112_080.md in the development repo.
No live trade/mail action or forced reload was performed as a diagnostic.
Public 1.12 beta; Forever conversion remains separate.

BAG HOVER PRICES
Hover an inventory item: Goblinomics adds observed AH low / item and / stack,
observation date and stale/partial labels, plus static NPC sell / item and
for the actual hovered stack. Unknown stays unknown; zero NPC value stays zero.
No automatic AH query, merchant scan or third-party price database is used.
First hover after login can prepare saved local prices; hover again shortly.
Settings > Bag AH / NPC prices toggles this default-on basic view. Optional
Detailed price tooltips controls history/cost/recommendation extras separately.
NPC values include 17703 packaged static item-ID sell values from the installed
pfUI 8.3.0 price list, with existing owner/verified overrides taking priority.
No pfUI or other addon is needed. The seed is not copied into SavedVariables.
Missing IDs may use the verified ClassicAPI provider; absent values stay unknown.

Market history saves in bounded checksummed chunks, read alongside older formats.
Financial records remain separate; corrupt chunks are preserved for review.
History loads in background slices; logout uses a prepared snapshot.
Unfinished save preparation retains prior prices and raw observations.
Accepted purchases refresh the current search automatically after the response drain.
A remaining matching stack is highlighted; each next purchase needs explicit approval.
