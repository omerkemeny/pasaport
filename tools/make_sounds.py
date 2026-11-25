#!/usr/bin/env python3
"""Synthesise the game's sound effects as small WAV files (no samples, no downloads).

Sound direction: soft and warm, like felt mallets on a wooden marimba heard in a quiet room.
Low-mid register, slow-ish attacks (no clicks), almost pure tones, everything low-passed and quiet.
Nothing here should ever feel sharp, even on phone speakers at full volume.
"""
import math
import os
import struct
import wave

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Pasaport", "Pasaport", "Resources", "sounds")

NOTE = {"C": -9, "C#": -8, "D": -7, "D#": -6, "E": -5, "F": -4, "F#": -3, "G": -2, "G#": -1, "A": 0, "A#": 1, "B": 2}


def hz(name):
    """'E4' -> frequency."""
    pitch, octave = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((NOTE[pitch] + (octave - 4) * 12) / 12)


def mix_into(buf, sound, at_seconds, gain=1.0):
    start = int(at_seconds * SR)
    need = start + len(sound)
    if need > len(buf):
        buf.extend([0.0] * (need - len(buf)))
    for i, s in enumerate(sound):
        buf[start + i] += s * gain


def mallet(freq, dur, attack=0.014, decay=4.5, warmth=0.22):
    """Felt mallet on wood: a nearly pure tone with a rounded attack and a calm exponential tail.

    `warmth` adds a little second harmonic (an octave up) that dies twice as fast, which reads as
    "wooden" rather than "electronic". There are no inharmonic partials: those are what sound glassy.
    """
    n = int(SR * dur)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        # Raised-cosine attack: no click at the start.
        a = 0.5 - 0.5 * math.cos(math.pi * min(1.0, t / attack))
        body = math.exp(-decay * t)
        s = math.sin(2 * math.pi * freq * t) * body
        s += warmth * math.sin(2 * math.pi * 2 * freq * t) * math.exp(-decay * 2.2 * t)
        # A breath of sub-octave gives weight on small speakers without adding brightness.
        s += 0.12 * math.sin(2 * math.pi * 0.5 * freq * t) * math.exp(-decay * 1.4 * t)
        out[i] = a * s
    return out


def pad(freq, dur, attack=0.18, release=0.5):
    """Very soft sustained tone for the endings (swells in and out)."""
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        a = 0.5 - 0.5 * math.cos(math.pi * min(1.0, t / attack))
        r = 0.5 - 0.5 * math.cos(math.pi * min(1.0, (dur - t) / release))
        trem = 1 + 0.03 * math.sin(2 * math.pi * 4.2 * t)
        out.append(a * r * trem * (math.sin(2 * math.pi * freq * t) + 0.15 * math.sin(2 * math.pi * 2 * freq * t)))
    return out


def knock(freq, dur, drop=0.75):
    """Soft knock on wood / felt thump: a low sine whose pitch settles slightly, no noise."""
    n = int(SR * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        k = t / dur
        f = freq * (drop + (1 - drop) * math.exp(-9 * k))
        phase += 2 * math.pi * f / SR
        a = 0.5 - 0.5 * math.cos(math.pi * min(1.0, t / 0.006))
        out.append(a * math.sin(phase) * math.exp(-7 * k))
    return out


def lowpass(buf, cutoff=2600.0, passes=2):
    """One-pole low-pass, applied twice: rolls off everything that could sound sharp."""
    out = list(buf)
    alpha = 1 - math.exp(-2 * math.pi * cutoff / SR)
    for _ in range(passes):
        y = 0.0
        for i, x in enumerate(out):
            y += alpha * (x - y)
            out[i] = y
    return out


def room(buf, delay=0.055, feedback=0.3, wet=0.2, tail=0.4):
    """Small warm room: one feedback delay, itself low-passed so the echoes are darker than the source."""
    d = int(delay * SR)
    out = list(buf) + [0.0] * int(tail * SR)
    line = [0.0] * len(out)
    lp = 0.0
    for i in range(len(out)):
        delayed = line[i - d] if i >= d else 0.0
        lp += 0.25 * (delayed - lp)
        line[i] = out[i] + lp * feedback
        out[i] = out[i] + lp * wet
    return out


def finish(buf, peak=0.5, fade=0.04, cutoff=2600.0):
    buf = lowpass(buf, cutoff)
    m = max(1e-9, max(abs(s) for s in buf))
    out = [s / m * peak for s in buf]
    n_fade = int(fade * SR)
    for i in range(min(n_fade, len(out))):
        out[-1 - i] *= i / n_fade
    return out


def write(name, buf):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in buf))
    print(f"{name}.wav  {len(buf) / SR:.2f}s  peak {max(abs(s) for s in buf):.2f}")


def correct():
    # A calm rising fifth, like two soft marimba bars: "mm-hm".
    buf = []
    mix_into(buf, mallet(hz("C4"), 0.5, decay=6), 0.0, 0.75)
    mix_into(buf, mallet(hz("G4"), 0.9, decay=3.6), 0.11, 1.0)
    mix_into(buf, mallet(hz("E5"), 0.7, decay=5), 0.115, 0.22)
    return finish(room(buf), peak=0.5)


def wrong():
    # Not a buzzer: one low, short, muted note stepping down. Reads as "hm, not quite".
    buf = []
    mix_into(buf, mallet(hz("A3"), 0.35, decay=8, warmth=0.1), 0.0, 0.9)
    mix_into(buf, mallet(hz("F#3"), 0.6, decay=5.5, warmth=0.1), 0.12, 1.0)
    return finish(room(buf, wet=0.1, tail=0.25), peak=0.42, cutoff=1500.0)


def complete():
    # Lesson finished: an unhurried arpeggio that opens into a soft chord.
    buf = []
    for note, at, g in [("C4", 0.00, 0.8), ("E4", 0.13, 0.8), ("G4", 0.26, 0.85), ("C5", 0.40, 0.9)]:
        mix_into(buf, mallet(hz(note), 1.1, decay=2.8), at, g)
    for note, g in (("C3", 0.35), ("G3", 0.3), ("E4", 0.3), ("G4", 0.25), ("C5", 0.2)):
        mix_into(buf, pad(hz(note), 1.9, attack=0.35, release=1.0), 0.5, g)
    return finish(room(buf, delay=0.07, feedback=0.36, wet=0.28, tail=0.7), peak=0.5)


def tap():
    # Barely there: a fingertip on paper. Only used for deliberate choices, never for navigation.
    return finish(knock(210, 0.05, drop=0.8), peak=0.16, fade=0.015, cutoff=900.0)


def pop():
    # Placing a word tile: a soft wooden "tok".
    return finish(knock(330, 0.08, drop=0.7), peak=0.26, fade=0.02, cutoff=1400.0)


def pair():
    # Two cards matched: two close, soft notes.
    buf = []
    mix_into(buf, mallet(hz("E4"), 0.3, decay=8), 0.0, 0.8)
    mix_into(buf, mallet(hz("A4"), 0.5, decay=6), 0.08, 0.9)
    return finish(room(buf, wet=0.12, tail=0.2), peak=0.38)


def combo():
    # A run of right answers: three gentle steps up.
    buf = []
    for i, note in enumerate(["G4", "C5", "E5"]):
        mix_into(buf, mallet(hz(note), 0.7, decay=4.5), i * 0.09, 0.8)
    mix_into(buf, pad(hz("C4"), 0.9, attack=0.2, release=0.5), 0.1, 0.25)
    return finish(room(buf), peak=0.46)


def stamp():
    # Passport stamp: a padded thump on the desk, then one low warm note.
    buf = []
    mix_into(buf, knock(95, 0.22, drop=0.55), 0.0, 1.0)
    mix_into(buf, knock(160, 0.12, drop=0.6), 0.004, 0.45)
    mix_into(buf, mallet(hz("G3"), 1.0, decay=3.2), 0.2, 0.5)
    mix_into(buf, mallet(hz("D4"), 1.0, decay=3.2), 0.2, 0.3)
    return finish(room(buf, wet=0.22, tail=0.5), peak=0.55, cutoff=1800.0)


def start():
    # A lesson opens: the booklet is set down on the desk, then three soft bars step up and stay open.
    # Rising and unresolved on purpose: it says "here we go", where `complete` says "done".
    buf = []
    mix_into(buf, knock(120, 0.16, drop=0.6), 0.0, 0.55)
    mix_into(buf, mallet(hz("D4"), 0.6, decay=5.5), 0.07, 0.7)
    mix_into(buf, mallet(hz("A4"), 0.8, decay=4.2), 0.20, 0.8)
    mix_into(buf, mallet(hz("D5"), 1.1, decay=3.0), 0.34, 0.6)
    mix_into(buf, pad(hz("D3"), 1.0, attack=0.25, release=0.6), 0.1, 0.2)
    return finish(room(buf, delay=0.06, feedback=0.32, wet=0.24, tail=0.55), peak=0.44, cutoff=2400.0)


def levelup():
    # Level up: the arpeggio climbs a little higher and rests on a fuller chord.
    buf = []
    for i, note in enumerate(["G3", "C4", "E4", "G4", "C5"]):
        mix_into(buf, mallet(hz(note), 1.0, decay=3.2), i * 0.1, 0.75)
    for note, g in (("C3", 0.35), ("G3", 0.3), ("E4", 0.3), ("G4", 0.28), ("C5", 0.22), ("E5", 0.12)):
        mix_into(buf, pad(hz(note), 2.2, attack=0.4, release=1.1), 0.5, g)
    return finish(room(buf, delay=0.075, feedback=0.4, wet=0.3, tail=0.8), peak=0.5)


if __name__ == "__main__":
    for name, fn in [("correct", correct), ("wrong", wrong), ("complete", complete), ("tap", tap), ("pop", pop),
                     ("pair", pair), ("combo", combo), ("stamp", stamp), ("levelup", levelup), ("start", start)]:
        write(name, fn())
