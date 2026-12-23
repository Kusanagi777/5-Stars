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
| Free the mouse | Esc (click to capture it again) |

## Status

First milestone: one greybox city block with a store, a hideout and a pawn
shop (the fence), and a third-person player who can walk, sprint, crouch and
jump. Stealth, heat, police and crimes come next.

## Layout

- `scenes/` scenes. `main.tscn` is the entry point.
- `scripts/` GDScript, mirroring `scenes/`.
- `tests/smoke_test.gd` headless check that the game loads and the player moves:
  `godot --headless --script res://tests/smoke_test.gd`
