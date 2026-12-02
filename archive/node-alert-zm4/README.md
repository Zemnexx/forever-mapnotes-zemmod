# Archive: the node alert (removed in 1.7.0-zm5)

The node alert played a sound when Find Minerals, Find Herbs or Find Treasure
showed a new node on the minimap. It was built in zm1, fixed in zm4, and
**removed in zm5 at the user's request** (2026-11-07), because it can't work
anymore.

## Why it stopped working

- It read the minimap's tracking dots through WoW Forever's minimap "pretend
  mouse":
  - `Minimap:SetUsingSoftCursor`
  - `Minimap:UpdateMouseoverAtPoint(x, y)`
  - `C_TooltipInfo.GetMinimapMouseover()`
- **Blizzard's update of 2026-11-07 stopped this working for addons.**
  - The user's `/fmn alert debug` report (zm4, client 1.60.1.70862) showed the
    pretend mouse answering nothing: 0 of 489 points, in all six coordinate
    conventions of the self-test.
  - In the same report, the player's own hover still read "Copper Vein".
  - NodeSight's author confirmed the same day (github.com/Krelock/NodeSight,
    commit f922db7): "Blizzard patched out the minimap symbols (the herb and ore
    icons on the minimap) in today's update ... It's the same on every
    version ... I don't think there is one [a new way]."
- No other API lists minimap blips. Moving the player's real mouse would be
  automation, so it was ruled out.

## What still works (the user later chose the first one: zm6's alert)

- The game's interact targeting (soft target): `PLAYER_SOFT_INTERACT_CHANGED`
  and `UnitGUID("softinteract")`, with these CVars:
  - `SoftTargetInteract` 3
  - `SoftTargetInteractArc` 2 (all around you)
  - `SoftTargetInteractRange` 30 (default 10; Blizzard says it's "limited to
    tab targeting and individual interact ranges")

  That would give a ding within about 30 yards. NodeSight's sparkles use it,
  and they still worked after the patch.
- `Minimap:SetIconScale(scale)` makes the game's own minimap symbols bigger
  (there's no getter).

## What's here

| File | What |
|---|---|
| `ForeverMapNotes-1.7.0-zm4.zip` | The last build with the alert (`Alert.lua`, `Data/NodeNames.lua`) |
| `tests/` | The zm4 test suite: 84 tests, with the mock's simulated minimap, dots and pretend mouse |
| `tools/gen_node_names.py` | Generated `Data/NodeNames.lua` (minimap tooltip names → node types) from QuestieDB |

To bring it back, if Blizzard ever restores the pretend mouse for addons:
1. Take `Alert.lua` and `Data/NodeNames.lua` from the zip, and the hooks
   listed in `NOTICE.md`'s zm1 and zm4 entries.
2. Run `/fmn alert debug` in game first: its self-test says straight away
   whether the pretend mouse answers.
