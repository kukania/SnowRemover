# SnowRemover

Story-driven isometric snow-clearing and settlement tycoon prototype (v0.4 queued work playtest). Godot 4.8 / GDScript / Compatibility renderer.

## Run
Double-click RunSnowRemover.bat on Windows. It launches this project with Godot; for this development machine the desktop copy points to C:\workspace\SnowRemover. Set the optional SNOWREMOVER_GODOT environment variable if Godot lives elsewhere.

Import `project.godot` into Godot and press F5. The game restores the last save on launch and starts paused. In a fresh game, the first order resumes time; after loading or manually pausing, press 1x to resume.

- Left click/drag: append clear orders in FIFO order. The queue limit applies to all work types.
- Right click: inspect. Middle drag: pan. Wheel: zoom.
- Pause, 1x/2x/4x or Space: simulation time.
- Inspect mode: choose cleared land, then build a shelter, heat core, melter, or storage; repair uncovered facilities.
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

The smoke and UI tests use separate test saves by default. Set SNOWREMOVER_TEST_SAVE to an absolute writable test JSON path to override the test location.

## v0.2 — Playtest changes

- Easier start: 50 coins, 8 rations, initial snow 1–3 near camp; existing saves keep their current stock and snow depths.
- Move speed 3.8 (was 2.0); base clearing rate 2.6 (was 0.85); melting 2.2 (was 0.65); cart capacity 8 (was 4); water storage 24 (was 12); melter 50 (was 30).
- Snowfall reduced drastically, so acquired land lasts longer. Snow still accumulates and ownership ends past the prototype threshold.
- Night: Skip to 08:00 advances real simulation including weather, food, and production. Work resumes from the existing queue.
- Bottom status banner distinguishes paused, resting/returning, empty work queue, transporting, melting/storage blockage, and cold recovery. Full storage now waits instead of sending the worker back and forth with partial cargo.
- Shelter warms its own and adjacent tiles; the worker automatically seeks a warm location at low body warmth and resumes at 85%. Shelter does not prevent snowfall. Returning to a shelter is not a daily schedule change.
- Heat core protects the center and all 8 adjacent tiles (3x3) from new snowfall while active. No existing snow is removed; manually clear it. Select a working core to highlight its protected area. Expired or damaged cores no longer prevent snowfall; repair restores the effect.
- Balance values and automatic retreat thresholds are provisional; the 3x3 core coverage is a newly confirmed game design decision.



## v0.3 - Full-map playtest
- Goal: reclaim all 988 frontier tiles simultaneously; track current land and ever-cleared tiles separately.
- Snowfall increased approximately 9-11 times compared with v0.2; stronger cold exposure.
- Additional melter costs 40 coins (+50 snow input and +2.2 snow/sec); storage costs 25 coins (+24 water capacity). Resources are pooled; nearest active melter receives deliveries.
- Core lifetime extended to 12 game days, with existing cores preserving their remaining lifetime fraction.
## v0.3.1 - Work routing and artifact archive
- Selected the nearest queued tile after each job, delivery, or rest (superseded by FIFO in v0.4). Keep the active assignment until complete or interrupted. Highlight the active target in gold.
- Recovered relics are permanently accessible via Archive; construction does not remove them. Existing saves restore the archive from claimed relic tiles.

## v0.4 - Unified orders and autosave
- All clicks append to a single FIFO queue; dragging enqueues tiles in rows from the gesture start toward the end.
- Clearing, building and repairing share the queue. Rest, warmth recovery and snow delivery do not reorder it.
- Construction reserves coins on enqueue; the pioneer walks to the target, clears returning snow if necessary, and constructs in 2 simulation seconds. Orders may be queued after a clear order on the same tile. Cancelling refunds reserved cost.
- Queue starts at 12 slots; each upgrade adds 8 for 40 x the current level coins. Overflow is rejected instead of replacing work. Legacy queues longer than capacity are retained.
- Queue panel lists each order and supports cancelling one or all; the map shows order numbers. Editing the queue pauses time and restores its previous speed on close.
- Autosaves every 30 real seconds and on normal window close. Loads the latest save at startup, including reserved coins, order progress and queue level. A temporary file is written before replacing the save. Death does not overwrite the last living autosave.
- Saves from v0.3.x migrate to clear orders with the previous active tile first; earlier saves did not preserve click order exactly.
- New expedition requires confirmation because it replaces the autosave. No offline simulation.
- Prototype costs, capacity and construction time are provisional.