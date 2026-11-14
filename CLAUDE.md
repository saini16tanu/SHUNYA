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

### The multiverse: every universe is a different world

Each universe has its own culture, colours, music and look. The game is NOT all one culture.

| Universe | Scene | Look |
|---|---|---|
| Home: Ira's room | `ghar_room` | WESTERN cozy bedroom at night: fairy lights, posters, bean bag, laptop + controller, plant, bookshelf, the tall mirror |
| Universe 1 - Patang Nagar | `ghar` | Indian rooftop city at dusk: rooftops, chai stall, water tanks, kites, clothes lines, scooter, temple bell |
| Universe 2 - Chamak Nagar | `chamak_nagar` | Neon city of giant posters; Champion Ira (black + gold, crown headset) |
| Next: Dhaaga Basti | - | later |

Ira (`IraLook`): slim, fair skin, light freckles, big blue-grey eyes, rosy cheeks; chestnut hair in
two space buns with a star clip; lavender cropped hoodie with a purple glow trim; denim skirt;
striped knee socks; white sneakers; a small moon backpack. Champion Ira = same design in black/gold.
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
godot --headless --path . res://tests/test_runner.tscn -- --only=ledge,reach   # only tests whose name contains a part
python3 tools/make_audio.py                                 # remake all sounds + music (then --import)
python3 tools/make_voice_list.py                            # remake voice/README.md (all line_ids)
```

Dev helpers (autoload `DevTools`, any scene; the window must stay in front, macOS throttles
hidden windows). Put a scene path before `--` to start there:

```sh
godot --path . res://scenes/levels/ghar_room.tscn -- --auto-dialogue --screenshot=/tmp/a.png --frames=600
godot --path . res://scenes/levels/ghar.tscn -- --skip-intro --fps-report   # ~6 s, average / 1% low FPS
```

Flags: `--screenshot=PATH` (+ `--frames=N`, default 90), `--flat` (2D at frame 20), `--fps-report`,
`--quit-frames=N`, `--auto-dialogue`, `--skip-opening` / `--skip-tutorial` (room), `--skip-intro`
(outdoor), `--quest=N` (Patang Nagar with N quests done). In game: F3 FPS counter, ESC pause menu, M mute.

Quitting: always `Sound.quit_game()`, never `get_tree().quit()`. A sound still playing at quit is
reported as "ObjectDB instances leaked at exit"; quit_game() stops everything and waits a few
frames first. (For Godot's own `--quit-after`, DevTools does the same a few frames early.)

Performance budget (MacBook Air M2, no fan): 60 FPS cap + VSync, one directional light with
2-split shadows (2048 atlas, 20 m distance), no glow / SSAO / SSR. Effects are unshaded shaders or
emission, not extra lights.

## Identity rules (what makes SHUNYA look and feel like SHUNYA, not like other paper games)

- **Ink, thread and memory** are the visual themes. Things are drawn with ink outlines on cream
  paper; magic is glowing purple ink *thread* (Chhotu's colour); what matters in the story is
  *memory* (Yaadein are glowing pages, Vismriti is forgetting: grey, fading, crumbling paper).
- Effects use thread, not generic sparkles: the 3D <-> 2D switch stitches glowing threads across
  the screen and pulls the world flat, then unstitches it (`ScreenFX`, under 0.6 s); Tez-Keeda
  sews a thread from where Ira was to where she lands (`InkThread`).
- Signature ideas for later chapters: **1D** - Ira on a single thread, only forward/back;
  **0D** - darkness, only sound; **turning enemies 1D** - flattening a threat into a harmless thread.
- Purple glow = Chhotu / worm power. Keep it rare so it stays special (Ira's hoodie trim, headphones).
- Cheap first: effects are 2D lines, unshaded meshes or emission - never extra lights or post FX.

## Story flow and rules

Title (`scenes/title.tscn`, main scene: Continue / New Game) -> Ira's room (`ghar_room`: opening
scene; teach by doing: walk, Tez-Keeda over the torn floor, jump on the bed; then the mirror
opens) -> `ghar` (Universe 1 - Patang Nagar: the PATANG UTSAV quest, below) -> "Chapter 1
complete" -> `tunnel` (ink-thread ride, skippable) -> `chamak_nagar` (Universe 2: neon city; Poster
Walk puzzles: bridge, climb, blinking ledges; Vismriti blobs; TASK find Champion Ira's 5 Yaadein;
meet her on the tallest billboard) -> "Chapter 2 complete - Next: Dhaaga Basti" -> title.

CORE RULE: every puzzle uses at least one SHUNYA tool (Tez-Keeda teleport, 2D/1D dimension change,
ink objects, Surang-Keeda portals, Maha-Keeda's seam) - never just walking and collecting.

Patang Utsav (`scripts/ghar.gd`): Vismriti greys the kite festival; three neighbour quests, each
teach -> develop -> twist, each returns a Yaad (YAADEIN x/3) and colour to its area (`PaperGrey`):
1. Kettle (west, Ramu Kaka): `PaperWall` PAPER (layer 5, value 16: blocks walking, Tez-Keeda zips
   through) vs STONE (layer 1). Alley paper wall (safe) -> 3 lanes, only lane 1 is all paper.
   Carry the `ChaiKettle` back to the chai stall (T).
2. Lamps (north, Meera Aunty): Aayam Chakra unlocked here. LampRoof1 lines up only in 2D; roofs
   2-4 only after turning the camera 90 degrees (the 2D axis follows the camera, snapped).
   `InkLadder` (climb with W in 2D only), `InkCrate` (solid in 2D, gone in 3D). 3 `FestivalLamp`s.
3. Kites (east, Bittu): F squashes a `VismritiBlob` into a 1D plank for 5 s (cross the 14 m gap);
   Surang-Keeda joins on the kite roof: Q / E portals on `PortalPanel`s (`SurangPortals`). A
   `PaperCrate` through a portal holds the `PressureSwitch` (lowers kite 1); a blob through a
   portal falls into the water tank (group `water_tanks`) and drops kite 2 (`TangledKite`).
Finale: `MahaKeeda` in the sky, a thread bridge to the tall roof; R (`ParallelRoof`) swaps WorldA
(bridge broken, gate open) / WorldB (bridge whole, gate closed); refused if Ira would be in a wall.
T (`Interactable`, nearest within its radius, paper prompt on the HUD): bell, swing, 3 neighbours
(`PaperNeighbour`), crates, kettle, lamps, kites. Chhotu introduces each tool in max 2 lines; there
is always a safe spot first. `--quest=N` (dev) / `start_at(N)` (tests) start with N quests done.

- Progress (level, chapter, Yaadein/quests done per level, powers like poster_walk) is saved in
  user://save.cfg by autoload `SaveGame`; tests use a scratch file.
- Poster Walk: in 2D facing a `Poster`, W steps in; only the poster's painted ledges are solid
  (physics layer 4, value 8); C pops out. Physics layer 3 (value 4) is camera-only (trees, houses).
  Physics layer 5 (value 16) = paper walls (`Ira.PAPER_LAYER`, always in Ira's mask).

- All words live in `data/dialogue.json`: conversations, memories, hints, voices, tools. Every
  line under 12 words, at most 3 lines per conversation (a test checks).
- Voices (autoload `Voice`, Settings > Voice style Spoken / Chirps / Off, + "Voice test"). Spoken =
  per line: (1) a recorded file `voice/<ira|chhotu|champion_ira>/<line_id>.wav`, (2) only a
  "(Premium)"/"(Enhanced)" English computer voice (Ira: en-IN female first, else Zoe/Ava...),
  (3) else cute chirps, one soft synthesized chirp per word. Compact voices (Samantha, Rishi,
  Karen, ...) are BANNED. Chhotu always chirps unless recorded. The voice list is re-read at every
  start. line_id = `<conversation>_<n>`; how to record + every line_id: `voice/README.md`
  (`python3 tools/make_voice_list.py` remakes it after dialogue changes; a test checks it).
- Diary (TAB, autoload `Story`): no conversation log; only Current task + next-step hint, Tools
  learned (one line each), Important hints (max 8, from HUD hints), Controls.
- Keys: X / right mouse = Tez-Keeda, hold SHIFT while running + SPACE = long jump (~7.3 m; a
  normal jump is ~4.2 m), C = Aayam Chakra (locked until quest 2), T = interact, F = squash a blob
  (quest 3), Q / E = portals A / B (quest 3), R = seam shift (finale), mouse look (captured during play; ESC or any menu frees it) + arrow keys = camera
  (sensitivity, invert Y in Settings), WASD = walk, TAB diary, ESC pause, M or the speaker button = mute.
- Jumps forgive: coyote time and jump buffer 0.12 s. Falling off = back to the last safe spot.
- Ledge grab: jumping at a block whose top is 0.45..1.35 m above her feet, she hangs on the edge;
  SPACE or W climbs, S lets go (2D too). Normal jump ~1.6 m high, with a grab ~2.9 m.
- Every goal must be completable with the tools the player has right then: `tests/reachability.gd`
  (`Reachability`) checks jump / long jump / grab / teleport / 2D / poster arcs against the level's
  box colliders. Add every new collectible or goal to `_test_reachability`.
- `_test_playthrough` plays the whole game with the real mechanics (walk, jump, grab, Tez-Keeda,
  C with a turned camera, ink ladder/crate, F plank, Q/E portals with a crate and a blob, R seam):
  room -> 3 quests -> finale -> tunnel -> Chamak Nagar. Keep it passing after any level change.
- 2D is "flat paper": blocks from `DimensionSystem.FLAT_FRONT` in front of Ira's plane to
  `FLAT_BEHIND` behind it are solid for her (and that is all the 2D camera shows).

## Layout

| Path | What it holds |
|---|---|
| `scenes/title.tscn`, `scripts/title_screen.gd` | `TitleScreen`, any key starts |
| `scenes/levels/ghar_room.tscn`, `scripts/ghar_room.gd` | Ira's room at night: opening scene (hold ENTER skips), tutorial steps, portal |
| `scenes/levels/ghar.tscn`, `scripts/ghar.gd` | Universe 1 - Patang Nagar: the Patang Utsav quest (3 quests + finale), Gehra-Keeda |
| `scripts/paper_wall.gd`, `ink_ladder.gd`, `ink_crate.gd`, `portal_panel.gd`, `surang_portals.gd`, `paper_crate.gd`, `pressure_switch.gd`, `parallel_roof.gd`, `maha_keeda.gd` | quest mechanics (see Patang Utsav above) |
| `scripts/interactable.gd`, `festival_lamp.gd`, `tangled_kite.gd`, `paper_neighbour.gd`, `rooftop_swing.gd`, `chai_kettle.gd`, `festival_props.gd`, `paper_grey.gd` | T interactions and festival props; `PaperGrey` greys / restores an area |
| `scripts/room_decor.gd` | `RoomDecor`: Ira's western bedroom dressing |
| `tests/reachability.gd` | `Reachability`: can every goal be reached with the tools at that moment |
| `voice/` | recorded voice lines (`voice/README.md`: how to record, every line_id) |
| `scenes/ira.tscn`, `scripts/ira.gd` | Ira: walk, jump, long jump, teleport (can be locked), coyote/buffer, landing shadow, safe respawn, flat-paper 2D |
| `scripts/ira_look.gd` | `IraLook`: Ira (space buns, lavender hoodie, moon backpack) from shapes, and her animations |
| `scripts/story.gd` | autoload `Story` (`StoryState`): current task, next-step hint, important hints, tools learned |
| `scenes/diary.tscn`, `scripts/diary.gd` | autoload `Diary` (`DiaryBook`): Yaadon ki Diary (TAB) |
| `scenes/screen_fx.tscn`, `scripts/screen_fx.gd` | autoload `ScreenFX` (`ScreenEffects`): ink-thread stitch, paper fade |
| `scripts/ink_thread.gd` | `InkThread`: the teleport's sewn thread |
| `scripts/camera_rig.gd` | third-person follow camera with a SpringArm3D (never inside blocks), free mouse look + arrow keys turn/tilt; side view + orthographic in 2D |
| `scripts/chhotu.gd` | Chhotu (visual only): follows Ira, or "free" in the opening scene until `join()` |
| `scenes/dialogue_box.tscn`, `scripts/dialogue_box.gd` | `DialogueBox`: paper box, letter-by-letter text, spoken (or blips), ENTER to continue |
| `scripts/dialogue_data.gd`, `data/dialogue.json` | `DialogueData`: conversations, memories, hints, speaker colours, voices |
| `scripts/sound.gd` | autoload `Sound` (`SoundSystem`): effects, babble syllables, music cross-fade, volumes, speaker button, user://settings.cfg, `quit_game()` |
| `scripts/voice.gd` | autoload `Voice` (`VoiceSystem`): recorded lines, Premium/Enhanced voices only, else chirps |
| `tools/make_audio.py` | makes every `art/sfx/*.wav` and `art/music/*.wav` (stdlib Python, loops via WAV smpl chunk) |
| `scripts/mirror.gd` | `Mirror`: whole -> cracked -> portal (a `Wormhole`) |
| `scripts/wormhole.gd` | `Wormhole`: swirling oval (`art/wormhole.gdshader`), walk-in area, hum |
| `scenes/yaad.tscn`, `scripts/yaad.gd` | `Yaad`: glowing memory page; `collect()` (group `yaadein`) |
| `scripts/vismriti_edge.gd` | `VismritiEdge`: grey dissolving strip + crackle at a level edge; `pull_back()` |
| `scripts/hud.gd`, `scripts/memory_doodle.gd` | HUD: YAADEIN, TELEPORT, DIMENSION, TASK, hint tag, memory flash (code-drawn doodles), F3 FPS |
| `scenes/title_card.tscn`, `scripts/title_card.gd` | `TitleCard`: place names and the chapter end card |
| `scenes/pause_menu.tscn`, `scripts/pause_menu.gd` | `PauseMenu` (ESC): Resume, Controls, Settings, Quit; `art/paper_theme.tres` |
| `scripts/dimension_manager.gd` | autoload `DimensionManager` (class `DimensionSystem`): the current dimension, 2D slice size |
| `scripts/game_input.gd` | autoload `GameInput`: all key bindings |
| `scripts/dev_tools.gd` | autoload `DevTools`: command-line dev helpers |
| `scripts/paper_block.gd` | `PaperBlock`: a paper box with ink outline and collider (floors, platforms, walls, furniture) |
| `art/` | shared materials, shaders, `sfx/`, `music/` |
| `scenes/levels/tunnel.tscn`, `scripts/tunnel_ride.gd` | the Gehra-Keeda ink-thread tunnel ride |
| `scenes/levels/chamak_nagar.tscn`, `scripts/chamak_nagar.gd` | Chapter 2 level |
| `scripts/poster.gd`, `scripts/vismriti_blob.gd`, `scripts/neon_city.gd` | `Poster` (Poster Walk), `VismritiBlob`, neon dressing |
| `scripts/neighbourhood.gd`, `scripts/paper_props.gd` | Patang Nagar dressing (roofs, houses, chai stall, bell, bunting; areas greyable); `PaperProps` shape kit |
| `scripts/save_game.gd` | autoload `SaveGame` (`SaveSystem`): user://save.cfg |
| `scripts/top_bar.gd`, `scripts/settings_panel.gd` | autoloads `TopBar` (gear/book/speaker buttons) and `SettingsPanel` |
| `art/reference/` | concept art (put `ira_concept.png` here) |
| `tests/test_runner.tscn` | headless tests, no addons |
