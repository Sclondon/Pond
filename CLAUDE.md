# Pond: notes for Claude sessions

Read `README.md` first. "Pond" is a **placeholder name** (Claude's, not the user's).

## The user's calls (2026-12-26, their answers to three questions)

- **View**: "3D diorama, orbit cam": a small 3D pond you turn and zoom, seen above and below the waterline. Phone first.
- **Steering**: "Add/remove + conditions": drop in species (e.g. algae, water plants, snails, insects/larvae, frogs,
  fish, a heron-type predator), take them out, and nudge conditions (sun, rain, temperature, nutrients/runoff). The
  food web reacts on its own.
- **Platform**: phone first, portrait, GL Compatibility, arcade web build later.

## Claude's picks (not the user's: change freely if they say so)

- The diorama's shape: a 4.4 m square block, the pond running out through the front cut so its water and mud show in
  section there (that is how "below the waterline" is seen; the camera can tilt down to look in through it).
- The seven species and how each is shown: algae as green cloudy water plus drifting diatom specks (GameCommon
  plankton, diatoms only); water plants as tape grass (GameCommon eelgrass); larvae shown as the dragonflies they
  become (GameCommon insects); frogs (GameCommon pond-frog); fish as yellow perch (GameCommon's baked perch, drawn by
  the flock); a grey heron and great pond snails built new in Blender.
- The UI: a dark-glass tray at the bottom (species cards, a graph between - and +, four sliders), symbols drawn in
  code (`scripts/ui/pond_icons.gd`), Fredoka for numbers, a colour per species. No words anywhere.
- Rates: one pond day every 2 s, a tick every 0.5 s (a quarter day). Batch sizes for + and - in `PondModel.BATCH`.
- Visible caps (`PondView.CAP`): 70 plant tufts, 24 snails, 10 dragonflies, 16 frogs, 18 fish, 3 herons, 900 specks.
- Herons come and go at the back edge by growing in and shrinking away: a placeholder, there is no flying clip.

## Decision: population model, capped instances (Claude's pick, 2026-12-26)

- **What**: the ecology is simulated at population level: amounts per species (algae and plants 0..100 of what the
  pond holds; animals as counts), plus nutrients, dissolved oxygen and dead matter, stepped on a fixed quarter-day
  tick by `PondModel` (a RefCounted, no nodes, no randomness: the same inputs give the same pond, and it runs alone in
  tests and `tools/model_run.gd`). What is drawn is a capped number of instances (MultiMesh or pooled nodes) that
  follows the counts (`PondView.shown`: one to one for small numbers, flattening for big ones).
- **Why**: hundreds of larvae and snails cannot each think on a phone; the player steers totals and conditions, so
  totals are what must be right; a box model is cheap, stable to tune and testable without rendering.
- **Best practice followed**: the NPZ (nutrient-phytoplankton-zooplankton) box model, the simplest standard model of a
  plankton ecosystem (https://en.wikipedia.org/wiki/NPZ_model), with dissolved oxygen and detritus added as
  water-quality box models do (EPA's WQEM framework tracks oxygen from production, respiration, decay and surface
  reaeration: https://www.epa.gov/system/files/documents/2023-09/WQEM_Modeling_Framework.pdf); every eater takes food
  by a Holling type II curve (the Rosenzweig-MacArthur form), which levels off when prey is plentiful. NetLogo's
  Wolf Sheep Predation notes (https://ccl.northwestern.edu/netlogo/models/WolfSheepPredation) warn that aggregate
  models underrate extinctions in small populations, so anything under half an animal and falling is set to 0.
  Night-time oxygen lows (what kills fish in a bloom) are estimated per day (`dawn_oxygen`), since the tick is a day
  average.
- **Alternatives**: one agent per animal (Equilinox-style; real behaviour, but costly on phones and hard to tune for
  totals); a hybrid with agents for the few big animals (possible later for herons and fish).
- **Rich water favours algae grazers cannot eat** (blue-green scums), so runoff can beat the grazers; that share is
  `1 / (1 + N / 3)`.

## Reused from GameCommon, and changes made to the copies here

- `water` (the pond, `sides` on as the front glass), `grass` (the banks), `weather` (sky, cloud from the sun slider,
  rain), `flock` (the perch school), `pond-frog` + `frog` (no giant toad: its files were left out, as it needs
  baked-rigs), `insects` (dragonflies), `plankton` (diatoms), `sea-grass` (tape grass), `yellow-perch` (its baked
  mesh and paint only).
- **flock, changed here** (general, to pull back): `custom_texture` and `custom_texture_custom0` (paint a picture on a
  custom mesh, read by UV or by a baked-look mesh's CUSTOM0), and `FlockRules.ground_margin` (the ground's push-up
  margin was a fixed 1 m, which kept fish off a pond 0.7 m deep). Gulp's flock copy is newer than GameCommon's, so
  merge with Gulp's before pulling.
- Many GameCommon copies in other games are newer than GameCommon (water in Gulp, Wormrider, Monterey Bay; grass in
  Gulp; weather in Gloaming and Ringtail...). Not synced in this pass.
- Colours still in shaders, from GameCommon: grass, frogs, insects and the flock tint (the components are made that
  way). The models built here (ground, heron, snail) have their colour in painted pictures.

## Models (Blender, `tools/build_*.py`, `.blend` in `art/blender/`)

- `pond_ground`: heights as a function in the script (the pond's shape, a shelf for wading, hummocks behind), two
  painted pictures (ground from above, soil in section), JSON heights for the game. Winding checked in the script.
- `heron`: lofted tubes on a 15-bone rig; clips `idle`, `walk`, `strike` keyed in the script, exported as NLA tracks
  (Godot names them as the tracks). A positive turn about a bone's X tips it back and up.
- `snail`: Raup coiling for the shell (its tube kept under the coil's own bend, or it folds through itself and the
  winding check fails), a lofted foot and feelers.
- `blender_lib.tube_inside_out` checks every lofted part: side faces against their own axis segment, caps along it.
- Looked at from four sides with `tools/look_model.py` (heron also posed mid-strike and mid-stride).

## Decision: the tray is drawn into its own picture (Claude's pick, 2026-12-26)

- **What**: `PondHud` puts the tray in a SubViewport (inside a SubViewportContainer, which passes touches on) that is
  re-made only when a part of it redraws (each part's `draw` signal sets `UPDATE_ONCE`): on model ticks (twice a
  second) and while a control is touched. The container draws it with premultiplied alpha (the picture has a clear
  background).
- **Why**: Godot 4's 2D renderer gives every code-drawn polygon, circle and rounded box its own draw call; the tray
  cost ~520 calls and ~6 ms of CPU every frame on a fast desktop (the whole 3D pond is 36 calls). Found in the
  release check: 33 fps in Chrome on an RTX 4080. After: 37 calls, ~1 ms a frame, 159 fps in the same browser.
- **Best practice**: caching static or slow-changing UI in a viewport texture (Godot docs, "Using Viewports": render
  target update modes) rather than redrawing it each frame. **Alternative**: bake each symbol to a texture (rects
  batch), which would still leave the rounded boxes and circles as separate calls.
- Parts of the tray are in the SubViewport's coordinates: use `hud.screen_rect(part)` for where they are on screen,
  and `hud.holder` for the tray's screen rectangle (the camera ignores fingers that go down on it).

## On the arcade (2026-12-26, the user: "Put it on the arcade")

- Cart **Pond** (placeholder name), early access, no code, no scores, not in Featured, on mobile, portrait (9:16):
  all Claude's picks. Film `public/game-recordings/Pond.mp4` (three staggered portrait columns from
  `tests/attract.gd`), still `public/game-recordings/stills/Pond.jpg`.
- Web export: `export_presets.cfg` (from Sirocco: `touch-action:none`, pixel ratio capped at 2; virtual keyboard
  off; tests, tools, art, docs, the perch's unused full models and the creatures' build tools left out). Always run
  `node tools/patch_web_gl.js build/index.js` after exporting. Download ~35 MB (pck 3.1 MB, the engine 32 MB).
- Touch is read in `_input` (the arcade notes); a finger whose going-down was lost (iPhones) is taken up by its
  first drag unless it is on the tray.

## Current state (2026-12-26)

Layout, model and touch checked at the release stopping point (see Tests below). Known and waiting for the user's
feedback, not changed: life is hard to see from above, the perch bunch up, the banks are sparse, the heron has no
flight.

## Tests

- `tests/model_test.gd`, `tests/touch_test.gd`, `tests/smoke.gd` (with `--fixed-fps 60`), `tests/shots.gd` (README).
- Layouts looked at: 390x844, 720x1170, 844x390 (landscape: the tray sits bottom middle at portrait width), 1280x720.
- Still owed: a real phone (touch, frame rate, load time), sound (there is none yet), a dev panel. Live: game commit
  d60c0da, site PR #332.
