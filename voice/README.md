# Recording real voices for SHUNYA

The game plays a recorded file for a line when it exists, **before** any computer voice or chirps:

    voice/<speaker>/<line_id>.wav

| Speaker | Folder |
|---|---|
| Ira | `voice/ira/` |
| Chhotu | `voice/chhotu/` |
| Champion Ira | `voice/champion_ira/` |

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

### Ira (`voice/ira/`, 23 lines)

| line_id | text |
|---|---|
| `opening_wish_1` | Same room. Same books. Same me. |
| `opening_wish_2` | Kaash main koi aur hoti... |
| `opening_meet_2` | A glowing worm... from my mirror?! |
| `opening_vismriti_3` | Theek hai, Chhotu. I'll help you find her. |
| `outside_arrival_3` | My own memories... Chalo, let's find them! |
| `chamak_arrival_2` | That's... me? On every billboard? |
| `chamak_empty_1` | So many fans. But the streets feel empty. |
| `champion_meet_3` | I know you now. You are me. |
| `outside_complete_3` | Then that's where we go. Chalo! |
| `memories_1` | Maa calling me for dinner. |
| `memories_2` | Papa's silly jokes. I always laughed. |
| `memories_3` | My first day of school. |
| `memories_4` | Dadi's stories under the blanket. |
| `memories_5` | Rain on the window, and hot chai. |
| `memories_6` | Flying kites on the roof. |
| `memories_7` | My drawing, up on the fridge. |
| `memories_8` | Counting stars with Papa. |
| `memories_chamak_1` | Riya's laugh, the loudest in class. |
| `memories_chamak_2` | Two-rupee golgappe after school. |
| `memories_chamak_3` | Our tiny home near the railway line. |
| `memories_chamak_4` | Losing my first game. I cried all night. |
| `memories_chamak_5` | Maa called. I never answered. |
| `voice_test` | Hi! I am Ira. Shall we go find some memories? |

### Chhotu (`voice/chhotu/`, 26 lines)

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
| `outside_arrival_1` | Your mirror broke, and your memories flew out here. |
| `outside_arrival_2` | Eight Yaadein! And Vismriti is eating them. Hurry! |
| `aayam_lesson_1` | Here you can fold the world flat. Press C! |
| `aayam_lesson_2` | In 2D, far things line up. Reach that high Yaad! |
| `aayam_done_1` | Shabaash! Keede = WHERE. Aayam Chakra = HOW. |
| `aayam_done_2` | Kaal-Ghadi = WHEN... we will find it later. |
| `long_jump_lesson_1` | Too wide to jump! Run, hold SHIFT, press SPACE. |
| `chamak_arrival_1` | Whoa! Chamak Nagar! Everything shines here, didi. |
| `chamak_arrival_3` | Here you are Champion Ira, world-famous pro gamer! |
| `chamak_empty_2` | Champion Ira lost five Yaadein. Let's find them! |
| `poster_lesson_1` | Posters here are doors! In 2D, press W to step in. |
| `poster_lesson_2` | Walk on the poster like paper. C pops you out. |
| `blob_warning_1` | Careful! A Vismriti blob. It makes you drop a Yaad! |
| `champion_gift_3` | A new wormhole! Maa's light is close! |
| `outside_complete_1` | All eight! Look, Vismriti is pulling back! |
| `outside_complete_2` | A Gehra-Keeda! Maa's light is in the next universe! |

### Champion Ira (`voice/champion_ira/`, 5 lines)

| line_id | text |
|---|---|
| `champion_wait_1` | Come back when you remember all five. |
| `champion_meet_1` | You found them. My own Yaadein. I had forgotten. |
| `champion_meet_2` | Everyone knows my name. Nobody really knows me. |
| `champion_gift_1` | Take Poster Walk. It is yours forever. |
| `champion_gift_2` | Remember me. |
