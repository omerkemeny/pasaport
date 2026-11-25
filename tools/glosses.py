#!/usr/bin/env python3
"""Word notes: what every Romanian word means *in the sentence it stands in*, plus what each lesson teaches.

The app shows these as the small note above a tapped word, as the meaning printed under a word the
learner meets for the first time, and as the "new words" list on a lesson's opening page.

Source files: content-src/glosses/<unit>.json — one per unit, written by hand / by an agent:

    {"unit": "p1-01",
     "lessons": {"p1-01-l1": {"words": [{"ro": "Bună ziua", "he": "שלום (רשמי)", "en": "hello (formal)"}],
                              "guide": [0]}},
     "sentences": [{"ro": "Am nouă ani.", "he": "אני בן תשע.", "en": "I am nine years old.",
                    "tokens": [{"w": "Am", "he": "יש לי", "en": "I have", "base": "a avea"},
                               {"w": "nouă", "he": "תשע", "en": "nine", "base": "nouă"},
                               {"w": "ani", "he": "שנים", "en": "years", "base": "an"}],
                    "phrases": [{"from": 0, "to": 2, "he": "אני בן תשע", "en": "I am nine (years old)"}]}]}

Commands:
  forms                 print every Romanian word form the notes must cover (input for tools/wikt_index.py)
  skeleton [--force]    write content-src/glosses/<unit>.json with empty notes and dictionary hints
  apply <unit> <file>   fill a unit's notes from a compact answers file (see `cmd_apply`), then validate it
  view <unit>           print a unit's notes compactly (one word per line), for reading and reviewing
  check [files…]        validate note files (all of them when no file is given)
  crosscheck            list notes that match no dictionary sense (needs build/wiktionary/index.json)
  merge [--partial]     validate everything and write the app's bundled glosses.json
                        (--partial bundles only the finished units: for development, never for release)
"""
import collections
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "content-src")
UNITS = os.path.join(SRC, "units")
GLOSSES = os.path.join(SRC, "glosses")
MATERIALS = os.path.join(ROOT, "materials")
OUT = os.path.join(ROOT, "Pasaport", "Pasaport", "Resources", "content", "glosses.json")
WIKT = os.path.join(ROOT, "build", "wiktionary", "index.json")

# Must match `Gloss.core(of:)` in the app: punctuation that is not part of a word.
EDGE = '.,!?;:"„”“…()«»—–'
HEBREW = re.compile(r"[֐-׿]")
LATIN = re.compile(r"[A-Za-zăâîșțĂÂÎȘȚ]")


def norm(word):
    return word.lower().replace("ş", "ș").replace("ţ", "ț")


def cores(sentence):
    """The words of a sentence as the app sees them: split on spaces, punctuation trimmed off the edges."""
    out = []
    for chunk in sentence.split():
        core = chunk.strip(EDGE)
        if core:
            out.append(core)
    return out


def key(sentence):
    return " ".join(norm(c) for c in cores(sentence))


def ltext(value):
    if value is None:
        return {"he": "", "en": ""}
    if isinstance(value, str):
        return {"he": value, "en": value}
    return {"he": value.get("he", value.get("en", "")), "en": value.get("en", value.get("he", ""))}


def outline_units():
    outline = json.load(open(os.path.join(SRC, "outline.json"), encoding="utf-8"))
    return [u["id"] for s in outline["sections"] for u in s["units"]]


def load_unit(unit_id):
    return json.load(open(os.path.join(UNITS, unit_id + ".json"), encoding="utf-8"))


def exercise_sentences(ex):
    """(Romanian sentence, its translation) for every sentence of an exercise the learner can read and tap."""
    t, ro, answer = ex["type"], ex.get("ro"), ex.get("answer")
    tr = ltext(ex.get("tr"))
    out = []
    if t in ("cloze", "type") and ro and "___" in ro:
        out.append((ro.replace("___", answer or ""), tr))
    elif t == "type":
        if ro:
            out.append((ro, tr))
        if answer:
            out.append((answer, tr))
    elif t == "build":
        out.append((answer, tr))
    elif t == "speak":
        out.append((ro, tr))
        out.append((ex.get("model"), ltext(ex.get("modelTr"))))
    elif ro:  # choice, listen
        meaning = tr
        if not meaning["en"]:
            for option in ex.get("options") or []:
                o = ltext(option)
                if o["en"] == answer and o["he"] != o["en"]:
                    meaning = o
        out.append((ro, meaning))
    return [(s, m) for s, m in out if s and key(s)]


def lesson_vocabulary(lesson):
    """Every Romanian word form that appears anywhere in a lesson (sentences, pairs, options, tiles)."""
    words = set()
    for ex in lesson["exercises"]:
        texts = [s for s, _ in exercise_sentences(ex)]
        texts += [p["ro"] for p in ex.get("pairs") or []]
        texts += ex.get("distractors") or []
        texts += ex.get("accept") or []
        for field in ("ro", "answer", "model"):
            if isinstance(ex.get(field), str):
                texts.append(ex[field])
        for option in ex.get("options") or []:
            o = ltext(option)
            if o["he"] == o["en"]:
                texts.append(o["en"])
        for text in texts:
            words.update(norm(c) for c in cores(text))
    return words


def collect():
    """Sentences per unit in course order; a sentence belongs to the first unit that uses it."""
    seen = {}
    per_unit = collections.OrderedDict()
    order = outline_units()
    # Units whose notes are already written keep their sentences: adding a section earlier in the
    # course must not move a sentence (and the work done on it) to a new unit.
    annotated = [u for u in order if os.path.exists(os.path.join(GLOSSES, u + ".json"))]
    claims = {}
    for unit_id in annotated:
        try:
            doc = json.load(open(os.path.join(GLOSSES, unit_id + ".json"), encoding="utf-8"))
        except ValueError:
            continue
        for row in doc.get("sentences", []):
            claims.setdefault(key(row.get("ro", "")), unit_id)
    for unit_id in order:
        if not os.path.exists(os.path.join(UNITS, unit_id + ".json")):
            continue
        unit = load_unit(unit_id)
        mine = collections.OrderedDict()

        def add(sentence, meaning, lesson_id):
            k = key(sentence)
            if k not in seen and claims.get(k, unit_id) != unit_id:
                return  # annotated by another unit, which also uses it and comes later in the course
            if k in seen:
                if seen[k] == unit_id and lesson_id and lesson_id not in mine[k]["lessons"]:
                    mine[k]["lessons"].append(lesson_id)
                return
            seen[k] = unit_id
            mine[k] = {"ro": sentence.strip(), "he": meaning["he"], "en": meaning["en"],
                       "lessons": [lesson_id] if lesson_id else []}

        for lesson in unit["lessons"]:
            for ex in lesson["exercises"]:
                for sentence, meaning in exercise_sentences(ex):
                    add(sentence, meaning, lesson["id"])
        for section in unit.get("guide") or []:
            for example in section.get("examples") or []:
                add(example["ro"], ltext(example.get("tr")), None)
        per_unit[unit_id] = (unit, mine)
    return per_unit


def teacher_words():
    """Romanian word → the teacher's own Hebrew for it, from the vocabulary tables in materials/."""
    out = {}
    if not os.path.isdir(MATERIALS):
        return out
    # Only the teacher's vocabulary lists. Lesson handouts also contain two-column *matching exercises*,
    # whose rows are deliberately mismatched (luni | יום שישי), and they must never be read as meanings.
    for name in ("vocabular.md",):
        if not os.path.exists(os.path.join(MATERIALS, name)):
            continue
        for line in open(os.path.join(MATERIALS, name), encoding="utf-8"):
            if not line.startswith("|"):
                continue
            cells = [c.strip() for c in line.strip().strip("|").split("|")]
            # Only plain two-column rows (Romanian | Hebrew). Wider tables carry numbers, phonetics or a
            # second word pair, and guessing which Hebrew belongs to which word pairs them wrongly.
            if len(cells) != 2:
                continue
            ro, he = cells
            if LATIN.search(ro) and not HEBREW.search(ro) and len(ro.split()) <= 3 and HEBREW.search(he) and not LATIN.search(he):
                out.setdefault(norm(ro.strip(EDGE)), he)
    return out


# ---------------------------------------------------------------- commands

def cmd_forms():
    forms = set()
    for _, (unit, sentences) in collect().items():
        for s in sentences.values():
            forms.update(norm(c) for c in cores(s["ro"]))
        for lesson in unit["lessons"]:
            forms.update(lesson_vocabulary(lesson))
    for form in sorted(forms):
        print(form)


def cmd_skeleton(force):
    os.makedirs(GLOSSES, exist_ok=True)
    wikt = json.load(open(WIKT, encoding="utf-8")) if os.path.exists(WIKT) else {}
    teacher = teacher_words()
    written = 0
    for unit_id, (unit, sentences) in collect().items():
        path = os.path.join(GLOSSES, unit_id + ".json")
        if os.path.exists(path) and not force:
            continue
        rows = []
        for s in sentences.values():
            tokens = []
            for core in cores(s["ro"]):
                token = {"w": core, "he": "", "en": "", "base": ""}
                hints = []
                for entry in wikt.get(norm(core), []):
                    tag = f" [{entry['tags']}]" if entry.get("tags") else ""
                    hints.append(f"{entry['lemma']} ({entry['pos']}){tag}: " + "; ".join(entry["glosses"][:3]))
                if hints:
                    token["dict"] = hints[:5]
                if norm(core) in teacher:
                    token["teacher"] = teacher[norm(core)]
                tokens.append(token)
            rows.append({"ro": s["ro"], "he": s["he"], "en": s["en"], "tokens": tokens, "phrases": []})
        doc = {"unit": unit_id,
               "lessons": {lesson["id"]: {"words": [], "guide": []} for lesson in unit["lessons"]},
               "sentences": rows}
        json.dump(doc, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        written += 1
    print(f"wrote {written} skeleton file(s) to {GLOSSES}")


def check_unit(unit_id, unit, expected, problems):
    path = os.path.join(GLOSSES, unit_id + ".json")
    where = unit_id

    def err(msg):
        problems.append(f"{where}: {msg}")

    if not os.path.exists(path):
        err("no notes file")
        return None
    try:
        doc = json.load(open(path, encoding="utf-8"))
    except ValueError as e:
        err(f"not valid JSON: {e}")
        return None

    got = {}
    for row in doc.get("sentences", []):
        k = key(row.get("ro", ""))
        where = f"{unit_id} «{row.get('ro', '')[:40]}»"
        if k not in expected:
            err("sentence is not in this unit (do not add or reword sentences)")
            continue
        if k in got:
            err("sentence listed twice")
        got[k] = row
        want = cores(expected[k]["ro"])
        tokens = row.get("tokens", [])
        if [t.get("w") for t in tokens] != want:
            err(f"words do not match the sentence; expected {want}")
            continue
        for i, t in enumerate(tokens):
            w = t["w"]
            for lang in ("he", "en"):
                value = (t.get(lang) or "").strip()
                if not value:
                    err(f"word {i} '{w}': no {lang} meaning")
                elif len(value) > 44:
                    err(f"word {i} '{w}': {lang} meaning too long ({len(value)} chars) — a note is a few words")
            he, en = t.get("he") or "", t.get("en") or ""
            if he and not HEBREW.search(he) and not re.search(r"\d", w):
                err(f"word {i} '{w}': Hebrew meaning has no Hebrew letters (write names in Hebrew letters)")
            if HEBREW.search(en):
                err(f"word {i} '{w}': English meaning contains Hebrew")
            if not (t.get("base") or "").strip():
                err(f"word {i} '{w}': no base form")
        for p in row.get("phrases", []):
            f, to = p.get("from"), p.get("to")
            if not (isinstance(f, int) and isinstance(to, int) and 0 <= f < to < len(tokens)):
                err(f"phrase {p}: 'from'/'to' must be word indexes with from < to")
            if not (p.get("he") or "").strip() or not (p.get("en") or "").strip():
                err(f"phrase {p}: needs he and en")
    where = unit_id
    for k in expected:
        if k not in got:
            err(f"missing sentence «{expected[k]['ro']}»")

    guide_count = len(unit.get("guide") or [])
    lessons = doc.get("lessons", {})
    for lesson in unit["lessons"]:
        where = lesson["id"]
        entry = lessons.get(lesson["id"])
        if not entry:
            err("no lesson entry")
            continue
        words = entry.get("words", [])
        if not 3 <= len(words) <= 12:
            err(f"needs 3–12 new words, has {len(words)}")
        vocabulary = lesson_vocabulary(lesson)
        seen_words = set()
        for word in words:
            ro = (word.get("ro") or "").strip()
            if not ro or not (word.get("he") or "").strip() or not (word.get("en") or "").strip():
                err(f"word {word}: needs ro, he and en")
                continue
            if norm(ro) in seen_words:
                err(f"word '{ro}' listed twice")
            seen_words.add(norm(ro))
            if not HEBREW.search(word["he"]):
                err(f"word '{ro}': Hebrew meaning has no Hebrew letters")
            missing = [c for c in cores(ro) if norm(c) not in vocabulary]
            if missing:
                err(f"word '{ro}': {missing} never appears in this lesson — list only what the lesson uses")
        guide = entry.get("guide", [])
        if any(not isinstance(g, int) or not 0 <= g < guide_count for g in guide):
            err(f"guide indexes {guide} out of range (unit has {guide_count} guide sections)")
        if guide_count and not guide:
            err("no guide section chosen")
        if len(guide) > 2:
            err("at most 2 guide sections per lesson")
    return doc


def check(unit_ids=None):
    per_unit = collect()
    problems, docs = [], {}
    for unit_id, (unit, expected) in per_unit.items():
        if unit_ids and unit_id not in unit_ids:
            continue
        doc = check_unit(unit_id, unit, expected, problems)
        if doc:
            docs[unit_id] = doc
    return per_unit, docs, problems


def cmd_check(args):
    ids = {os.path.basename(a).replace(".json", "") for a in args} or None
    _, docs, problems = check(ids)
    for p in problems:
        print("ERROR", p)
    tokens = sum(len(r["tokens"]) for d in docs.values() for r in d["sentences"])
    print(f"{len(docs)} file(s), {tokens} word notes, {len(problems)} problem(s)")
    return 1 if problems else 0


def cmd_apply(unit_id, answers_path):
    """Fills content-src/glosses/<unit>.json from a compact answers file, so the notes can be written
    without retyping the skeleton:

        {"lessons": {"p1-01-l1": {"words": [["Bună ziua", "שלום (רשמי)", "hello (formal)"]], "guide": [0]}},
         "sentences": {"0": {"t": [["יש לי", "I have", "a avea"], ["תשע", "nine", "nouă"]],
                             "p": [[0, 1, "אני בן תשע", "I am nine"]]}}}

    Sentence keys are indexes into the unit file's `sentences` list; `t` has one [he, en, base] per word,
    in order; `p` (optional) lists phrases as [from, to, he, en]. Entries that are left out stay as they are.
    """
    path = os.path.join(GLOSSES, unit_id + ".json")
    doc = json.load(open(path, encoding="utf-8"))
    answers = json.load(open(answers_path, encoding="utf-8"))
    bad = 0
    for index, entry in (answers.get("sentences") or {}).items():
        row = doc["sentences"][int(index)]
        notes = entry.get("t", [])
        if len(notes) != len(row["tokens"]):
            print(f"ERROR sentence {index} «{row['ro']}»: {len(row['tokens'])} words {[t['w'] for t in row['tokens']]} but {len(notes)} notes")
            bad += 1
            continue
        for token, note in zip(row["tokens"], notes):
            token["he"], token["en"], token["base"] = note[0], note[1], note[2]
        if "p" in entry:
            row["phrases"] = [{"from": p[0], "to": p[1], "he": p[2], "en": p[3]} for p in entry["p"]]
    for lesson_id, entry in (answers.get("lessons") or {}).items():
        doc["lessons"][lesson_id] = {"words": [{"ro": w[0], "he": w[1], "en": w[2]} for w in entry.get("words", [])],
                                     "guide": entry.get("guide", [])}
    json.dump(doc, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    return cmd_check([unit_id]) or (1 if bad else 0)


def cmd_view(unit_id):
    """Prints a unit's notes compactly, one word per line, for reading and reviewing."""
    doc = json.load(open(os.path.join(GLOSSES, unit_id + ".json"), encoding="utf-8"))
    unit = load_unit(unit_id)
    print(f"UNIT {unit_id} — {unit.get('titleRo', '')}")
    for i, section in enumerate(unit.get("guide") or []):
        print(f"  guide[{i}]: {ltext(section.get('title'))['en']}")
    for lesson in unit["lessons"]:
        entry = doc["lessons"].get(lesson["id"], {})
        print(f"LESSON {lesson['id']} — {ltext(lesson.get('title'))['en']} | guide {entry.get('guide')}")
        for w in entry.get("words", []):
            print(f"    {w['ro']} = {w['he']} · {w['en']}")
    for i, row in enumerate(doc["sentences"]):
        print(f"#{i} {row['ro']}  ||  {row.get('he', '')}  ||  {row.get('en', '')}")
        for j, t in enumerate(row["tokens"]):
            print(f"    {j} {t['w']} = {t['he']} · {t['en']} · [{t['base']}]")
        for p in row.get("phrases", []):
            words = " ".join(t["w"] for t in row["tokens"][p["from"]:p["to"] + 1])
            print(f"    phrase {p['from']}-{p['to']} «{words}» = {p['he']} · {p['en']}")
    return 0


STOP = {"the", "a", "an", "to", "of", "is", "are", "am", "be", "it", "in", "on", "at", "for", "and", "or", "i",
        "you", "he", "she", "we", "they", "my", "your", "his", "her", "our", "their", "this", "that", "some",
        "one", "not", "with", "do", "does", "did", "will", "have", "has", "had", "me", "him", "them", "us"}


def content_words(text):
    words = re.findall(r"[a-z]+", text.lower())
    return {w[:5] for w in words if w not in STOP and len(w) > 1}


def cmd_crosscheck():
    """Notes whose English shares no word with any dictionary sense of that form: worth a second look."""
    if not os.path.exists(WIKT):
        print("no dictionary index at", WIKT)
        return 1
    wikt = json.load(open(WIKT, encoding="utf-8"))
    _, docs, _ = check()
    flagged, total, known = [], 0, 0
    for unit_id, doc in docs.items():
        for row in doc["sentences"]:
            in_phrase = set()
            for p in row.get("phrases", []):
                in_phrase.update(range(p["from"], p["to"] + 1))
            for i, t in enumerate(row["tokens"]):
                total += 1
                entries = wikt.get(norm(t["w"]))
                if not entries or re.search(r"\d", t["w"]):
                    continue
                known += 1
                mine = content_words(t.get("en", ""))
                senses = set()
                for e in entries:
                    for g in e["glosses"]:
                        senses |= content_words(g)
                    senses |= content_words(e.get("tags", ""))
                # The note names a base word. If the dictionary lists that base for this spelling, the right
                # word was recognised and only the wording differs ("I live" for "to reside"): not a suspect.
                base = norm(t.get("base", ""))
                base_ok = any(norm(e["lemma"]) == base or ("a " + norm(e["lemma"])) == base
                              or ("a se " + norm(e["lemma"])) == base or norm(e["lemma"]) in base.split() for e in entries)
                if mine and not (mine & senses) and not base_ok:
                    flagged.append({"unit": unit_id, "sentence": row["ro"], "translation": row.get("en", ""),
                                    "index": i, "word": t["w"], "en": t.get("en"), "he": t.get("he"),
                                    "base": t.get("base"), "base_in_dictionary": base_ok,
                                    "dictionary": [f"{e['lemma']} ({e['pos']}): " + "; ".join(e["glosses"][:3]) for e in entries[:5]]})
    out = os.path.join(ROOT, "build", "wiktionary", "flagged.json")
    json.dump(flagged, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(f"{total} word notes, {known} with a dictionary entry, {len(flagged)} flagged → {out}")
    return 0


def cmd_merge(partial=False):
    per_unit, docs, problems = check()
    if problems and partial:
        # Development only: bundle the units that are finished and leave the others out.
        docs = {}
        for unit_id in per_unit:
            _, one, bad = check({unit_id})
            if not bad:
                docs.update(one)
        print(f"PARTIAL: {len(docs)} of {len(per_unit)} units are complete; the rest are left out. Not for release.")
    elif problems:
        for p in problems[:80]:
            print("ERROR", p)
        print(f"{len(problems)} problem(s); nothing written")
        return 1
    sentences, lessons = {}, {}
    forms = collections.defaultdict(collections.Counter)
    bases = {}
    for unit_id, doc in docs.items():
        for row in doc["sentences"]:
            tokens = [{"h": t["he"].strip(), "e": t["en"].strip(), "b": t["base"].strip()} for t in row["tokens"]]
            entry = {"t": tokens}
            phrases = [{"f": p["from"], "t": p["to"], "h": p["he"].strip(), "e": p["en"].strip()} for p in row.get("phrases", [])]
            if phrases:
                entry["p"] = phrases
            sentences[key(row["ro"])] = entry
            for t in row["tokens"]:
                forms[norm(t["w"])][(t["he"].strip(), t["en"].strip())] += 1
                bases.setdefault(norm(t["w"]), t["base"].strip())
        for lesson_id, entry in doc["lessons"].items():
            lessons[lesson_id] = {"w": [{"r": w["ro"].strip(), "h": w["he"].strip(), "e": w["en"].strip()} for w in entry["words"]],
                                  "g": entry.get("guide", [])}
    # Fallback for a word met outside an annotated sentence: its most common meanings across the course.
    fallback = {}
    for form, counter in forms.items():
        top = [pair for pair, _ in counter.most_common(2)]
        he = " / ".join(dict.fromkeys(p[0] for p in top))
        en = " / ".join(dict.fromkeys(p[1] for p in top))
        fallback[form] = {"h": he, "e": en, "b": bases[form]}
    json.dump({"sentences": sentences, "forms": fallback, "lessons": lessons},
              open(OUT, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    print(f"glosses: {len(sentences)} sentences, {sum(len(s['t']) for s in sentences.values())} word notes, "
          f"{len(fallback)} word forms, {len(lessons)} lessons → {os.path.relpath(OUT, ROOT)} ({os.path.getsize(OUT) // 1024} KB)")
    return 0


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else "check"
    if cmd == "forms":
        cmd_forms()
    elif cmd == "skeleton":
        cmd_skeleton("--force" in args)
    elif cmd == "apply":
        sys.exit(cmd_apply(args[1], args[2]))
    elif cmd == "view":
        sys.exit(cmd_view(args[1]))
    elif cmd == "check":
        sys.exit(cmd_check(args[1:]))
    elif cmd == "crosscheck":
        sys.exit(cmd_crosscheck())
    elif cmd == "merge":
        sys.exit(cmd_merge("--partial" in args))
    else:
        print(__doc__)
        sys.exit(2)


if __name__ == "__main__":
    main()
