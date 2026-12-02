# Archive: the interact-targeting node alert (zm6, reverted in zm7)

zm6 brought the node alert back after Blizzard's 2026-11-07 patch broke the
minimap version (`../node-alert-zm4/`). This time it used the game's interact
targeting (the "soft target"):
- `PLAYER_SOFT_INTERACT_CHANGED` and `UnitGUID("softinteract")`, through
  Live.lua's handler
- while on, it set `SoftTargetInteract` 3, `SoftTargetInteractArc` 2 and
  `SoftTargetInteractRange` 30, kept the player's values in `alert.saved`, and
  restored them when turned off

## Why it was reverted

**In game, the user found it reached only about 15 yards** (2026-11-07). That
matches Blizzard's note that the range is "limited to tab targeting and
individual interact ranges", and players' reports of a 15-yard cap. At that
distance the node is already in plain sight, so the alert added nothing, and
the user asked to go back to zm5 (no node sound).

**zm7** is zm5 plus a one-time clean-up in `Core.lua`. It puts back the
interact settings zm6 changed, using `alert.saved`, unless the player changed
them since. Then it drops zm6's settings.

## What's here

| File | What |
|---|---|
| `ForeverMapNotes-1.7.0-zm6.zip` | The zm6 build |
| `Alert.lua` | The zm6 alert module |
| `tests/` | The zm6 suite: 56 tests. `test_alert.py` has 27 alert tests; the mock has game settings, units and sounds |

Bringing it back also needs zm6's small hooks:
- `Live.lua`: `Live:NodeTypeOf`, the 35-yard match, the `Alert:NodeNearby` call
- `Core.lua`: `alert` defaults, `Core:TypeVisible`, `/fmn alert`, `Alert:Init`
- `Menu.lua`, `FilterPanel.lua`, `Locales.lua`

See `ForeverMapNotes/NOTICE.md`'s zm6 entry for the list.
