# CLAUDE.md

## Game: SHUNYA

SHUNYA is a 3D puzzle-adventure made in **Godot 4.7** with **typed GDScript**.

A girl named **Ira** and a baby wormhole-worm named **Chhotu** travel across parallel universes.
Three tools:

| Tool | What it does | Axis |
|---|---|---|
| **Keede** (worms) | teleport, wormholes, multiverse | WHERE |
| **Kaal-Ghadi** | time rewind | WHEN |
| **Aayam Chakra** (dimension dial) | changes the dimension | HOW |

Dimensions (Aayam Chakra):

| Dimension | Meaning | Status |
|---|---|---|
| 3D | the normal world | playable |
| 2D | side view, everything flat like paper | playable |
| 1D | Ira is stuck on a thread, only forward/back | later |
| 4D | time | later |
| 0D | black screen, only sound | later |

- Art style: "paper world" (pop-up book, cream paper, ink outlines).
- Platform: macOS (MacBook Air M2) first, Windows later. Mobile renderer.

## Rules for Claude

- Work in small steps. After every change, run the game headless and the tests, and fix every
  error (and every `SCRIPT ERROR` / `WARNING` line) before moving on.
- Keep scenes and resources as text files (`.tscn`, `.tres`), never binary (`.scn`, `.res`).
- Use typed GDScript: every variable, parameter and return value has a type
  (`untyped_declaration` is an error in `project.godot`).
- No downloads of outside assets. Make simple art in code or with Godot shapes for now.
- I am a student. After each task, explain what changed in very simple Hinglish (Hindi written in
  English letters), short and clear.

## Commands

Run from this folder (`~/games/shunya3d`).

```sh
godot --headless --path . --import                          # first time, and after adding a class_name
godot --path .                                              # play
godot --path . -e                                           # open the editor
godot --headless --path . --quit-after 300                  # headless smoke run: must print no errors
godot --headless --path . res://tests/test_runner.tscn      # tests; exit code = number of failures
```

Dev helpers (window opens briefly): `godot --path . -- --screenshot=/tmp/shot.png` saves a
screenshot after ~1.5 s and quits; add `--flat` to switch to 2D first.
`godot --path . -- --fps-report` plays ~6 s and prints average / 1% low FPS (should be 60).
In game, F3 shows/hides the FPS counter.

Performance budget (MacBook Air M2, no fan): 60 FPS cap + VSync, one directional light with
2-split shadows (2048 atlas, 20 m distance), no glow / SSAO / SSR.

## Layout

| Path | What it holds |
|---|---|
| `scenes/levels/ghar.tscn` | level "Ghar" (main scene): paper blocks, stars, light, Ira, camera, Chhotu, HUD |
| `scenes/ira.tscn`, `scripts/ira.gd` | Ira: movement, jump, teleport (Tez-Keeda), flat look in 2D |
| `scripts/camera_rig.gd` | third-person follow camera with a SpringArm3D (never inside blocks); side view + orthographic in 2D |
| `scripts/dimension_manager.gd` | autoload `DimensionManager` (class `DimensionSystem`): the current dimension |
| `scripts/game_input.gd` | autoload `GameInput`: all key bindings |
| `scripts/chhotu.gd` | Chhotu (visual only) |
| `scripts/paper_block.gd` | `PaperBlock`: a paper box with ink outline and collider (floors, platforms, walls) |
| `art/` | shared materials (`paper.tres`, `ink_outline.tres`, `ink_hull.tres`, `star_gold.tres`) |
| `tests/test_runner.tscn` | headless tests, no addons |
