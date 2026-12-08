!!PerfLog - performance diagnostics for WoW 1.12 (vanilla / Turtle WoW)
========================================================================

INSTALL
Source: https://octowow.st/git/Hapto/PerfLog
Copy the files into Interface\AddOns\!!PerfLog. The folder must be named !!PerfLog or WoW won't load it.

HOW TO USE
1. Play normally (raid, battleground, city...). The addon records everything by itself.
2. Drop a marker whenever you feel a slowdown:  /perflog mark lag on pull
3. After the session (no need to quit the game), open
   Interface\AddOns\!!PerfLog\Viewer\PerfLogViewer.html in your web browser
   and drop the file  <WoW folder>\CustomData\PerfLog_<Character>_<Realm>_<date>_<client>.log
   onto it. There is one file per client session (login or /reload); you can drop
   several files and switch between them with the list at the top right.

REQUIREMENTS
- nampower (WriteCustomFile) to write the log file continuously.
  Without nampower the log goes to the SavedVariables instead
  (WTF\Account\<account>\SavedVariables\!!PerfLog.lua, written on logout or /reload),
  and the viewer can read that file too.
- Optional: SuperWoW, ClassicAPI and WeirdUtils versions are recorded when present.
- Optional: ducielperf 0.3.0+ gives exact Lua allocations per addon (see below).

MINIMAP BUTTON AND PANEL
The pocket-watch button on the minimap:
  left-click   opens the PerfLog panel
  right-click  adds a "lag" marker to the log (to find the moment in the viewer)
  drag         moves the button around the minimap
The panel has the settings (logging, profiling, ducielperf tracking, memory
snapshots, hitch threshold, profile window, minimap button), a marker box and
buttons for the commands below, and a summary of the current session refreshed
every 2 seconds: the likely issues (frequent hitches, long garbage collections,
addons that use a lot of CPU or create a lot of garbage, freeze reports, ducielperf
features that are off), FPS, hitches by cause, GC, the top addons and the last
hitches. Escape or the X closes it; nothing runs while it is closed.

COMMANDS (/perflog or /plog)
  /perflog               status (file, memory, number of hitches)
  /perflog ui            open / close the panel
  /perflog minimap       show / hide the minimap button
  /perflog mark <text>   add a marker to the log
  /perflog top           live top 10 of the most expensive addons / handlers
  /perflog flush         write the log to disk now
  /perflog off | on      stop / resume logging
  /perflog profile off   turn per-addon profiling off (lighter; keeps FPS/GC/hitches)
  /perflog alloc on|off  exact per-addon allocation tracking (ducielperf; on by default)
  /perflog fs on|off     read ducielperf's engine frame counters (on by default;
                         "off" only stops PerfLog reading them, the DLL keeps counting)
  /perflog mem           Lua memory held by each addon after a collection, top 10 in chat
                         (ClassicAPI; out of combat)
  /perflog hitch 60      hitch threshold in ms (default 60)
  /perflog window 30     per-addon measurement interval in seconds (default 30)
  /perflog gc            force a garbage collection and measure how long it takes
  /perflog trace on|off  debug: write each load step to CustomData\PerfLog_loadtrace.txt
                         at once (to find what froze a load). Off by default: it costs
                         a file write at every addon load.

WHAT IS MEASURED
- FPS, worst frame of each second, frames > 33/50/100 ms, latency, Lua memory, GC.
- Every hitch (frame longer than the threshold) with its likely cause: the guilty
  Lua handler, a garbage collection, or a non-Lua cause (rendering, disk, network).
- For each addon and each OnEvent/OnUpdate/OnShow/OnHide handler: exclusive CPU
  time, number of calls, Lua memory allocated, garbage collections triggered.
- How often each event fires and how many handlers it wakes up.
- With ducielperf: exact Lua memory allocated by each addon (every allocation,
  including those made inside game API calls and by handlers PerfLog does not
  wrap), and for each hitch the addons that allocated the most in the second
  before it. PerfLog switches the DLL's tracking on at load if it is not on yet.
- With ducielperf 0.4.0+: time spent each second in disk/MPQ reads, decompression,
  model and texture loading and server packets, and the same counters for the
  slow frame of each hitch, so "Not Lua" hitches get a cause. When the DLL's
  freeze watchdog writes a report (Logs\ducielperf_freezes.log), a marker is
  added to the timeline. PerfLog never switches the watchdog or the counting off.
- With ducielperf 0.4.1+: exact Lua garbage collection figures (number of
  collections, time spent collecting, bytes freed, bytes allocated) for each
  second and each hitch, instead of guessing collections from drops of
  gcinfo(). Without the DLL the old estimate is used.
- With ducielperf 0.5.0+: long strings (table.concat, string.format, gsub...)
  are built without garbage. PerfLog notes it in the header (strbuf) and logs
  how many strings over 512 bytes were built per window. Allocation and GC
  figures from before 0.5.0 are not comparable with newer ones.
- With ducielperf 0.7.0+: how many garbage collections were deferred during
  each boss fight (they then run right after combat).
- With ducielperf 0.8.0+: whether the DLL's fast frame raising is active (header
  frameLevel), and at each loading screen and /perflog mem its totals (calls,
  worst time, frames in the list). With the client's own code, showing a UI
  panel, popup or the breath bar could freeze the game for up to 1 s.
  Allocations per addon: from 0.8.0 the "arg" table of a handler declared as
  function(...) is charged to that handler's addon, not to the addon that called
  it (PerfLog's own figure drops). Compare per-addon numbers only between logs
  from the same side of 0.8.0.
- PerfLog's own Lua allocations, by job (writing the log, handler wrappers,
  frame scanner...), so its own overhead can be checked in every log.
- Handlers that cost under 0.2 ms in a 30 s window are summed per addon instead
  of being listed one by one (smaller log, less garbage).
- Markers: combat, zone changes, loading screens, group size.
- Boss fights (with BigWigs): pull, kill and wipe of each boss. The viewer shows
  one row per fight (FPS, hitches, GC, garbage and CPU by addon).
- Lua memory held by each addon at each loading screen except the one of login and
  /reload (with ClassicAPI; from 1.16.1: the recount walks all Lua memory, ~0.1 s
  with 300 MB, which lengthened the UI load; /perflog mem takes one any time).
  PerfLog's own cost during the UI load is logged once ("loadcost" marker). Every
  garbage collection walks all Lua memory, so the biggest holders make every
  collection longer. The Lua tables of frames other addons create are allocated
  inside PerfLog's CreateFrame hook, so the recount puts them under PerfLog
  (about 5 MB). From 1.11.0 PerfLog's own figure leaves them out; the report and
  the viewer do the same for older logs.
- Header: loaded addons, graphics and nampower CVars, mod versions.
- Game window in background: WoW throttles itself to ~4 FPS when it is not the
  active window. These throttled frames are recognised (3+ frames of 150 ms or
  more in a row, all about the same length, with almost no Lua time), are not
  logged as hitches, and the viewer leaves those periods out of its figures
  (shown as grey bands on the timeline). Logs from older versions are
  cleaned up the same way by the viewer.

NOTES
- The log is appended to disk every 10 seconds with WriteCustomFile.
- Profiling adds a small overhead (shown in the viewer as "PerfLog overhead").
  Frames made by CreateFrame are checked for handlers when they are created; the
  full pass over every frame (a safety net) runs every 120 s instead of every 20 s
  since 1.11.0, which was most of PerfLog's own CPU time.
- Freezes where the world reloads without a loading screen (teleport, summon...)
  are shown as "world load" (with ducielperf: over 20 MB read from disk in one
  frame) instead of "not Lua / rendering".
- With ducielperf 0.9.4 or later (1.12.0): the client's own UI work is logged
  too (UI update, OnUpdate scripts, layout, render, batch rebuilds). The text
  report prints it per frame, in and out of combat, with the nameplate count.
  It is what Lua profiling can't see, e.g. the cost of many nameplates. Older
  DLLs: these fields are 0 and nothing changes.
- With ducielperf 0.9.6 or later (1.13.0): also the 3D world render (with its
  world update and chat bubble positions), the UI draw without the world, and
  present (the GPU wait at the end of each frame). The text report adds them to
  its UI engine lines, and a hitch is put on the most specific counter (present
  counts as engine time). Older DLLs: these fields are 0.
- With ducielperf 0.9.11 or later (1.14.0): the floating damage numbers too
  (whole pass, placement, screen projection, update, draw, numbers alive,
  created, merged and capped). The text report prints a "damage numbers" line
  in and out of combat. The ducielperf settings that change these figures
  (ft_life_ms, ft_cap, ft_projcache, ft_merge, hiddenunitevents, layoutqueue,
  gcdefer, gcload) are written in the header, and a change made while playing
  is marked in the log (dp_setting). Older DLLs: these fields are 0.
- With ducielperf 0.9.17 or later and wr_counters 1 in ducielperf.cfg (1.15.0):
  where the 3D world's time goes: M2 model animation and draw, doodads,
  terrain, WMO buildings, water, effects, scene setup, nameplates, the world
  update (units, map update and its far-clip chunk pass) and the number of M2
  models in the scene. Summed per profile window, in and out of combat (V lines;
  windows are cut at each boss pull and kill, so every fight has its own
  figures). The text report prints a "world render" line in and out of combat
  and one per boss fight, and the boss table gets a "world" column (ms per
  frame); the viewer shows the same as a finding and as boss table columns.
  Nothing to type: a normal raid log is enough. wr_counters, wr_deep and
  rostercoalesce are added to the recorded ducielperf settings.
- With ducielperf 0.9.22 or later (1.15.1): whether group update coalescing is
  on (header rosterCoalesce), and for each profile window with group update
  traffic, how many PARTY_MEMBERS_CHANGED / RAID_ROSTER_UPDATE /
  PARTY_LEADER_CHANGED / PARTY_LOOT_METHOD_CHANGED were dispatched the first
  time in a frame, how many repeats were dropped and how many were re-dispatched
  at the end of the frame (N lines). A roster storm in a big pull shows as many
  dropped dispatches. The report prints a "group updates" line, the viewer a
  finding. Read once per window, never per frame.
- With ducielperf 0.9.56 or later (1.16.0): the DLL times every frame script itself
  ("scripttime"), so PerfLog no longer wraps any handler: no SetScript/CreateFrame
  hooks, no frame scans, nothing to do at each addon load (that setup was about
  0.4 s of a /reload). Handlers are then shown as functions, "<file>:<line>" where
  the function is defined, with their addon. Lost on that path: Lua memory per
  handler (the exact per-addon allocations still show) and how many handlers each
  event wakes (events still show how often they fire). The header says which path
  was used (handlerTiming: scripttime or wrappers); older DLLs or none: wrappers,
  as before.
- GPU-bound stretches (report and viewer, from the present counter of ducielperf
  0.9.6+): seconds where each frame waits 25 ms or more for the graphics card
  (40% of the time or more), lasting 5 s or more, are shown as one stretch with
  its FPS, GPU wait, CPU work and hitch count, instead of hundreds of separate
  hitches. The viewer draws them as purple bands on the timeline. PerfLog can't
  tell what kept the GPU busy (on-screen effects, another program or client, the
  GPU slowing down); it only shows that the game itself was not the cause.
- Delete old logs from CustomData from time to time (roughly 5-15 MB per hour).
- To turn it off completely, untick "PerfLog" in the addon list.

TEXT REPORT
Tools\perflog_report.lua prints a text summary of one log (boss fights, CPU and
garbage by addon, GC, memory, worst hitches). The game does not load it. It needs
a Lua 5.0 or 5.1 interpreter:  lua perflog_report.lua <log> > report.txt
