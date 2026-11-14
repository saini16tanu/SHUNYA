# Recording real voices for SHUNYA

The game plays a recorded file for a line when it exists, **before** any computer voice or chirps:

    voice/<speaker>/<line_id>.wav

| Speaker | Folder |
|---|---|
| Ira | `voice/ira/` |
| Chhotu | `voice/chhotu/` |
| Champion Ira | `voice/champion_ira/` |
| anyone else | their name in lower case, spaces as `_` (e.g. `voice/ramu_kaka/`) |

Example: Chhotu's first line `opening_meet_1` goes in `voice/chhotu/opening_meet_1.wav`.
Lines without a file still work: they use a Premium/Enhanced computer voice if installed (Ira only),
else cute chirps. The text is always shown on screen.

## How to record

**On a Mac (QuickTime Player):** File > New Audio Recording, press the red button, say the line,
stop. File > Export As > Audio Only gives an `.m4a`. Turn it into a WAV in Terminal:

    afconvert -f WAVE -d LEI16@44100 opening_meet_1.m4a opening_meet_1.wav

**On a phone:** use the voice recorder app, send the file to the Mac (AirDrop), then convert it with
the same `afconvert` command.

Tips:
- A quiet room, phone or Mac about 20 cm from your mouth, no music.
- Leave half a second of silence before and after. Keep each line short, like the text.
- Chhotu: small, high and bouncy. Ira: warm and curious.
- After adding files, run `godot --headless --path . --import` once, then play.

## Every line_id

This list is made by `python3 tools/make_voice_list.py` from `data/dialogue.json`
(run it again after changing the dialogue; a test checks it lists every line).

### Ira (`voice/ira/`, 17 lines)

| line_id | text |
|---|---|
| `opening_wish_1` | Same room. Same books. Same me. |
| `opening_wish_2` | Kaash main koi aur hoti... |
| `opening_meet_2` | A glowing worm... from my mirror?! |
| `opening_vismriti_3` | Theek hai, Chhotu. I'll help you find her. |
| `chamak_arrival_2` | That's... me? On every billboard? |
| `chamak_empty_1` | So many fans. But the streets feel empty. |
| `champion_meet_3` | I know you now. You are me. |
| `outside_arrival_2` | Vismriti is erasing the whole festival! |
| `memories_1` | Rain on the window, and hot chai with Papa. |
| `memories_2` | Counting Diwali lamps with Papa on our roof. |
| `memories_3` | My first kite. It flew higher than the water tank! |
| `memories_chamak_1` | Riya's laugh, the loudest in class. |
| `memories_chamak_2` | Two-rupee golgappe after school. |
| `memories_chamak_3` | Our tiny home near the railway line. |
| `memories_chamak_4` | Losing my first game. I cried all night. |
| `memories_chamak_5` | Maa called. I never answered. |
| `voice_test` | Hi! I am Ira. Shall we go find some memories? |

### Chhotu (`voice/chhotu/`, 39 lines)

| line_id | text |
|---|---|
| `opening_meet_1` | Ouch! Hello didi! I'm Chhotu, a baby wormhole-worm. |
| `opening_meet_3` | I'm lost. My Maa, Maha-Keeda, is badly hurt. |
| `opening_vismriti_1` | Maa holds all universes together, like thread in a book. |
| `opening_vismriti_2` | Without her, Vismriti eats every forgotten world. |
| `opening_gift_1` | Take my power, Tez-Keeda! It changes WHERE you are. |
| `opening_gift_2` | Press X, and you zip forward through space. |
| `opening_tear_1` | Uh oh! Vismriti followed me. It ate your floor! |
| `opening_tear_2` | Face the gap and press X. Zip across! |
| `room_portal_1` | Shabaash! My crack is a wormhole now. |
| `room_portal_2` | Walk into the mirror, didi. Let's go! |
| `chamak_arrival_1` | Whoa! Chamak Nagar! Everything shines here, didi. |
| `chamak_arrival_3` | Here you are Champion Ira, world-famous pro gamer! |
| `chamak_empty_2` | Champion Ira lost five Yaadein. Let's find them! |
| `poster_lesson_1` | Posters here are doors! In 2D, press W to step in. |
| `poster_lesson_2` | Walk on the poster like paper. C pops you out. |
| `blob_warning_1` | Careful! A Vismriti blob. It makes you drop a Yaad! |
| `champion_gift_3` | A new wormhole! Maa's light is close! |
| `outside_arrival_1` | Patang Nagar! Kite festival day... but everything is grey. |
| `outside_arrival_3` | Help the neighbours remember. Start at the chai stall. |
| `paper_lesson_1` | Thin paper walls! Face one and press X to zip through. |
| `paper_lesson_2` | Thick stone walls? Even I can't zip through those. |
| `kettle_done_2` | Colour is coming back! And a Yaad for you, didi. |
| `aayam_lesson_1` | New power: Aayam Chakra! Press C to fold everything flat. |
| `aayam_lesson_2` | In 2D, far roofs line up. Try the north edge! |
| `lamp_turn_1` | These roofs line up the other way, didi. |
| `lamp_turn_2` | Turn the camera a quarter turn, then press C. |
| `ink_lesson_1` | That ladder is only ink. In 2D it's real: press W! |
| `ink_lesson_2` | Ink crates too. But careful: in 3D they vanish! |
| `lamps_done_2` | Another Yaad! Now, the poor tangled kites... |
| `squash_lesson_1` | A blob! Aim at it and press F. |
| `squash_lesson_2` | Squashed into 1D, it's a plank for five seconds! |
| `surang_lesson_1` | My cousin Surang-Keeda is here! Q and E make portals. |
| `surang_lesson_2` | Only on purple walls. In one portal, out the other! |
| `kites_done_2` | Didi... look at the sky. Is that...? |
| `maha_appears_1` | Maa! Maa Maha-Keeda! She opened a seam for us. |
| `maha_appears_2` | On the tall roof, press R to slip between worlds. |
| `seam_lesson_1` | Here, the bridge is broken. In the other roof, it's whole! |
| `seam_lesson_2` | But there, the gate is shut. Switch back and forth! |
| `blob_bump_1` | Ouch! Blobs push you away. Squash them flat with F! |

### Champion Ira (`voice/champion_ira/`, 5 lines)

| line_id | text |
|---|---|
| `champion_wait_1` | Come back when you remember all five. |
| `champion_meet_1` | You found them. My own Yaadein. I had forgotten. |
| `champion_meet_2` | Everyone knows my name. Nobody really knows me. |
| `champion_gift_1` | Take Poster Walk. It is yours forever. |
| `champion_gift_2` | Remember me. |

### Ramu Kaka (`voice/ramu_kaka/`, 4 lines)

| line_id | text |
|---|---|
| `kettle_done_1` | My kettle! Ira beta... I remember you now! |
| `ramu_forgot_1` | Who are you? I... forgot my own kettle. |
| `ramu_forgot_2` | It flew off west, past the paper walls. |
| `ramu_remember_1` | Chai is ready, Ira beta! Come back anytime. |

### Meera Aunty (`voice/meera_aunty/`, 3 lines)

| line_id | text |
|---|---|
| `lamps_done_1` | The lamps are lit! Ira, our festival is glowing again. |
| `meera_forgot_1` | Lamps? What lamps? Everything feels so dark today. |
| `meera_remember_1` | Patang Utsav looks lovely with lamps again! |

### Bittu (`voice/bittu/`, 3 lines)

| line_id | text |
|---|---|
| `kites_done_1` | My kites are flying! Thank you, Ira didi! |
| `bittu_forgot_1` | My kites are stuck. I can't even remember flying them. |
| `bittu_remember_1` | Look at them go! Highest kites in Patang Nagar! |
