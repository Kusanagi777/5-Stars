# 5 Stars

A 3D crime game made with Godot. Commit crimes for cash while the police
response climbs through five stars.

## Play

1. Install [Godot 4.8](https://godotengine.org/download) (the standard build, not .NET).
2. Open Godot, choose **Import**, and select `project.godot` in this folder.
3. Press **F5** to run.

| Action | Key |
| --- | --- |
| Move | W A S D |
| Look | Mouse |
| Sprint | Shift |
| Crouch | Ctrl or C |
| Jump | Space |
| Interact | Hold E |
| Free the mouse | Esc (click to capture it again) |

## Status

A greybox city block with a third-person player and the first crime.

- **Rob the corner store.** Hold E at the register for cash, or at the display
  case for loot. The clerk walks between the counter and the west wall, and
  shelves block their view, more so when you crouch.
- **Witnesses.** A "?" over someone's head means they are starting to notice a
  crime in progress; "!" means they are calling the police. Their report adds
  heat a few seconds later.
- **Stars.** Heat shows as stars in the top right. It never drops below one
  star on the street.
- **Fence.** Sell loot at the hatch on the pawn shop's north wall.
- **Hideout.** Stand on the green pad outside the hideout to drain heat to zero.

Police, more crimes, the shop and the loadout come next.

## Layout

- `scenes/` scenes. `main.tscn` is the entry point.
- `scripts/` GDScript, mirroring `scenes/`.
- `tests/` headless checks, run one at a time:
  `godot --headless --script res://tests/smoke_test.gd` (movement) and
  `godot --headless --script res://tests/robbery_test.gd` (heat, witnesses, robbery, fence, hideout)
