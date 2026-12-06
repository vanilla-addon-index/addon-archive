# Changelog

## 2.1.2 - 2026-11-18

- Fix the Soul Bag options page calling ClassicAPI's OnRefresh callback without its panel argument during live refresh. Keep ShardCap's status helper separate from ClassicAPI's callbacks.

## 2.1.1 - 2026-11-06

- Reuse ClassicAPI's item-info buffer during bag scans, with compatibility for older builds.
- Use a count-only scan for status text instead of allocating sorting records.
- Stop the current pass when ClassicAPI refuses to send a move request. Do not report or track it as sent; later bag events can retry.
- Describe move and merge notifications as requests, since the server confirms them asynchronously.
- Shard deletion, sorting priorities, and soul-bag reserve rules are unchanged.
