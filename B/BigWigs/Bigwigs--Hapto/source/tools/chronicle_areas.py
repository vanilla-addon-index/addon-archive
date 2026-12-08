#!/usr/bin/env python3
"""Measure boss and trash abilities from Chronicle logs, and compare them with
what BigWigs draws (Plugins/Areas.lua).

Chronicle logs (ChronicleCompanion's advanced logging, Interface\\AddOns\\
ChronicleCompanion\\advancedlogging) are one event per line, `ts|EVENT|...`,
ts in milliseconds. This reads:
  UNIT_INFO    ts|UNIT_INFO|guid|isMe|name|...                      unit names
  UNIT_STATE   ts|UNIT_STATE|guid|hp|maxHp|power|maxPower|powerType|map|x|y|z
               written only when the unit changed (moved more than a little),
               so the last line of a unit is where it still is
  UNIT_TARGET  ts|UNIT_TARGET|guid|target                           (a mob's facing)
  SPELL_START  ts|SPELL_START|item|spell|caster|target|flags|castMs|dur|type
  SPELL_GO     ts|SPELL_GO|item|spell|caster|target|flags|hit|missed
  SPELL_DMG    ts|SPELL_DMG|TARGET|CASTER|spell|amount|...           (target first!)
  MISS         ts|MISS|caster|target|spell|missInfo
For every spell a mob (GUID 0xF13...) lands on players it measures:
  - the distance from the caster to each player hit (radius around the caster,
    cone length), and from the cast's target (splash around a target);
  - the angle of each hit 10+ yd out off the caster's facing, taken as the
    direction to the cast's target: cone width, or 180 for behind. For self-cast
    spells (Shadow Flame) the facing is only guessed from the mob's own target and
    shown apart, unjudged: tank swaps make it unreliable;
  - casts, cast time, recast interval per mob, players hit per cast.
Positions are polled once a second, so each hit waits for the units' next
UNIT_STATE and their position at the hit is interpolated (see Hit). Distances are
between unit centres: the server also adds bounding radii, so hits a yard or two
past a spell's radius are normal.

Usage (from the BigWigs folder):
  python tools/chronicle_areas.py report  [logs...] [--zone Onyxia] [--spell 18435,...]
  python tools/chronicle_areas.py compare [logs...]   BigWigs' cast areas vs the logs
  python tools/chronicle_areas.py missing [logs...]   multi-player hits BigWigs doesn't draw
Without logs, every Chronicle_*.txt in D:\\OctoWoW\\CustomData (or --log-dir DIR) whose
name matches --zone. compare and missing give no verdict under 30 samples. Spell names and the client's own radii come from
tools/spell_table.tsv (tools/spell_table.ps1).
"""

import argparse
import glob
import math
import os
import re
import sys
from collections import defaultdict, deque

HERE = os.path.dirname(os.path.abspath(__file__))
BIGWIGS = os.path.dirname(HERE)
DEFAULT_LOGS = r"D:\OctoWoW\CustomData"

HIT_WINDOW_MS = 4000      # hits counted for a cast up to this long after its SPELL_GO
# Angles only for players this far from the caster: closer in, a big mob's own size
# (Onyxia's is several yards) turns a hit beside its flank into a wide angle.
ANGLE_MIN_YD = 10
POLL_MS = 1000            # ChronicleCompanion polls positions once a second (positionInterval)
RAID_WIDE_YD = 50         # missing: spells reaching this far hit the whole room
MIN_SAMPLES = 30         # compare: fewer hits than this get no verdict (a few odd positions decide it)


# --- spell table ---------------------------------------------------------------

def load_spells():
    """id -> (name, rank, [radius1..3] as floats or None)"""
    spells = {}
    path = os.path.join(HERE, "spell_table.tsv")
    if not os.path.exists(path):
        return spells
    with open(path, encoding="utf-8") as f:
        for line in f:
            if line.startswith("#"):
                continue
            p = line.rstrip("\n").split("\t")
            if len(p) < 6:
                continue
            radii = [float(x) if x else None for x in p[3:6]]
            spells[int(p[0])] = (p[1], p[2], radii)
    return spells


def spell_label(spells, sid):
    s = spells.get(sid)
    if not s:
        return str(sid)
    return s[0] + (" (" + s[1] + ")" if s[1] else "")


def client_radius(spells, sid):
    s = spells.get(sid)
    if not s:
        return None
    r = [x for x in s[2] if x]
    return max(r) if r else None


# --- hits ----------------------------------------------------------------------

def dist(a, b):
    if a is None or b is None or a[3] != b[3]:
        return None
    return math.sqrt((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2)


class Hit:
    """One hit, measured once the units' positions at its time are known.

    Positions are polled once a second and written only after a move of half a
    yard, so the last UNIT_STATE before a hit can be a second old: a running player
    up to ~7 yd from where he was hit. The hit waits for each unit's next
    UNIT_STATE: within a poll of the hit, the position at the hit is interpolated
    between the two; with none, the unit had not moved and its last one is right."""

    __slots__ = ("sid", "ts", "cast", "victim", "prev", "at", "done")

    def __init__(self, sid, ts, cast, victim):
        self.sid, self.ts, self.cast, self.victim = sid, ts, cast, victim
        self.prev = {}   # role -> last position before the hit: v victim, c caster, t cast target
        self.at = {}     # role -> position at the hit, once known
        self.done = False

    def place(self, role, new):
        """`new`: the unit's first UNIT_STATE after the hit"""
        if role in self.at or self.done:
            return
        old = self.prev.get(role)
        if old is None or old[3] != new[3]:
            self.at[role] = new if new[4] - self.ts <= 300 else None
            return
        if new[4] - self.ts > POLL_MS + 300:
            self.at[role] = old   # no move for a whole poll after the hit
            return
        # it was at `old` until at most a poll before `new`
        t0 = max(old[4], new[4] - POLL_MS)
        if self.ts <= t0:
            self.at[role] = old
        elif new[4] <= t0:
            self.at[role] = new
        else:
            k = float(self.ts - t0) / (new[4] - t0)
            self.at[role] = (old[0] + (new[0] - old[0]) * k, old[1] + (new[1] - old[1]) * k,
                             old[2] + (new[2] - old[2]) * k, new[3], self.ts)

    def finish(self, stats):
        if self.done:
            return
        self.done = True
        for role, old in self.prev.items():
            if role not in self.at:
                self.at[role] = old   # no newer UNIT_STATE: it had not moved
        st = stats[self.sid]
        vp, cp, tp = self.at.get("v"), self.at.get("c"), self.at.get("t")
        d = dist(cp, vp)
        if d is not None:
            st.d_caster.append(d)
        if self.cast is None:
            return
        if self.cast[1] != self.victim:
            dt = dist(self.cast[2], vp)
            if dt is not None:
                st.d_target.append(dt)
            dn = dist(tp, vp)
            if dn is not None:
                st.d_target_now.append(dn)
        # angle off the facing (caster -> its target at the cast), from the caster now
        fp = self.cast[3]
        if cp and fp and vp and fp[3] == cp[3] == vp[3]:
            fx, fy = fp[0] - cp[0], fp[1] - cp[1]
            vx, vy = vp[0] - cp[0], vp[1] - cp[1]
            if (fx or fy) and (vx * vx + vy * vy) >= ANGLE_MIN_YD * ANGLE_MIN_YD:
                a = math.degrees(abs(math.atan2(fx * vy - fy * vx, fx * vx + fy * vy)))
                (st.angle if self.cast[4] else st.angle_guess).append(a)


# --- statistics ----------------------------------------------------------------

def pct(values, q):
    if not values:
        return None
    v = sorted(values)
    k = (len(v) - 1) * q
    lo, hi = int(math.floor(k)), int(math.ceil(k))
    return v[lo] + (v[hi] - v[lo]) * (k - lo)


def fmt(x, digits=1):
    return "-" if x is None else ("%." + str(digits) + "f") % x


def spread(values, digits=1):
    """'min / median / p95 / max (n)'"""
    if not values:
        return "-"
    return "%s / %s / %s / %s (%d)" % (fmt(min(values), digits), fmt(pct(values, 0.5), digits),
                                      fmt(pct(values, 0.95), digits), fmt(max(values), digits), len(values))


# --- log reading ---------------------------------------------------------------

def is_player(g):
    return g.startswith("0x0000")


def is_mob(g):
    return g.startswith("0xF13")


class SpellStats:
    def __init__(self):
        self.casters = set()           # mob names
        self.casts = 0                 # SPELL_GO by mobs
        self.cast_ms = []              # SPELL_START cast times
        self.recast = []               # seconds between two SPELL_GO of the same mob
        self.per_cast = []             # distinct players hit per SPELL_GO
        self.hits = 0
        self.d_caster = []             # yards from the caster to each player hit
        self.d_target = []             # yards from where the cast's target stood at the cast
        self.d_target_now = []         # yards from where the cast's target is at the hit
        self.angle = []                # degrees off the caster's facing (toward the cast's target), 0-180
        self.angle_guess = []          # the same for self-cast spells, facing taken from the
                                       # mob's target: tank swaps make it unreliable
        self.delay = []                # seconds from SPELL_GO to the hit
        self.first_start = []          # seconds from the mob entering combat to its first START of it
        self.first_go = []             # ... to its first SPELL_GO of it
        self.files = set()


class Reader:
    def __init__(self, spells, any_caster=()):
        self.spells = spells
        self.stats = defaultdict(SpellStats)   # spell id -> stats
        self.zones = set()
        # spells measured whoever casts them, players too (Living Bomb's explosion
        # is cast by the bombed player); the others only when a mob casts them
        self.any_caster = set(any_caster)

    def counts(self, caster, sid):
        return is_mob(caster) or sid in self.any_caster

    def read(self, path):
        names = {}          # guid -> name
        pos = {}            # guid -> (x, y, z, map, ts of that UNIT_STATE)
        target = {}         # mob guid -> its current target guid
        last_go = {}        # (caster, spell) -> ts
        # A cast is tracked from its START (the target's spot then, and where the mob
        # faces) to its GO; hits belong to the last GO. Kept apart because a mob may
        # START the next cast before the last one's hits land (Onyxia's Fireballs).
        started = {}        # (caster, spell) -> (ts, target guid, target pos, facing point)
        went = {}           # (caster, spell) -> (ts, target guid, target pos, facing point) of the last GO
        open_cast = {}      # (caster, spell) -> set of players hit for its last GO
        # hits wait for the next UNIT_STATE of the units they involve (see Hit)
        waiting = defaultdict(list)   # guid -> [(hit, role)]
        pending = deque()             # hits in log order, settled once a poll has passed
        in_combat = {}      # mob guid -> ts it entered combat (UNIT_COMBAT 1)
        firsts = set()      # (guid, spell, "start"/"go") already seen since it entered combat
        last_hit = {}       # (spell, victim) -> ts: one hit when a spell logs damage and aura together
        base = os.path.basename(path)

        def close_cast(key):
            hit = open_cast.pop(key, None)
            if hit is not None:
                self.stats[key[1]].per_cast.append(len(hit))

        def settle_before(ts):
            while pending and pending[0].ts < ts:
                pending.popleft().finish(self.stats)

        with open(path, encoding="utf-8", errors="replace") as f:
            for line in f:
                p = line.rstrip("\n").split("|")
                if len(p) < 3:
                    continue
                ev = p[1]
                if ev == "UNIT_STATE":
                    if len(p) >= 12 and p[9]:
                        try:
                            ts = int(p[0])
                            new = (float(p[9]), float(p[10]), float(p[11]), p[8], ts)
                        except ValueError:
                            continue
                        g = p[2]
                        for hit, role in waiting.pop(g, ()):
                            hit.place(role, new)
                        pos[g] = new
                        settle_before(ts - POLL_MS - 300)
                elif ev == "UNIT_INFO":
                    if len(p) > 4:
                        names[p[2]] = p[4]
                elif ev == "UNIT_TARGET":
                    target[p[2]] = p[3] if len(p) > 3 else ""
                elif ev == "ZONE_INFO":
                    self.zones.add(p[2])
                elif ev == "UNIT_COMBAT":
                    g = p[2]
                    if len(p) > 3 and p[3] == "1":
                        if g not in in_combat:
                            in_combat[g] = int(p[0])
                            for k in [k for k in firsts if k[0] == g]:
                                firsts.discard(k)
                    else:
                        in_combat.pop(g, None)
                elif ev == "DEATH":
                    in_combat.pop(p[2], None)
                elif ev in ("SPELL_START", "SPELL_GO"):
                    if len(p) < 6:
                        continue
                    caster = p[4]
                    try:
                        sid, ts = int(p[3]), int(p[0])
                    except ValueError:
                        continue
                    if not self.counts(caster, sid):
                        continue
                    key = (caster, sid)
                    # time from the pull (this mob entering combat) to its first cast
                    pulled = in_combat.get(caster)
                    kind = "start" if ev == "SPELL_START" else "go"
                    if pulled is not None and (caster, sid, kind) not in firsts:
                        firsts.add((caster, sid, kind))
                        (self.stats[sid].first_start if kind == "start"
                         else self.stats[sid].first_go).append((ts - pulled) / 1000.0)
                    tgt = p[5]
                    # the cast's target and the direction the mob faces: the cast's
                    # own target unless it is the mob itself, else the mob's target
                    face = tgt if tgt and tgt != caster and tgt != "0" else target.get(caster, "")
                    # 5th: is the facing the cast's own target (sure) or the mob's
                    # target at the time (a guess: tank swaps, taunts)?
                    now = (ts, tgt, pos.get(tgt), pos.get(face), face == tgt)
                    if ev == "SPELL_START":
                        started[key] = now
                    else:
                        s = started.pop(key, None)
                        # an instant cast has no START: its spot and facing are taken now
                        went[key] = s if s and ts - s[0] < 10000 else now
                    st = self.stats[sid]
                    st.casters.add(names.get(caster, caster))
                    st.files.add(base)
                    if ev == "SPELL_START":
                        try:
                            ms = int(p[7])
                            if ms > 0:
                                st.cast_ms.append(ms)
                        except (ValueError, IndexError):
                            pass
                    else:
                        st.casts += 1
                        if key in last_go:
                            st.recast.append((ts - last_go[key]) / 1000.0)
                        last_go[key] = ts
                        close_cast(key)
                        open_cast[key] = set()
                elif ev in ("SPELL_DMG", "MISS", "AURA_CAST"):
                    # damage, a resist / immune, or a debuff landing (fears do no damage)
                    if len(p) < 5:
                        continue
                    try:
                        if ev == "SPELL_DMG":
                            victim, caster, sid = p[2], p[3], int(p[4])
                        elif ev == "MISS":
                            caster, victim, sid = p[2], p[3], int(p[4])
                        else:
                            sid, caster, victim = int(p[2]), p[3], p[4]
                        ts = int(p[0])
                    except ValueError:
                        continue
                    if not is_player(victim) or not self.counts(caster, sid):
                        continue
                    # one hit per player and spell: an aura logs a line per effect, and
                    # a spell that damages and debuffs logs both
                    seen = last_hit.get((sid, victim))
                    last_hit[(sid, victim)] = ts
                    if seen is not None and ts - seen < 100:
                        continue
                    key = (caster, sid)
                    st = self.stats[sid]
                    st.hits += 1
                    st.casters.add(names.get(caster, caster))
                    st.files.add(base)
                    go = last_go.get(key)
                    cast = None
                    if go is not None and ts - go <= HIT_WINDOW_MS:
                        st.delay.append((ts - go) / 1000.0)
                        if key in open_cast:
                            open_cast[key].add(victim)
                        cast = went.get(key)
                    hit = Hit(sid, ts, cast, victim)
                    roles = [("v", victim), ("c", caster)]
                    if cast and cast[1] and cast[1] != victim:
                        roles.append(("t", cast[1]))
                    for role, g in roles:
                        hit.prev[role] = pos.get(g)
                        waiting[g].append((hit, role))
                    pending.append(hit)
        for hit in pending:
            hit.finish(self.stats)
        for key in list(open_cast):
            close_cast(key)


def log_files(args):
    if args.logs:
        files = []
        for a in args.logs:
            files.extend(glob.glob(a) if any(c in a for c in "*?[") else [a])
        return files
    pattern = os.path.join(args.log_dir, "Chronicle_*.txt")
    files = sorted(glob.glob(pattern))
    if args.zone:
        z = args.zone.replace(" ", "").replace("'", "").lower()
        files = [f for f in files if z in os.path.basename(f).replace("'", "").lower()]
    return files


def read_logs(args, spells):
    files = log_files(args)
    if not files:
        sys.exit("no Chronicle logs found (--logs DIR, --zone, or give the files)")
    # spells asked for by id are measured whoever casts them (players included)
    ids = [int(x) for x in args.spell.split(",")] if getattr(args, "spell", None) else ()
    reader = Reader(spells, ids)
    for i, path in enumerate(files):
        print("reading %d/%d %s" % (i + 1, len(files), os.path.basename(path)), file=sys.stderr)
        reader.read(path)
    return reader, files


# --- BigWigs side --------------------------------------------------------------

def bigwigs_cast_areas():
    """castSpells of Plugins/Areas.lua: id -> dict(name, shape, radius, angle, rotation, how)"""
    path = os.path.join(BIGWIGS, "Plugins", "Areas.lua")
    text = open(path, encoding="utf-8", errors="replace").read()
    m = re.search(r"\nlocal castSpells = \{(.*?)\n\}", text, re.S)
    out = {}
    if not m:
        return out
    block = m.group(1)
    for e in re.finditer(r"\[(\d+)\] = \{ name = \"([^\"]+)\"(.*?)(?=\n\t(?:\[\d+\]|--)|\Z)", block, re.S):
        body = e.group(3)

        def num(k):
            v = re.search(r"\b" + k + r" = (-?[\d.]+)", body)
            return float(v.group(1)) if v else None
        shape = re.search(r'shape = "(\w+)"', body)
        # where the shape is centred: the spot where the target stood when the cast
        # began (Flamestrike, Lava Bomb), the target itself (Fireball splash), or the caster
        if re.search(r"\b(atCasterTarget|atTargetFor)\b", body):
            how = "spot"
        elif re.search(r"\bonTarget\b", body):
            how = "target"
        else:
            how = "caster"
        out[int(e.group(1))] = dict(name=e.group(2), shape=shape.group(1) if shape else "circle",
                                    radius=num("radius"), angle=num("angle"),
                                    rotation=num("rotation") or 0.0, how=how)
    return out


def bigwigs_known_ids():
    """Every spell id BigWigs mentions in Areas.lua, the raid modules or the areas notes."""
    ids = set()
    paths = [os.path.join(BIGWIGS, "Plugins", "Areas.lua"),
             os.path.join(BIGWIGS, "documentation", "AREAS_TODO.md")]
    paths += glob.glob(os.path.join(BIGWIGS, "Raids", "**", "*.lua"), recursive=True)
    for path in paths:
        if os.path.exists(path):
            for n in re.findall(r"(?<![\w.])(\d{4,6})(?![\w.])", open(path, encoding="utf-8", errors="replace").read()):
                ids.add(int(n))
    return ids


# --- commands ------------------------------------------------------------------

def print_spell(spells, sid, st, drawn=None):
    print("%s [%d]  by %s" % (spell_label(spells, sid), sid, ", ".join(sorted(st.casters))[:90]))
    cr = client_radius(spells, sid)
    print("  client radius %s yd; casts %d, hits on players %d, logs %d"
          % (fmt(cr), st.casts, st.hits, len(st.files)))
    if st.cast_ms:
        print("  cast time (s)          %s" % spread([m / 1000.0 for m in st.cast_ms], 2))
    if st.first_start:
        print("  first START after pull %s" % spread(st.first_start, 1))
    if st.first_go:
        print("  first cast after pull  %s" % spread(st.first_go, 1))
    if st.recast:
        print("  recast, same mob (s)   %s" % spread([r for r in st.recast if r < 120], 1))
    if st.per_cast:
        print("  players hit per cast   %s" % spread(st.per_cast, 0))
    if st.delay:
        print("  hit after cast (s)     %s" % spread(st.delay, 2))
    print("  from caster (yd)       %s" % spread(st.d_caster))
    if st.d_target:
        print("  from target at cast    %s" % spread(st.d_target))
    if st.d_target_now:
        print("  from target at hit     %s" % spread(st.d_target_now))
    if st.angle:
        print("  off facing (deg)       %s" % spread(st.angle, 0))
    if st.angle_guess:
        print("  off facing, guessed    %s  (self-cast: facing from the mob's target)" % spread(st.angle_guess, 0))
    if drawn:
        print("  BigWigs draws          %s" % describe_drawn(drawn))


def describe_drawn(d):
    s = "%s %s yd" % (d["shape"], fmt(d["radius"], 0))
    if d["shape"] == "cone" and d["angle"]:
        s += " %d deg" % d["angle"]
        if d["rotation"]:
            s += " turned %d" % d["rotation"]
    s += ", around " + {"spot": "where the target stood at the cast", "target": "the cast's target",
                        "caster": "the caster"}[d["how"]]
    return s


def selected(args, reader):
    want = set(int(x) for x in args.spell.split(",")) if args.spell else None
    for sid, st in reader.stats.items():
        if want is not None and sid not in want:
            continue
        if want is None and st.hits < args.min_hits:
            continue
        if args.caster and not any(args.caster.lower() in c.lower() for c in st.casters):
            continue
        yield sid, st


def cmd_report(args, spells):
    reader, files = read_logs(args, spells)
    drawn = bigwigs_cast_areas()
    rows = sorted(selected(args, reader), key=lambda kv: -kv[1].hits)
    print("%d logs, zones: %s\n" % (len(files), ", ".join(sorted(reader.zones))))
    for sid, st in rows:
        print_spell(spells, sid, st, drawn.get(sid))
        print()


def cmd_timings(args, spells):
    """One line per spell the matching mobs cast: for checking a module's timers."""
    reader, files = read_logs(args, spells)
    want = args.caster.lower() if args.caster else None
    rows = []
    for sid, st in reader.stats.items():
        if not st.casts and not st.first_start:
            continue
        if want and not any(want in c.lower() for c in st.casters):
            continue
        rows.append((spell_label(spells, sid), sid, st))
    print("%d logs. Seconds; 'a-b ~m (n)' = min-max, median, samples. Pull = the caster entering combat.\n" % len(files))
    print("%-34s %-22s %-26s %-26s %-28s %s" % ("spell", "casters", "first START", "first cast", "recast (same mob)", "cast"))

    def rng(v):
        if not v:
            return "-"
        return "%.1f-%.1f ~%.1f (%d)" % (min(v), max(v), pct(v, 0.5), len(v))
    for name, sid, st in sorted(rows, key=lambda r: r[0]):
        recast = [r for r in st.recast if r < 180]
        cast = "%.1f" % pct([m / 1000.0 for m in st.cast_ms], 0.5) if st.cast_ms else "-"
        print("%-34s %-22s %-26s %-26s %-28s %s" % (("%s [%d]" % (name, sid))[:34], ", ".join(sorted(st.casters))[:22],
                                                   rng(st.first_start), rng(st.first_go), rng(recast), cast))


def cmd_compare(args, spells):
    reader, files = read_logs(args, spells)
    drawn = bigwigs_cast_areas()
    print("%d logs. BigWigs cast areas (Plugins/Areas.lua castSpells) against the hits measured.\n"
          "Distances are between unit centres: up to ~2 yd past a radius is the units' size.\n" % len(files))
    for sid in sorted(drawn, key=lambda i: drawn[i]["name"]):
        d = drawn[sid]
        st = reader.stats.get(sid)
        if not st or not st.hits:
            continue
        values = {"spot": st.d_target, "target": st.d_target_now, "caster": st.d_caster}[d["how"]]
        print("%s [%d]: draws %s" % (d["name"], sid, describe_drawn(d)))
        verdict = []
        if values and d["radius"]:
            p95, top = pct(values, 0.95), max(values)
            print("  hits from %s (yd): %s" % ({"spot": "the target's spot at the cast", "target": "the target",
                                                 "caster": "the caster"}[d["how"]], spread(values)))
            if len(values) < MIN_SAMPLES:
                verdict.append("radius: too few hits to judge")
            elif p95 > d["radius"] + 2:
                verdict.append("HITS OUTSIDE: 95%% of hits within %.1f yd, drawn %.0f" % (p95, d["radius"]))
            elif top < d["radius"] * 0.7 and len(values) >= 20:
                verdict.append("larger than needed: no hit past %.1f yd, drawn %.0f" % (top, d["radius"]))
            else:
                verdict.append("radius ok")
        elif d["radius"]:
            verdict.append("no measurable hit (the damage may use another spell id: try report --caster)")
        if d["shape"] == "cone" and d["angle"] and st.angle_guess and not st.angle:
            print("  off facing, guessed (deg): %s" % spread(st.angle_guess, 0))
            verdict.append("angle: self-cast, facing only guessed from the mob's target; not judged")
        if d["shape"] == "cone" and d["angle"] and st.angle:
            half = d["angle"] / 2.0
            want = st.angle if not d["rotation"] else [180 - a for a in st.angle]
            print("  off %s (deg): %s" % ("facing" if not d["rotation"] else "straight behind", spread(want, 0)))
            p95 = pct(want, 0.95)
            if len(want) < MIN_SAMPLES:
                verdict.append("angle: too few hits 10+ yd out to judge")
            elif p95 > half + 5:
                verdict.append("CONE TOO NARROW: 95%% of hits within %.0f deg of its axis, drawn +-%.0f" % (p95, half))
            elif len(want) >= 20 and max(want) < half * 0.6:
                verdict.append("cone wider than needed: no hit past %.0f deg, drawn +-%.0f" % (max(want), half))
            else:
                verdict.append("angle ok")
        cr = client_radius(spells, sid)
        if cr and d["radius"] and abs(cr - d["radius"]) > 0.5:
            verdict.append("client radius %.0f yd" % cr)
        if verdict:
            print("  -> " + "; ".join(verdict))
        print()


def cmd_missing(args, spells):
    reader, files = read_logs(args, spells)
    known = bigwigs_known_ids()
    rows = []
    for sid, st in reader.stats.items():
        if sid in known or st.casts < args.min_casts or not st.per_cast:
            continue
        cr = client_radius(spells, sid)
        if cr and cr >= RAID_WIDE_YD and not args.raid_wide:
            continue   # the whole room: nothing to dodge, nothing to draw
        avg = sum(st.per_cast) / float(len(st.per_cast))
        if avg >= args.min_players:
            rows.append((avg * st.casts, sid, st, avg))
    rows.sort(key=lambda r: -r[0])
    print("%d logs. Mob spells hitting %.0f+ players a cast on average, %d+ casts, not mentioned\n"
          "anywhere in BigWigs (Areas.lua, raid modules, AREAS_TODO.md)%s:\n"
          % (len(files), args.min_players, args.min_casts,
             "" if args.raid_wide else "; raid-wide ones (client radius %d+ yd) left out, --raid-wide" % RAID_WIDE_YD))
    for _, sid, st, avg in rows[: args.limit]:
        print_spell(spells, sid, st)
        print()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["report", "compare", "missing", "timings"])
    ap.add_argument("logs", nargs="*", help="log files or globs (default: --log-dir filtered by --zone)")
    ap.add_argument("--log-dir", default=DEFAULT_LOGS)
    ap.add_argument("--zone", help="part of the zone in the file names, e.g. Onyxia, BlackwingLair")
    ap.add_argument("--spell", help="comma-separated spell ids (report)")
    ap.add_argument("--caster", help="part of a caster's name (report)")
    ap.add_argument("--min-hits", type=int, default=20, help="report: spells with at least this many hits")
    ap.add_argument("--min-casts", type=int, default=5, help="missing: at least this many casts")
    ap.add_argument("--min-players", type=float, default=3, help="missing: players hit per cast on average")
    ap.add_argument("--limit", type=int, default=25, help="missing: at most this many spells")
    ap.add_argument("--raid-wide", action="store_true", help="missing: also spells with a client radius of 50+ yd")
    args = ap.parse_args()
    spells = load_spells()
    if not spells:
        print("tools/spell_table.tsv missing: spells shown by id only (run tools/spell_table.ps1)", file=sys.stderr)
    {"report": cmd_report, "compare": cmd_compare, "missing": cmd_missing, "timings": cmd_timings}[args.command](args, spells)


if __name__ == "__main__":
    main()
