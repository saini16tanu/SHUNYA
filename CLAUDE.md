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

Dev helpers (autoload `DevTools`, any scene; the window must stay in front, macOS throttles
hidden windows). Put a scene path before `--` to start there:

```sh
godot --path . res://scenes/levels/ghar_room.tscn -- --auto-dialogue --screenshot=/tmp/a.png --frames=600
godot --path . res://scenes/levels/ghar.tscn -- --fps-report    # ~6 s, prints average / 1% low FPS
```

Flags: `--screenshot=PATH` (+ `--frames=N`, default 90), `--flat` (2D at frame 20), `--fps-report`,
`--skip-opening` and `--auto-dialogue` (Ira's room). In game, F3 shows/hides the FPS counter.

Performance budget (MacBook Air M2, no fan): 60 FPS cap + VSync, one directional light with
2-split shadows (2048 atlas, 20 m distance), no glow / SSAO / SSR. Effects are unshaded shaders or
emission, not extra lights.

## Story flow

Title (`scenes/title.tscn`, main scene) -> Ira's room (`ghar_room`: opening scene, tutorial) ->
mirror wormhole -> outdoor level `ghar`. All dialogue lines and tutorial hints live in
`data/dialogue.json` (edit there, not in code).

## Layout

| Path | What it holds |
|---|---|
| `scenes/title.tscn`, `scripts/title_screen.gd` | title screen, any key starts |
| `scenes/levels/ghar_room.tscn`, `scripts/ghar_room.gd` | Ira's room at night: opening scene (hold ENTER skips), tutorial hints, portal |
| `scenes/levels/ghar.tscn`, `scripts/ghar.gd` | outdoor level: paper blocks, 8 Yaadein, Vismriti edges, Ira, camera, Chhotu, HUD |
| `scenes/ira.tscn`, `scripts/ira.gd` | Ira: movement, jump, teleport (Tez-Keeda, can be locked), flat look in 2D |
| `scripts/camera_rig.gd` | third-person follow camera with a SpringArm3D (never inside blocks); side view + orthographic in 2D |
| `scripts/chhotu.gd` | Chhotu (visual only): follows Ira, or "free" in the opening scene until `join()` |
| `scenes/dialogue_box.tscn`, `scripts/dialogue_box.gd` | `DialogueBox`: paper box, letter-by-letter text, ENTER to continue |
| `scripts/dialogue_data.gd`, `data/dialogue.json` | `DialogueData`: reads conversations, speaker colours, hints |
| `scripts/mirror.gd` | `Mirror`: whole -> cracked -> wormhole portal (`art/wormhole.gdshader`) |
| `scenes/yaad.tscn`, `scripts/yaad.gd` | `Yaad`: glowing memory page to collect (group `yaadein`) |
| `scripts/vismriti_edge.gd` | `VismritiEdge`: grey dissolving strip at a level edge (`art/vismriti.gdshader`), visual only |
| `scripts/hud.gd` | HUD: YAADEIN, TELEPORT, DIMENSION, hint tag, F3 FPS |
| `scripts/dimension_manager.gd` | autoload `DimensionManager` (class `DimensionSystem`): the current dimension |
| `scripts/game_input.gd` | autoload `GameInput`: all key bindings |
| `scripts/dev_tools.gd` | autoload `DevTools`: command-line dev helpers |
| `scripts/paper_block.gd` | `PaperBlock`: a paper box with ink outline and collider (floors, platforms, walls, furniture) |
| `art/` | shared materials and shaders |
| `tests/test_runner.tscn` | headless tests, no addons |
