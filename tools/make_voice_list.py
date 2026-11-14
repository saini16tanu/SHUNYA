#!/usr/bin/env python3
"""Writes voice/README.md: how to record real voices for SHUNYA, and every line_id with its text.

    python3 tools/make_voice_list.py     # run again whenever data/dialogue.json changes

A line_id is "<conversation>_<n>" (n from 1), "<memory list>_<n>" for memory flashes, or
"voice_test" (the Settings button). The game plays res://voice/<speaker>/<line_id>.wav when it
exists (speaker folder: ira, chhotu, champion_ira), before any computer voice or chirps.
"""
import json
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
VOICE_TEST = ("voice_test", "Ira", "Hi! I am Ira. Shall we go find some memories?")  # scripts/voice.gd TEST_LINE

GUIDE = """# Recording real voices for SHUNYA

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

"""


def main():
    with open(os.path.join(ROOT, "data", "dialogue.json"), encoding="utf-8") as f:
        data = json.load(f)
    rows = []
    for conv_id, lines in data.get("conversations", {}).items():
        for n, line in enumerate(lines, 1):
            rows.append(("%s_%d" % (conv_id, n), line.get("speaker", ""), line.get("text", "")))
    for key in data:
        if key.startswith("memories"):
            for n, item in enumerate(data[key], 1):
                text = item.get("text", "") if isinstance(item, dict) else str(item)
                rows.append(("%s_%d" % (key, n), "Ira", text))
    rows.append(VOICE_TEST)
    out = [GUIDE]
    for speaker in data.get("speakers", {}):
        mine = [r for r in rows if r[1] == speaker]
        if not mine:
            continue
        folder = speaker.lower().replace(" ", "_")
        out.append("### %s (`voice/%s/`, %d lines)\n\n| line_id | text |\n|---|---|\n" % (speaker, folder, len(mine)))
        for line_id, _, text in mine:
            out.append("| `%s` | %s |\n" % (line_id, text.replace("|", "\\|")))
        out.append("\n")
    others = [r for r in rows if r[1] not in data.get("speakers", {})]
    if others:
        out.append("### Other speakers\n\n| line_id | speaker | text |\n|---|---|---|\n")
        for line_id, speaker, text in others:
            out.append("| `%s` | %s | %s |\n" % (line_id, speaker, text))
    os.makedirs(os.path.join(ROOT, "voice"), exist_ok=True)
    with open(os.path.join(ROOT, "voice", "README.md"), "w", encoding="utf-8") as f:
        f.write("".join(out).rstrip() + "\n")
    print("voice/README.md: %d lines" % len(rows))


if __name__ == "__main__":
    main()
