# ForeverMapNotes (ZemMod)

A modified version of Siberiano12's ForeverMapNotes 1.7.0 for WoW Forever.
**GPL-3.0:** keep `ForeverMapNotes/LICENSE.txt`, `NOTICE.md` (what changed,
and the original author's credit) and the original copyright lines. Never add
"do not redistribute" or other extra terms: the GPL forbids them. Read
`HANDOFF.md` first: it is the source of truth (decisions, features, data
sources, gotchas, the in-game checklist).

## Setup and tests

- Python 3 with `pip install lupa` (Lua 5.1 for the mock client).
- Tests: `python -m unittest discover -s tests` (all must pass).
- Mutation checks: `python tools/mutate.py file=<file>.lua` for the files you
  changed, or label prefixes (`stations: spawn:`); `--list` shows counts.
  A new feature adds its breaks to MUTANTS. Every break must fail a test.
- Every test process a runner starts has a timeout (tools/mutate.py: 120 s);
  say how long a long run will take before starting it, and watch it.
- The mock runs queued timers one batch per `MOCK.RunTimers()`, so a timer
  that reschedules itself can't loop forever.

## Standing rules

- **Version:** `1.7.0-zmN` (`## Version` in ForeverMapNotes.toc; current
  zm8). Tweaks to the build just delivered keep its version; the user says
  when to bump.
- **Build:** zip the `ForeverMapNotes/` folder as `ForeverMapNotes-1.7.0-zmN.zip`
  (git ignores it) and give the user every finished build's zip in the
  session as a download, with an in-game checklist: no WoW runs here.
- **Commit and push** finished work to this repo.
- **Names:** "(ZemMod)" is a relabel only (the TOC title, the display name).
  Never rename the addon folder, SavedVariables or globals.
- **No node alert.** Both attempts failed in game (archive/: the minimap
  version broke in Blizzard's 2026-11-07 patch; the soft-target version
  reached only about 15 yards). Don't propose another.
- New settings go in `DEFAULTS` (Core.lua); new UI strings in both locale
  tables (`python tools/check_locales.py`).

## WoW Forever facts

- Blizzard's client, Interface 16001, the "camelot" UI, secret values.
- Forever's own crafting stations (Master Forge, Spinning Wheel, ...) are
  camp features players place: there are no fixed coordinates to find.
- Forever's maps have no zone level data (`C_Map.GetMapLevels` is empty);
  `Data/ZoneLevels.lua` is hand-made, and Shen'dralas's range is an estimate.
- Forever changed the map frames of Stormwind City, Mulgore, Redridge
  Mountains and Eastern Plaguelands versus Classic Era: never mix Classic Era
  map percentages with Forever data for those.
- Data: wago.tools product `wowf` (client tables), QuestieDB Forever (spawns,
  GPL-3.0), CMaNGOS classic-db (object types and positions, GPL-3.0); Forever's
  UI source is Gethe/wow-ui-source, `forever` branch.
- More in HANDOFF.md.

The user goes by they/them.
