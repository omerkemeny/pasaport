#!/usr/bin/env python3
"""Pre-records every Romanian string of the course with a natural neural voice and packs the clips
into the app, so learners hear a human-sounding teacher instead of the phone's robotic system voice.

Voice: "Liana" for Piper (https://huggingface.co/eduardem/piper-liana-romanian), licence CC BY-NC 4.0 —
non-commercial use with attribution, which fits this free study-group app (credited in Settings → About).
Synthesis runs offline on this Mac; nothing is sent anywhere.

Usage (with the Python that has `piper-tts` installed; see tools/voice-setup.sh):
    python tools/make_voice.py --list            # just count what would be recorded
    python tools/make_voice.py                   # record what is missing, then pack
Outputs: Pasaport/Pasaport/Resources/voice/voice.pack (all clips, concatenated AAC files)
         Pasaport/Pasaport/Resources/voice/voice.idx  (JSON: key -> [offset, length])
"""
import glob
import hashlib
import json
import os
import re
import subprocess
import sys
import wave
from concurrent.futures import ProcessPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UNITS = os.path.join(ROOT, "content-src", "units")
CACHE = os.path.join(ROOT, "build", "tts", "cache")
MODEL = os.path.join(ROOT, "build", "tts", "model", "ro_RO-liana-high.onnx")
OUT = os.path.join(ROOT, "Pasaport", "Pasaport", "Resources", "voice")

# A little slower than the model's natural pace: these listeners are learners.
LENGTH_SCALE = 1.12
DROP = set('.,!?;:"„”“…')

EXTRA = [
    "Bună ziua! Bine ați venit.", "Bună dimineața", "Bună ziua", "Bună seara", "Bravo!", "Foarte bine!",
    "Hai să încercăm din nou.", "Corect", "Nu încă", "Aproape", "Pașaport", "România",
]


def speakable(text):
    """Must match `Speech.speakable` in the app: blanks and the first bracketed note are not read."""
    t = text.replace("___", " ")
    t = re.sub(r"\([^)]*\)", "", t, count=1)
    return t.strip()


def key_for(text):
    """Must match `VoiceBank.key(for:)` in the app."""
    norm = " ".join(speakable(text).lower().split())
    return hashlib.sha256(norm.encode("utf-8")).hexdigest()[:16]


def tiles(sentence):
    return "".join(" " if c in DROP else c for c in sentence).split()


def collect():
    """Every Romanian string the app can read aloud -> {key: text}."""
    texts = {}

    def add(t):
        if not isinstance(t, str):
            return
        s = " ".join(speakable(t).split())
        # Only real Romanian text: skip empties and anything with Hebrew letters.
        if not s or re.search(r"[֐-׿]", s) or not re.search(r"[A-Za-zăâîșțĂÂÎȘȚ0-9]", s):
            return
        texts.setdefault(key_for(s), s)

    for path in sorted(glob.glob(os.path.join(UNITS, "*.json"))):
        unit = json.load(open(path, encoding="utf-8"))
        add(unit.get("titleRo"))
        for card in unit.get("guide", []):
            for e in card.get("examples") or []:
                add(e.get("ro"))
        for lesson in unit.get("lessons", []):
            for ex in lesson.get("exercises", []):
                ro, answer = ex.get("ro"), ex.get("answer")
                add(ro)
                if ro and answer and "___" in ro:
                    add(ro.replace("___", answer))
                if ex.get("type") in ("build", "type", "listen"):
                    add(answer)
                add(ex.get("model"))
                for o in ex.get("options") or []:
                    if isinstance(o, str):
                        add(o)
                for p in ex.get("pairs") or []:
                    add(p.get("ro"))
                if ex.get("type") == "build" and answer:
                    for w in tiles(answer):
                        add(w)
                    for d in ex.get("distractors") or []:
                        for w in tiles(d):
                            add(w)
    # The words on each lesson's "before you start" page have a speaker of their own.
    for path in sorted(glob.glob(os.path.join(ROOT, "content-src", "glosses", "*.json"))):
        notes = json.load(open(path, encoding="utf-8"))
        for lesson in (notes.get("lessons") or {}).values():
            for word in lesson.get("words") or []:
                add(word.get("ro"))
    for t in EXTRA:
        add(t)
    return texts


_voice = None


def _synth(job):
    """Runs in a worker process: text -> WAV -> AAC (m4a)."""
    global _voice
    key, text = job
    m4a = os.path.join(CACHE, key + ".m4a")
    if os.path.exists(m4a) and os.path.getsize(m4a) > 500:
        return key, 0.0
    from piper import PiperVoice
    from piper.config import SynthesisConfig
    if _voice is None:
        _voice = PiperVoice.load(MODEL)
    wav = os.path.join(CACHE, key + ".wav")
    # A lone word with no punctuation can be clipped; a full stop gives it a natural ending.
    spoken = text if text[-1] in ".!?…" else text + "."
    with wave.open(wav, "wb") as w:
        _voice.synthesize_wav(spoken, w, syn_config=SynthesisConfig(length_scale=LENGTH_SCALE))
    with wave.open(wav) as w:
        seconds = w.getnframes() / w.getframerate()
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "32000", wav, m4a], check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    os.remove(wav)
    return key, seconds


def main():
    texts = collect()
    chars = sum(len(t) for t in texts.values())
    print(f"{len(texts)} clips, {chars} characters")
    if "--list" in sys.argv:
        return
    os.makedirs(CACHE, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    jobs = sorted(texts.items())
    todo = [j for j in jobs if not os.path.exists(os.path.join(CACHE, j[0] + ".m4a"))]
    print(f"to record: {len(todo)}")
    total = 0.0
    workers = max(2, min(8, (os.cpu_count() or 4) - 2))
    with ProcessPoolExecutor(max_workers=workers) as pool:
        for i, (key, seconds) in enumerate(pool.map(_synth, todo, chunksize=8), 1):
            total += seconds
            if i % 250 == 0:
                print(f"  {i}/{len(todo)} recorded ({total / 60:.1f} min of audio)", flush=True)

    # Pack every clip that is still needed into one file plus an index.
    index = {}
    offset = 0
    pack_path = os.path.join(OUT, "voice.pack")
    with open(pack_path, "wb") as pack:
        for key, _ in jobs:
            path = os.path.join(CACHE, key + ".m4a")
            if not os.path.exists(path):
                continue
            data = open(path, "rb").read()
            pack.write(data)
            index[key] = [offset, len(data)]
            offset += len(data)
    with open(os.path.join(OUT, "voice.idx"), "w", encoding="utf-8") as f:
        json.dump(index, f, separators=(",", ":"))
    print(f"packed {len(index)} clips, {offset / 1e6:.1f} MB -> {pack_path}")


if __name__ == "__main__":
    main()
