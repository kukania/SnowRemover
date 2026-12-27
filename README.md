# SnowRemover

Story-driven isometric snow-clearing and settlement tycoon prototype. Godot 4.8 / GDScript / Compatibility renderer.

## Run
Import `project.godot` into Godot and press F5. The game starts paused. Click or drag visible snow to queue work; the first order resumes time.

- Left drag: clear a tile/area. Shift adds orders.
- Right click: inspect. Middle drag: pan. Wheel: zoom.
- Pause, 1x/2x/4x or Space: simulation time.
- Inspect mode: choose cleared land, then build a shelter or heat core; repair uncovered facilities.
- Sell water and buy equipment/rations in the right panel.

This prototype uses original procedural pixel-style illustration as temporary art. The full game will use authored isometric pixel assets. No external art or music is included.

## Current implementation
Map, fog, per-tile snow depth, ownership, work queue, walking, snow transport, melting, water storage and sales, upgrades, food, clock, weather, temperature/death, fixed daily schedule, basic single-tile facilities, heat cores with limited lifetime, damage and repair, save/load, seeded discoveries.

Still deferred: full pathfinding with obstacles, layered tile assets, advanced logistics, skill progression, families, agriculture, monsters, full narrative. Floors and weather thresholds are provisional playtest values; the full GDD has not been implemented. The artistically distinct procedural map uses custom rendering instead of TileMapLayer for this first test.

## Structure
- `simulation.gd` — gameplay state.
- `world_view.gd` — renderer and input.
- `main.gd` — UI and fixed-step runner.
- `smoke_test.gd` — headless integration smoke test.
- `the two Markdown design documents` — GDD and prototype development specification (Korean).

## Test
```powershell
godot --headless --path . --script res://smoke_test.gd
```

To test save/load without touching a normal save, set the environment variable SNOWREMOVER_TEST_SAVE to an absolute writable test JSON path before running the smoke test. Otherwise the game saves under Godot's user data folder.
