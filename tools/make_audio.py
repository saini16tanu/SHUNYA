#!/usr/bin/env python3
"""SHUNYA's sounds and music, synthesized from scratch (no samples, no downloads, stdlib only).

    python3 tools/make_audio.py        # writes art/sfx/*.wav and art/music/*.wav

Everything is 22050 Hz, 16-bit mono. Looping files (music, hums, crackle) get a WAV "smpl" loop
chunk, so Godot's importer loops them by itself (loop mode "Detect From WAV"). Music is mixed
"round the circle": notes that ring past the end wrap to the start, so the loop has no seam.
The random seed is fixed, so running it again gives the same files.
"""
import math
import os
import random
import struct
import wave

SR = 22050
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art")
TAU = 2.0 * math.pi
rng = random.Random(7)


# ---- building blocks ---------------------------------------------------------------------------

def n(seconds):
    return int(seconds * SR)


def silence(seconds):
    return [0.0] * n(seconds)


def noise(seconds):
    return [rng.uniform(-1.0, 1.0) for _ in range(n(seconds))]


def lowpass(sig, cutoff):
    """One-pole low-pass; `cutoff` is a number (Hz) or a function of time (s)."""
    out, y = [], 0.0
    for i, x in enumerate(sig):
        c = cutoff(i / SR) if callable(cutoff) else cutoff
        a = 1.0 - math.exp(-TAU * c / SR)
        y += a * (x - y)
        out.append(y)
    return out


def highpass(sig, cutoff):
    low = lowpass(sig, cutoff)
    return [x - l for x, l in zip(sig, low)]


def band(sig, low_hz, high_hz):
    return lowpass(highpass(sig, low_hz), high_hz)


def env(sig, attack, decay_rate):
    """Quick attack, then exponential decay (decay_rate = 1/seconds)."""
    out = []
    for i, x in enumerate(sig):
        t = i / SR
        a = min(t / attack, 1.0) if attack > 0 else 1.0
        out.append(x * a * math.exp(-t * decay_rate))
    return out


def tone(freq, seconds, shape="sine", phase=0.0):
    out, p = [], phase
    for i in range(n(seconds)):
        f = freq(i / SR) if callable(freq) else freq
        p += TAU * f / SR
        if shape == "sine":
            out.append(math.sin(p))
        elif shape == "tri":
            out.append(2.0 / math.pi * math.asin(math.sin(p)))
        else:  # soft square: sine + a little 3rd harmonic
            out.append(math.sin(p) + 0.3 * math.sin(3.0 * p))
    return out


def mix(*parts, length=None):
    """Sum signals. Each part is a list, or (list, start_seconds, gain)."""
    items = [p if isinstance(p, tuple) else (p, 0.0, 1.0) for p in parts]
    total = length if length is not None else max(n(s) + len(sig) for sig, s, _ in items)
    out = [0.0] * total
    for sig, start, gain in items:
        o = n(start)
        for i, x in enumerate(sig):
            if 0 <= o + i < total:
                out[o + i] += x * gain
    return out


def fade_edges(sig, seconds=0.005):
    k = max(1, n(seconds))
    for i in range(min(k, len(sig))):
        g = i / k
        sig[i] *= g
        sig[-1 - i] *= g
    return sig


def write(path, sig, peak=0.85, loop=False):
    biggest = max(1e-9, max(abs(x) for x in sig))
    data = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, x * peak / biggest)) * 32767)) for x in sig)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    if loop:
        _add_loop_chunk(path, len(sig))
    print("  %-34s %5.2f s%s" % (os.path.relpath(path, ROOT), len(sig) / SR, "  (loop)" if loop else ""))


def _add_loop_chunk(path, frames):
    """Append a 'smpl' chunk with one forward loop over the whole file, and fix the RIFF size."""
    chunk = struct.pack("<9I", 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0)
    chunk += struct.pack("<6I", 0, 0, 0, frames - 1, 0, 0)
    with open(path, "r+b") as f:
        f.seek(0, 2)
        f.write(b"smpl" + struct.pack("<I", len(chunk)) + chunk)
        size = f.tell()
        f.seek(4)
        f.write(struct.pack("<I", size - 8))


def wrap_add(buf, sig, start_index, gain=1.0):
    """Add `sig` into the loop buffer, wrapping past the end back to the start (seamless loops)."""
    L = len(buf)
    for i, x in enumerate(sig):
        buf[(start_index + i) % L] += x * gain


def loop_echo(buf, delay, feedback, rounds=3):
    """A soft echo that also wraps round the loop (two passes settle it)."""
    d = n(delay)
    L = len(buf)
    out = buf[:]
    for _ in range(rounds):
        for i in range(L):
            out[i] = buf[i] + feedback * out[(i - d) % L]
    return out


def midi(note):
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


# ---- instruments -------------------------------------------------------------------------------

def music_box(freq, seconds=1.6):
    a = tone(freq, seconds)
    b = tone(freq * 2.0, seconds)
    c = tone(freq * 3.01, seconds)
    return env([x + 0.25 * y + 0.08 * z for x, y, z in zip(a, b, c)], 0.004, 3.0)


def pad(freq, seconds):
    a = tone(freq * 0.997, seconds, "tri")
    b = tone(freq * 1.003, seconds, "tri")
    out = []
    for i, (x, y) in enumerate(zip(a, b)):
        t = i / SR
        g = min(t / 1.2, 1.0) * min((seconds - t) / 1.2, 1.0)
        out.append((x + y) * 0.5 * max(g, 0.0))
    return lowpass(out, 1200)


def pluck(freq, seconds=1.0, brightness=0.5):
    """Karplus-Strong plucked string: a short noise burst ringing through a tuned delay."""
    period = max(2, int(SR / freq))
    ring = [rng.uniform(-1.0, 1.0) for _ in range(period)]
    out = []
    for i in range(n(seconds)):
        x = ring[i % period]
        nxt = ring[(i + 1) % period]
        ring[i % period] = (x * brightness + nxt * (1.0 - brightness)) * 0.996
        out.append(x)
    return fade_edges(out, 0.01)


def flute(freq, seconds):
    out = []
    p = 0.0
    for i in range(n(seconds)):
        t = i / SR
        vib = 1.0 + 0.004 * math.sin(TAU * 5.0 * t) * min(t / 0.3, 1.0)
        p += TAU * freq * vib / SR
        g = min(t / 0.06, 1.0) * min((seconds - t) / 0.12, 1.0)
        out.append((math.sin(p) + 0.15 * math.sin(2 * p)) * max(g, 0.0))
    breath = lowpass(noise(seconds), 2500)
    return [x + 0.03 * b for x, b in zip(out, breath)]


def bass(freq, seconds):
    return env(tone(freq, seconds, "tri"), 0.01, 4.0)


def shaker(seconds=0.08):
    return env(highpass(noise(seconds), 5000), 0.002, 45.0)


# ---- sound effects -----------------------------------------------------------------------------

def make_sfx():
    out = os.path.join(ROOT, "sfx")
    print("sfx:")
    for k in range(1, 4):  # footsteps on paper: a crinkly brush plus a soft heel tap
        crinkle = env(band(noise(0.09), 1200 + 400 * k, 5200), 0.003, 40.0)
        tap = env(tone(110 + 15 * k, 0.06), 0.002, 50.0)
        write(os.path.join(out, "step_%d.wav" % k), mix(crinkle, (tap, 0.0, 0.5)), peak=0.6)

    whoosh = env(lowpass(noise(0.22), lambda t: 600 + 5000 * t), 0.02, 12.0)
    rise = env(tone(lambda t: 280 + 900 * t, 0.2), 0.01, 14.0)
    write(os.path.join(out, "jump.wav"), mix(whoosh, (rise, 0.0, 0.25)), peak=0.6)

    long_air = lowpass(noise(0.7), lambda t: 500 + 3500 * math.sin(math.pi * min(t / 0.7, 1.0)))
    long_air = [x * math.sin(math.pi * min(i / n(0.7), 1.0)) ** 0.7 for i, x in enumerate(long_air)]
    long_rise = env(tone(lambda t: 220 + 500 * t, 0.5, "tri"), 0.02, 5.0)
    write(os.path.join(out, "long_jump.wav"), mix(long_air, (long_rise, 0.0, 0.2)), peak=0.65)

    rip = silence(1.0)  # a paper page tearing: a dense run of crackles over a ripping hiss
    for _ in range(140):
        at = rng.randrange(n(0.85))
        tick = env(band(noise(0.012), 1500, 7000), 0.0005, 250.0)
        wrap_add(rip, tick, at, rng.uniform(0.3, 1.0))
    hiss = band(noise(1.0), 900, 5000)
    hiss = [h * min(i / n(0.05), 1.0) * max(0.0, 1.0 - i / n(0.95)) for i, h in enumerate(hiss)]
    write(os.path.join(out, "rip.wav"), mix(rip, (hiss, 0.0, 0.5)), peak=0.75)

    thump = env(tone(lambda t: 120 - 200 * t, 0.16), 0.002, 22.0)
    paper = env(lowpass(noise(0.12), 2500), 0.002, 35.0)
    write(os.path.join(out, "land.wav"), mix(thump, (paper, 0.0, 0.5)), peak=0.7)

    sweep = lowpass(noise(0.5), lambda t: 300 + 7000 * math.sin(math.pi * min(t / 0.5, 1.0)))
    sweep = [x * math.sin(math.pi * min(i / n(0.5), 1.0)) for i, x in enumerate(sweep)]
    chirp = env(tone(lambda t: 200 + 1800 * t * t * 4, 0.4, "sine"), 0.05, 6.0)
    sparkle = env(tone(2400, 0.3) , 0.01, 10.0)
    write(os.path.join(out, "teleport.wav"), mix(sweep, (chirp, 0.0, 0.25), (sparkle, 0.25, 0.1)), peak=0.75)

    def crumple(seconds, density):
        sig = silence(seconds)
        for _ in range(int(seconds * density)):
            at = rng.randrange(len(sig) - n(0.01))
            click = env(highpass(noise(0.01), 2000), 0.0005, 300.0)
            wrap_add(sig, click, at, rng.uniform(0.3, 1.0))
        return sig
    fold_air = lowpass(noise(0.4), lambda t: 400 + 2500 * math.sin(math.pi * min(t / 0.4, 1.0)))
    fold_air = [x * math.sin(math.pi * min(i / n(0.4), 1.0)) for i, x in enumerate(fold_air)]
    write(os.path.join(out, "fold.wav"), mix((crumple(0.15, 160), 0.0, 1.0), (crumple(0.12, 160), 0.22, 0.8), (fold_air, 0.0, 0.6)), peak=0.7)

    def bell(freq, seconds=1.6):
        a = tone(freq, seconds)
        b = tone(freq * 2.76, seconds)
        c = tone(freq * 5.4, seconds)
        return env([x + 0.35 * y + 0.12 * z for x, y, z in zip(a, b, c)], 0.003, 3.5)
    write(os.path.join(out, "yaad.wav"), mix(bell(midi(88)), (bell(midi(95)), 0.09, 0.7), (bell(midi(100)), 0.18, 0.4)), peak=0.6)

    cracks = silence(0.9)
    for k in range(9):  # glass splitting: sharp ticks speeding up
        at = n(0.012 * k * k * 0.25 + 0.005 * k)
        tick = env(highpass(noise(0.02), 3000), 0.0003, 160.0)
        wrap_add(cracks, tick, at, 1.0 - k * 0.06)
    ring = env(mix(tone(3150, 0.9), (tone(4730, 0.9), 0.0, 0.5)), 0.002, 6.0)
    magic = env(tone(lambda t: 400 + 500 * t, 0.9, "tri"), 0.25, 3.0)
    write(os.path.join(out, "crack.wav"), mix(cracks, (ring, 0.0, 0.18), (magic, 0.1, 0.2)), peak=0.8)

    for k, (deep, top) in enumerate([(55.0, 440.25), (41.25, 330.0)]):  # mirror hum, Gehra-Keeda hum
        L = 4.0  # every frequency has a whole number of cycles in 4 s, so the loop is seamless
        a, b, c = tone(deep, L), tone(deep * 1.5, L), tone(top, L)
        hum = []
        for i in range(n(L)):
            t = i / SR
            wob = 0.75 + 0.25 * math.sin(TAU * 0.5 * t)
            hum.append((a[i] + 0.5 * b[i]) * wob + 0.08 * c[i] * (0.5 + 0.5 * math.sin(TAU * 0.25 * t)))
        write(os.path.join(out, ["wormhole_hum.wav", "gehra_hum.wav"][k]), hum, peak=0.6, loop=True)

    blip = env(tone(620, 0.045, "square"), 0.002, 60.0)
    write(os.path.join(out, "blip.wav"), fade_edges(blip), peak=0.5)

    L = 3.0  # Vismriti: sparse dry crackles over a low, uneasy whisper
    crackle = silence(L)
    for _ in range(int(L * 22)):
        at = rng.randrange(len(crackle))
        pop = env(band(noise(0.025), 800, 6000), 0.0005, rng.uniform(80, 250))
        wrap_add(crackle, pop, at, rng.uniform(0.2, 1.0))
    whisper = band(noise(L), 300, 1500)
    rumble = tone(40.0, L)
    sig = [c + 0.12 * w + 0.15 * r * (0.6 + 0.4 * math.sin(TAU * i / n(L))) for i, (c, w, r) in enumerate(zip(crackle, whisper, rumble))]
    write(os.path.join(out, "vismriti_crackle.wav"), sig, peak=0.6, loop=True)

    nope = mix(env(tone(180, 0.12, "square"), 0.005, 15.0), (env(tone(140, 0.14, "square"), 0.005, 12.0), 0.11, 1.0))
    write(os.path.join(out, "nope.wav"), lowpass(nope, 1500), peak=0.5)

    click = env(mix(band(noise(0.03), 1500, 6000), (tone(900, 0.03), 0.0, 0.4)), 0.001, 120.0)
    write(os.path.join(out, "click.wav"), click, peak=0.45)

    chord = [midi(m) for m in (76, 81, 83, 88, 93)]  # chapter end: a rising music-box chord
    write(os.path.join(out, "chapter_end.wav"), mix(*[(music_box(f, 2.5), 0.18 * k, 1.0) for k, f in enumerate(chord)]), peak=0.7)


# ---- gibberish voices ("babble") ---------------------------------------------------------------

def resonator(sig, freq, bandwidth):
    """Two-pole resonant band-pass (a vowel formant)."""
    r = math.exp(-math.pi * bandwidth / SR)
    c1 = 2.0 * r * math.cos(TAU * freq / SR)
    c2 = -r * r
    gain = 1.0 - r
    out, y1, y2 = [], 0.0, 0.0
    for x in sig:
        y = gain * x + c1 * y1 + c2 * y2
        out.append(y)
        y2, y1 = y1, y
    return out


VOWELS = {"a": (800, 1250), "e": (480, 1900), "i": (310, 2350), "o": (520, 920), "u": (360, 760)}


def syllable(f0, vowel, seconds, glide, breath):
    """One cute syllable: a buzzy pulse train at pitch f0 (gliding by `glide`), shaped by the two
    formants of `vowel`, with a quick soft attack and a short tail - Animal Crossing style."""
    f1, f2 = VOWELS[vowel]
    src, p = [], 0.0
    total = n(seconds)
    for i in range(total):
        t = i / total
        f = f0 * (1.0 + glide * (t - 0.3))
        p += f / SR
        src.append(2.0 * (p % 1.0) - 1.0)  # sawtooth: rich in harmonics for the formants to shape
    src = [x + breath * rng.uniform(-1.0, 1.0) for x in src]
    voiced = [a + 0.7 * b for a, b in zip(resonator(src, f1, 90), resonator(src, f2, 120))]
    shaped = []
    for i, x in enumerate(voiced):
        t = i / SR
        attack = min(t / 0.008, 1.0)
        release = min((seconds - t) / 0.03, 1.0)
        shaped.append(x * attack * max(release, 0.0))
    return lowpass(shaped, 5000)


CHIRP_SHAPES = {  # pitch contour per vowel: (start, middle, end) as multiples of the base pitch
    "a": (1.0, 1.25, 1.05), "e": (0.95, 1.1, 1.3), "i": (1.15, 1.35, 1.45), "o": (1.2, 1.05, 0.9), "u": (0.95, 0.85, 1.1),
}


def chirp(f0, vowel, seconds, wobble, warmth):
    """One cute, soft chirp: a pure sine (plus a little 2nd harmonic for `warmth`) that glides along
    the vowel's contour, with a tiny vibrato (`wobble`), a soft attack and a round tail. No buzz,
    no harsh edges: easy on the ears even when many play in a row."""
    a, b, c = CHIRP_SHAPES[vowel]
    out, p = [], 0.0
    total = n(seconds)
    for i in range(total):
        t = i / total
        shape = a + (b - a) * (t / 0.5) if t < 0.5 else b + (c - b) * ((t - 0.5) / 0.5)
        f = f0 * shape * (1.0 + wobble * math.sin(TAU * 28.0 * i / SR))
        p += TAU * f / SR
        x = math.sin(p) + warmth * math.sin(2.0 * p) + 0.08 * math.sin(3.0 * p)
        attack = min(t * total / SR / 0.012, 1.0)
        tail = math.sin(math.pi * min(t, 1.0)) ** 0.6
        out.append(x * attack * tail)
    return lowpass(out, 3800)


def make_babble():
    """Per-character chirp banks. Chhotu: high, quick squeaks with a wobble. Ira: lower, warmer."""
    print("chirps:")
    out = os.path.join(ROOT, "sfx")
    for who, f0, seconds, wobble, warmth in [("chhotu", 880.0, 0.075, 0.03, 0.12), ("ira", 520.0, 0.1, 0.012, 0.3)]:
        for vowel in "aeiou":
            write(os.path.join(out, "voice_%s_%s.wav" % (who, vowel)), chirp(f0, vowel, seconds, wobble, warmth), peak=0.45)


# ---- music -------------------------------------------------------------------------------------

def make_room_night():
    """Ira's room: slow and calm. Soft pads, a sparse music box, a slow echo. 66 BPM, 8 bars."""
    beat = 60.0 / 66.0
    bars = 8
    L = n(beat * 4 * bars)
    buf = [0.0] * L
    chords = [(57, 60, 64, 71), (53, 57, 60, 64), (48, 55, 59, 64), (55, 59, 62, 64)]  # Am9 Fmaj7 Cmaj7 G6
    for c, chord in enumerate(chords):
        start = n(beat * 8 * c)
        for note in chord:
            wrap_add(buf, pad(midi(note), beat * 8 + 1.2), start, 0.11)
        wrap_add(buf, bass(midi(chord[0] - 12), beat * 3), start, 0.25)
        wrap_add(buf, bass(midi(chord[0] - 12), beat * 3), start + n(beat * 4), 0.18)
    melody = [  # (beat, midi note) - a lullaby on the music box
        (0, 76), (1.5, 72), (2, 74), (3, 71), (4, 72), (6, 69),
        (8, 72), (9.5, 69), (10, 72), (11, 76), (12, 74),
        (16, 76), (17.5, 79), (18, 76), (19, 74), (20, 72), (22, 71),
        (24, 74), (25, 71), (26, 67), (27, 69), (28, 71),
    ]
    for at, note in melody:
        wrap_add(buf, music_box(midi(note), 2.0), n(beat * at), 0.22)
    for k in range(bars * 2):  # very quiet high sparkles on the off-beats
        if rng.random() < 0.6:
            wrap_add(buf, music_box(midi(rng.choice([84, 88, 91, 93])), 1.2), n(beat * (k * 2 + 1.5)), 0.05)
    buf = loop_echo(buf, beat * 0.75, 0.35)
    write(os.path.join(ROOT, "music", "room_night.wav"), buf, peak=0.55, loop=True)


def make_outside():
    """Outside: gentle adventure. Plucked strings, a soft flute tune, bass, light shaker. 96 BPM."""
    beat = 60.0 / 96.0
    bars = 8
    L = n(beat * 4 * bars)
    buf = [0.0] * L
    chords = [(50, 54, 57, 62), (47, 50, 54, 59), (43, 47, 50, 55), (45, 49, 52, 57)]  # D Bm G A
    pattern = [0, 2, 1, 3, 2, 1, 3, 2]  # arpeggio order across 8 eighth notes
    for bar in range(bars):
        chord = chords[(bar // 2) % 4]
        bar_start = beat * 4 * bar
        for e in range(8):
            note = chord[pattern[e]] + 12
            wrap_add(buf, pluck(midi(note), 1.0, 0.55), n(bar_start + e * beat * 0.5), 0.16)
        wrap_add(buf, bass(midi(chord[0] - 12), beat * 1.8), n(bar_start), 0.38)
        wrap_add(buf, bass(midi(chord[0] - 5), beat * 1.6), n(bar_start + beat * 2), 0.28)
        for e in range(8):
            if e % 2 == 1:
                wrap_add(buf, shaker(), n(bar_start + e * beat * 0.5), 0.07 if e != 5 else 0.1)
    tune = [  # (beat, midi, length in beats) - D major pentatonic
        (0, 74, 1.5), (1.5, 76, 0.5), (2, 78, 1), (3, 81, 1), (4, 78, 2), (6, 76, 2),
        (8, 74, 1), (9, 71, 1), (10, 74, 1.5), (11.5, 76, 0.5), (12, 74, 4),
        (16, 78, 1.5), (17.5, 81, 0.5), (18, 83, 1), (19, 81, 1), (20, 78, 2), (22, 76, 2),
        (24, 76, 1), (25, 78, 1), (26, 76, 1), (27, 73, 1), (28, 74, 4),
    ]
    for at, note, length in tune:
        wrap_add(buf, flute(midi(note), beat * length * 0.95), n(beat * at + beat * 16), 0.13)  # tune enters in bar 5
        wrap_add(buf, flute(midi(note - 12), beat * length * 0.95), n(beat * at + beat * 16), 0.04)
    buf = loop_echo(buf, beat * 0.5, 0.22)
    write(os.path.join(ROOT, "music", "outside.wav"), buf, peak=0.55, loop=True)


def make_neon():
    """Chamak Nagar: a neon night. Square-ish plucks in A minor, a soft kick, hats, deep bass. 112 BPM."""
    beat = 60.0 / 112.0
    bars = 8
    buf = [0.0] * n(beat * 4 * bars)
    chords = [(57, 60, 64, 69), (53, 57, 60, 65), (48, 52, 55, 60), (55, 59, 62, 67)]  # Am F C G
    arp = [0, 1, 2, 3, 2, 1, 3, 2]
    for bar in range(bars):
        chord = chords[bar % 4]
        start = beat * 4 * bar
        for e in range(8):
            note = chord[arp[e]] + 12
            pluck_tone = env(tone(midi(note), 0.35, "square"), 0.003, 9.0)
            wrap_add(buf, lowpass(pluck_tone, 2600), n(start + e * beat * 0.5), 0.09)
        for b in range(4):
            kick = env(tone(lambda t: 110 - 300 * t if t < 0.25 else 35, 0.25), 0.002, 14.0)
            wrap_add(buf, kick, n(start + b * beat), 0.5)
            wrap_add(buf, shaker(0.05), n(start + b * beat + beat * 0.5), 0.06)
        wrap_add(buf, bass(midi(chord[0] - 24), beat * 3.5), n(start), 0.42)
    for at, note in [(16, 76), (17, 79), (18, 81), (20, 79), (22, 76), (24, 74), (26, 72), (28, 74)]:
        wrap_add(buf, flute(midi(note), beat * 1.6), n(beat * at), 0.08)  # a shy lead in the second half
    buf = loop_echo(buf, beat * 0.75, 0.28)
    write(os.path.join(ROOT, "music", "neon_night.wav"), buf, peak=0.5, loop=True)


def make_quest_sfx():
    """Patang Utsav sounds: temple bell, splash, squash (to 1D), portal, lamp, seam (parallel roof)."""
    print("quest sfx:")
    out = os.path.join(ROOT, "sfx")
    ring = mix(*[(env(tone(f, 2.2), 0.002, d), 0.0, g) for f, d, g in [(660, 1.6, 0.5), (1320 * 1.01, 2.4, 0.25), (1980 * 0.99, 3.2, 0.15), (2640, 4.5, 0.08)]])
    write(os.path.join(out, "bell.wav"), ring, peak=0.7)
    drop = env(tone(lambda t: 900 - 2400 * t if t < 0.25 else 300, 0.3), 0.002, 9.0)
    spray = env(band(noise(0.7), 600, 4000), 0.01, 5.0)
    write(os.path.join(out, "splash.wav"), mix((drop, 0.0, 0.5), (spray, 0.03, 0.8)), peak=0.7)
    squish = env(tone(lambda t: 500 - 380 * t, 0.35, "tri"), 0.004, 7.0)
    zip_line = env(tone(lambda t: 1600 + 1200 * t, 0.2), 0.002, 14.0)
    write(os.path.join(out, "squash.wav"), mix((squish, 0.0, 0.7), (zip_line, 0.08, 0.3)), peak=0.7)
    swirl = [math.sin(TAU * (300 + 500 * (i / n(0.6))) * i / SR) * math.sin(math.pi * i / n(0.6)) * (0.6 + 0.4 * math.sin(TAU * 18 * i / SR)) for i in range(n(0.6))]
    write(os.path.join(out, "portal.wav"), lowpass(swirl, 3000), peak=0.6)
    glow = mix(*[(env(tone(f, 1.4), 0.03, 2.5), 0.0, 0.3) for f in (midi(72), midi(76), midi(79))])
    write(os.path.join(out, "lamp.wav"), glow, peak=0.6)
    stitch = mix(*[(env(tone(lambda t, k=k: 700 + 140 * k + 900 * t, 0.12), 0.002, 25.0), 0.07 * k, 0.4) for k in range(6)])
    write(os.path.join(out, "seam.wav"), mix((stitch, 0.0, 1.0), (env(tone(110, 0.8), 0.05, 3.0), 0.0, 0.5)), peak=0.7)


if __name__ == "__main__":
    make_sfx()
    print("music:")
    make_room_night()
    make_outside()
    make_babble()  # last, so it doesn't shift the random numbers the music uses
    make_neon()
    make_quest_sfx()  # last, so it doesn't shift the random numbers anything above uses
