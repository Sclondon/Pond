# Pond (placeholder name)

A pond simulator where you steer the ecology. A small 3D pond in a diorama block, cut square at the sides so the
water and mud show in section at the front: turn it, zoom in, look at it from above and from below the waterline.
Drop in species or take them out, nudge the sun, rain, warmth and nutrient runoff, and the food web reacts on its own.

Started 2026-12-26. Godot 4.8, GL Compatibility, portrait, phone first. Local repo only, no remote, not on the arcade.

## Controls (all on screen)

- **Drag** the pond to turn and tilt it; **pinch** to zoom (and twist to turn); mouse wheel zooms on desktop.
- **Species cards** (top row of the tray): tap one to choose it. Each shows its symbol, how many (algae and plants
  as a share of what the pond can hold), an arrow for rising or falling, and an orange mark when something is
  troubling it (no food, low oxygen, being eaten, too little light, cold).
- **- / +** either side of the graph: take away or add a batch of the chosen species. The graph is its last 60 days.
- **Sliders**: sun, rain, warmth, nutrient runoff.

## Species and conditions

| Species | Seen as | Eats | Eaten by |
| --- | --- | --- | --- |
| Algae | green, cloudy water and drifting diatom chains | sun and nutrients | snails, larvae |
| Water plants | tape grass under the water | sun (through the algae) and nutrients | (hide fish and frogs from herons) |
| Snails | great pond snails creeping on the bottom | algae, dead matter | fish |
| Insect larvae | the dragonflies they turn into | algae, dead matter | fish, frogs |
| Frogs | frogs on the bank, leaping in | larvae | herons |
| Fish | a school of yellow perch | larvae, snails | herons |
| Herons | grey herons wading in the shallows, stabbing | fish, frogs | (come when there is food, go when not) |

Conditions: **sun**, **rain** (clouds the sun, washes in runoff), **warmth** (2 to 30 C: speeds everything up, holds
less oxygen), **runoff** (nutrients). Too much runoff in warm weather gives an algae bloom, the bloom rots, oxygen
crashes at night and the fish die. `scripts/pond_model.gd` has the whole model and its sums.

## Layout

| Path | What |
| --- | --- |
| `main.tscn`, `scripts/main.gd` | the game: ticks the model (one pond day every 2 s), the view and the UI |
| `scripts/pond_model.gd` | `PondModel`: the population model (no drawing; deterministic) |
| `scripts/pond_view.gd` | `PondView`: the diorama and everything in it, following the model |
| `scripts/pond_ground.gd` | `PondGround`: the block's heights (from the model's JSON), places to put things |
| `scripts/orbit_camera.gd` | `OrbitCamera`: drag, pinch, wheel |
| `scripts/heron.gd`, `scripts/snails.gd` | the heron (walks in, stands, stabs, leaves) and the snails (one MultiMesh) |
| `scripts/ui/hud.gd`, `scripts/ui/pond_icons.gd` | the tray and the symbols (drawn in code) |
| `models/` | `pond_ground.glb` (+ `pond_ground_heights.json`), `heron.glb`, `snail.glb` |
| `tools/build_*.py`, `tools/blender_lib.py` | Blender build scripts (models, painted pictures, winding checks); `.blend` files in `art/blender/` |
| `tools/look_model.py` | renders a .glb from four sides (and a clip's frame) to look it over |
| `tools/model_run.gd` | runs the model alone and prints it, for tuning |
| GameCommon copies | `scripts/water.gd` (water), `scripts/grass.gd` (grass), `weather/` (weather), `flock/` (flock), `creatures/frog`, `creatures/pond_frog`, `creatures/insects`, `creatures/plankton`, `creatures/yellow_perch`, `plants/sea_grass` |

## Commands

```sh
G="/c/Program Files (x86)/Steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"
B="/c/Program Files/Blender Foundation/Blender 4.3/blender.exe"
"$G" --headless --path . --import                                                  # after model rebuilds
"$G" --headless --path . --audio-driver Dummy --fixed-fps 60 -s res://tests/smoke.gd </dev/null
"$G" --path . --audio-driver Dummy --position 400,1500 --resolution 390x844 -s res://tests/shots.gd -- --out=<dir> </dev/null
"$G" --headless --path . -s res://tools/model_run.gd -- runoff=1 rain=0.7 warmth=0.9 </dev/null
"$B" -b --factory-startup --python tools/build_pond_ground.py     # also build_heron.py, build_snail.py
"$B" -b --factory-startup --python tools/look_model.py -- <abs path to .glb> <out.png> [clip frame]
```

## Tests

- `tests/smoke.gd`: loads, runs, presses add and take-away, moves a condition; PASSED/FAILED.
- `tests/shots.gd`: pictures at the window's size (the default view, the front section, from just above the water,
  a rainy bloom).
- More are owed: see CLAUDE.md.

## Sources

- Font: Fredoka (Google Fonts, SIL OFL, `fonts/Fredoka-OFL.txt`).
- Everything else is made here or comes from GameCommon.
