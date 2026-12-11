# Changelog

All notable changes to Timflake are documented here.

## v0.1.0 — 2026-12-09

### Added
- Hand-in loop for **Winterveil Magic** at Tiny Timflake: one right click starts it; complete,
  reward and talk to him again (ClassicAPI `InteractUnit`), with one slower fallback when his
  window does not come right after the hand-in.
- Stops on a world buff (a known one, or any new buff with at least 30 minutes left), when the
  Snowballs run out, on combat, when another NPC answers or when he stops answering. A right
  click on him goes on; a late reply is picked up from his open progress or reward window.
- Stop line with the reason, hand-ins, duration and rate of the run.
- Snowball refill at the vendor: confirm popup with amount and cost, fills up to 1000 or what the
  normal bags and your money allow, measures the bundle size with one bundle first.
