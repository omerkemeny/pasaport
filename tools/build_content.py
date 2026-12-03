#!/usr/bin/env python3
"""Validate unit files and merge them into the app's bundled content.

Usage:
  python3 tools/build_content.py --check content-src/units/p1-01.json [more files]   # validate only
  python3 tools/build_content.py                                                    # validate all + build

Reads   content-src/outline.json and content-src/units/*.json
Writes  Pasaport/Pasaport/Resources/content/section-NN-<id>.json and skills.json
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "content-src")
UNITS = os.path.join(SRC, "units")
OUT = os.path.join(ROOT, "Pasaport", "Pasaport", "Resources", "content")

SHARED_SKILLS = {
    "verbs.a-fi": ("הפועל a fi (להיות)", "Verb a fi (to be)"),
    "verbs.a-avea": ("הפועל a avea (יש לי)", "Verb a avea (to have)"),
    "verbs.group1": ("פעלים בקבוצה 1 (‎-a)", "Group 1 verbs (-a)"),
    "verbs.group2": ("פעלים בקבוצה 2 (‎-ea)", "Group 2 verbs (-ea)"),
    "verbs.group3": ("פעלים בקבוצה 3 (‎-e)", "Group 3 verbs (-e)"),
    "verbs.group4": ("פעלים בקבוצה 4 (‎-i / -î)", "Group 4 verbs (-i / -î)"),
    "verbs.modal-sa": ("פועל + să + פועל", "Verb + să + verb"),
    "verbs.reflexive": ("פעלים חוזרים (mă, te, se)", "Reflexive verbs (mă, te, se)"),
    "verbs.imi-place": ("אוהב/ת: îmi place / îmi plac", "Liking: îmi place / îmi plac"),
    "nouns.gender": ("מין שם העצם", "Noun gender"),
    "nouns.plural": ("רבים", "Plurals"),
    "articles.indefinite": ("תווית מסתמת (un, o, niște)", "Indefinite article (un, o, niște)"),
    "articles.definite": ("יידוע בסוף המילה (‎-ul, -a, -le)", "Definite article (-ul, -a, -le)"),
    "adjectives.agreement": ("התאמת שם התואר", "Adjective agreement"),
    "adjectives.comparison": ("דרגות השוואה", "Comparison"),
    "numerals.cardinal": ("מספרים", "Numbers"),
    "numerals.ordinal": ("מספרים סודרים", "Ordinal numbers"),
    "numerals.time": ("שעון ושעות", "Telling the time"),
    "questions.basic": ("מילות שאלה: ce, cine, unde, cum", "Question words: ce, cine, unde, cum"),
    "questions.quantity": ("כמה: cât, câtă, câți, câte", "How much: cât, câtă, câți, câte"),
    "questions.when-whose": ("מתי ושל מי: când, al cui", "When & whose: când, al cui"),
    "pronouns.personal": ("כינויי גוף", "Personal pronouns"),
    "pronouns.possessive": ("כינויי שייכות (meu, mea…)", "Possessives (meu, mea…)"),
    "pronouns.demonstrative": ("כינויי רמז (acesta, acela)", "Demonstratives (acesta, acela)"),
    "phrases.prepositions": ("מילות יחס (în, la, pe, cu…)", "Prepositions (în, la, pe, cu…)"),
    # Added with "Partea a doua" and the practice exams.
    "verbs.perfect-compus": ("זמן עבר (perfectul compus)", "Past tense (perfectul compus)"),
    "verbs.future": ("זמן עתיד (o să / voi)", "Future tense (o să / voi)"),
    "verbs.imperfect": ("עבר מתמשך (imperfect)", "Imperfect tense"),
    "verbs.imperative": ("ציווי (luați, nu intrați)", "Imperative (luați, nu intrați)"),
    "verbs.reflexive-tenses": ("פעלים חוזרים בעבר ובעתיד", "Reflexive verbs in past and future"),
    "verbs.think-feel": ("פעלי מחשבה ורגש (a crede, a simți)", "Verbs of thinking and feeling"),
    "verbs.weather": ("פעלי מזג אוויר (plouă, ninge)", "Weather verbs (plouă, ninge)"),
    "nouns.subject-predicate": ("נושא ונשוא", "Subject and predicate"),
    "nouns.job-feminine": ("מקצועות בנקבה (‎-ă, -oară, -iță)", "Feminine job names"),
    "phrases.place-prepositions": ("מילות יחס של מקום (lângă, sub, în fața)", "Place prepositions (lângă, sub, în fața)"),
    "phrases.connectors-ca-sa": ("מילות קישור: că, să, când, pentru că", "Connectors: că, să, când, pentru că"),
    "phrases.sequence": ("סדר פעולות (mai întâi, apoi, la final)", "Sequence words (mai întâi, apoi, la final)"),
    "phrases.signs": ("שלטים והוראות", "Signs and notices"),
    "phrases.exam-tasks": ("משימות מבחן", "Exam tasks"),
    "phrases.hotel": ("במלון", "At the hotel"),
    # Added with lessons 16–20 of "Primii pași".
    "vocab.animals": ("בעלי חיים", "Animals"),
    "verbs.a-durea": ("כואב לי: mă doare / mă dor", "It hurts: mă doare / mă dor"),
    "phrases.negation": ("שלילה (nu, nimic, niciodată, niciun)", "Negation (nu, nimic, niciodată, niciun)"),
}

AREAS = {"vocab", "verbs", "nouns", "articles", "adjectives", "numerals", "questions",
         "pronouns", "phrases", "interview", "civics"}
TYPES = {"choice", "cloze", "build", "type", "match", "listen", "speak"}
DROP = set('.,!?;:"„”“()…«»')
FOLD = str.maketrans({"ă": "a", "â": "a", "î": "i", "ș": "s", "ț": "t"})
CEDILLA = set("şţŞŢ")
HEBREW = re.compile(r"[֐-׿]")
LATIN_EXT = re.compile(r"[ăâîșțĂÂÎȘȚ]")


def normalize(s):
    t = s.lower().replace("ş", "ș").replace("ţ", "ț")
    t = "".join(" " if c in DROP else c for c in t)
    t = t.replace("’", "'").replace("–", "-").replace("—", "-")
    return " ".join(t.split())


def fold(s):
    return normalize(s).translate(FOLD)


def tiles(sentence):
    drop = set('.,!?;:"„”“…')
    return "".join(" " if c in drop else c for c in sentence).split()


def check_open(text, keywords):
    f = " " + fold(text) + " "
    words = fold(text).split()
    missing = []
    for i, group in enumerate(keywords):
        ok = False
        for alt in group:
            if alt.endswith("*"):
                stem = fold(alt[:-1])
                if any(w.startswith(stem) for w in words):
                    ok = True
            elif fold(alt) and (" " + fold(alt) + " ") in f:
                ok = True
        if not ok:
            missing.append(i)
    return missing


def ltext(v):
    """Returns (he, en) or None when v is not a valid localized text."""
    if isinstance(v, str):
        return (v, v)
    if isinstance(v, dict) and isinstance(v.get("he"), str) and isinstance(v.get("en"), str):
        return (v["he"], v["en"])
    return None


class Checker:
    def __init__(self):
        self.problems = []
        self.warnings = []

    def err(self, where, msg):
        self.problems.append(f"{where}: {msg}")

    def warn(self, where, msg):
        self.warnings.append(f"{where}: {msg}")

    def need_l(self, where, obj, key, required=True, both_langs=True):
        v = obj.get(key)
        if v is None:
            if required:
                self.err(where, f"missing {key}")
            return None
        lt = ltext(v)
        if lt is None:
            self.err(where, f"{key} must be a string or {{he,en}}")
            return None
        he, en = lt
        if not he.strip() or not en.strip():
            self.err(where, f"{key} is empty")
        if both_langs and isinstance(v, dict):
            if not HEBREW.search(he):
                self.err(where, f"{key}.he contains no Hebrew: {he[:40]!r}")
            if HEBREW.search(en):
                self.err(where, f"{key}.en contains Hebrew: {en[:40]!r}")
        if both_langs and isinstance(v, str) and HEBREW.search(v):
            self.err(where, f"{key} is Hebrew-only; give {{he,en}}")
        return lt

    def ro_text(self, where, s, key):
        if not isinstance(s, str) or not s.strip():
            self.err(where, f"{key} must be a non-empty Romanian string")
            return
        if any(c in CEDILLA for c in s):
            self.err(where, f"{key} uses cedilla ş/ţ; use comma-below ș/ț")
        if HEBREW.search(s):
            self.err(where, f"{key} must be Romanian, found Hebrew")

    def exercise(self, ex, lesson_id, declared_skills, n):
        eid = ex.get("id", f"{lesson_id}-e??")
        w = f"{eid}"
        expected = f"{lesson_id}-e{n:02d}"
        if ex.get("id") != expected:
            self.err(w, f"id should be {expected}")
        t = ex.get("type")
        if t not in TYPES:
            self.err(w, f"unknown type {t!r}")
            return
        w = f"{eid} [{t}]"
        skill = ex.get("skill")
        if skill not in declared_skills:
            self.err(w, f"skill {skill!r} not declared in unit skills")
        allowed = {"id", "type", "skill", "prompt", "ro", "tr", "options", "answer", "accept", "distractors",
                   "pairs", "keywords", "model", "modelTr", "explain", "hint"}
        for k in ex:
            if k not in allowed:
                self.err(w, f"unknown field {k!r}")
        answer = ex.get("answer") or ""
        if "answer" in ex and not isinstance(ex["answer"], str):
            self.err(w, "answer must be a string")
            answer = ""
        for k in ("accept", "distractors"):
            if k in ex and not (isinstance(ex[k], list) and all(isinstance(x, str) for x in ex[k])):
                self.err(w, f"{k} must be a list of strings")
        if "ro" in ex:
            self.ro_text(w, ex["ro"], "ro")
        if t not in ("match", "speak"):
            self.need_l(w, ex, "explain")
        elif "explain" in ex:
            self.need_l(w, ex, "explain")
        if "hint" in ex:
            self.need_l(w, ex, "hint")
        if "prompt" in ex:
            self.need_l(w, ex, "prompt")
        if "tr" in ex:
            self.need_l(w, ex, "tr")

        def options(min_n=2, romanian_only=False):
            opts = ex.get("options")
            if not isinstance(opts, list) or len(opts) < min_n:
                self.err(w, f"needs at least {min_n} options")
                return
            if len(opts) > 4:
                self.err(w, "max 4 options")
            parsed = []
            for o in opts:
                lt = ltext(o)
                if lt is None:
                    self.err(w, f"bad option {o!r}")
                    return
                if romanian_only and not isinstance(o, str):
                    self.err(w, "options must be Romanian strings")
                if isinstance(o, dict):
                    if not HEBREW.search(lt[0]) and not re.fullmatch(r"[\d\s:.,/-]+", lt[0]):
                        self.warn(w, f"option he has no Hebrew: {lt[0]!r}")
                parsed.append(lt)
            if len({normalize(p[1]) for p in parsed}) != len(parsed) or len({normalize(p[0]) for p in parsed}) != len(parsed):
                self.err(w, "duplicate options")
            if not answer:
                self.err(w, "missing answer")
                return
            hits = [p for p in parsed if normalize(p[1]) == normalize(answer) or normalize(p[0]) == normalize(answer)]
            if len(hits) != 1:
                self.err(w, f"answer {answer!r} must match exactly one option (matched {len(hits)})")

        if t == "choice":
            self.need_l(w, ex, "prompt")
            options(3)
        elif t == "cloze":
            ro = ex.get("ro") or ""
            if ro.count("___") != 1 or "____" in ro:
                self.err(w, "ro must contain exactly one ___ (three underscores)")
            options(3, romanian_only=True)
            self.need_l(w, ex, "tr")
        elif t == "build":
            self.need_l(w, ex, "tr")
            self.ro_text(w, answer, "answer")
            n_t = len(tiles(answer))
            if n_t < 3 or n_t > 8:
                self.err(w, f"answer must have 3-8 words (has {n_t})")
            d = ex.get("distractors") or []
            if not 2 <= len(d) <= 4:
                self.err(w, "needs 2-4 distractors")
            pool = sorted(fold(x) for x in tiles(answer))
            for a in ex.get("accept") or []:
                have = sorted(fold(x) for x in tiles(answer) + [y for dd in d for y in tiles(dd)])
                for tok in tiles(a):
                    if fold(tok) in have:
                        have.remove(fold(tok))
                    else:
                        self.err(w, f"accept sentence {a!r} needs a tile that is not available: {tok!r}")
                        break
            for dd in d:
                if len(tiles(dd)) != 1:
                    self.err(w, f"distractor {dd!r} must be a single word")
                if fold(dd) in pool:
                    self.warn(w, f"distractor {dd!r} duplicates an answer word")
        elif t == "type":
            self.ro_text(w, answer, "answer")
            if "ro" in ex:
                if ex["ro"].count("___") != 1:
                    self.err(w, "type with ro must contain exactly one ___")
                self.need_l(w, ex, "tr")
            elif "tr" not in ex:
                self.err(w, "needs tr (text to translate) or ro with ___")
            if len(tiles(answer)) > 6:
                self.err(w, f"typed answer too long ({len(tiles(answer))} words, max 6)")
        elif t == "match":
            pairs = ex.get("pairs")
            if not isinstance(pairs, list) or not 4 <= len(pairs) <= 5:
                self.err(w, "needs 4-5 pairs")
            else:
                ros, hes, ens = set(), set(), set()
                for p in pairs:
                    if not isinstance(p, dict):
                        self.err(w, "bad pair")
                        continue
                    self.ro_text(w, p.get("ro"), "pair.ro")
                    lt = self.need_l(w, p, "tr")
                    if lt:
                        hes.add(normalize(lt[0]))
                        ens.add(normalize(lt[1]))
                    ros.add(normalize(p.get("ro") or ""))
                    if len(p.get("ro") or "") > 28:
                        self.err(w, f"pair.ro too long for a card: {p.get('ro')!r}")
                if len(ros) != len(pairs) or len(hes) != len(pairs) or len(ens) != len(pairs):
                    self.err(w, "pairs must be distinct in ro, he and en")
        elif t == "listen":
            self.ro_text(w, ex.get("ro"), "ro")
            if "options" in ex:
                options(3)
            else:
                if normalize(answer) != normalize(ex.get("ro") or ""):
                    self.err(w, "dictation: answer must equal ro")
                if len(tiles(ex.get("ro") or "")) > 6:
                    self.err(w, "dictation ro too long (max 6 words)")
                self.need_l(w, ex, "tr")
        elif t == "speak":
            self.ro_text(w, ex.get("ro"), "ro")
            self.ro_text(w, ex.get("model"), "model")
            self.need_l(w, ex, "tr")
            self.need_l(w, ex, "modelTr")
            kw = ex.get("keywords")
            if not (isinstance(kw, list) and kw and all(isinstance(g, list) and g and all(isinstance(a, str) for a in g) for g in kw)):
                self.err(w, "keywords must be a non-empty list of non-empty string lists")
            elif isinstance(ex.get("model"), str):
                miss = check_open(ex["model"], kw)
                if miss:
                    self.err(w, f"model answer does not satisfy keyword groups {miss}")

    def unit(self, unit, path, outline_unit=None):
        uid = unit.get("id", os.path.basename(path))
        w = f"unit {uid}"
        base = os.path.splitext(os.path.basename(path))[0]
        if unit.get("id") != base:
            self.err(w, f"id must equal file name ({base})")
        if outline_unit:
            for k in ("titleRo", "icon", "stamp"):
                if unit.get(k) != outline_unit[k]:
                    self.err(w, f"{k} must be {outline_unit[k]!r} (from the outline), found {unit.get(k)!r}")
            if len(unit.get("lessons") or []) != outline_unit["lessons"]:
                self.err(w, f"expected {outline_unit['lessons']} lessons, found {len(unit.get('lessons') or [])}")
        self.ro_text(w, unit.get("titleRo"), "titleRo")
        self.need_l(w, unit, "title")
        self.need_l(w, unit, "subtitle")
        for k in ("icon", "stamp"):
            if not isinstance(unit.get(k), str) or not unit.get(k):
                self.err(w, f"missing {k}")
        skills = unit.get("skills")
        declared = set()
        if not isinstance(skills, list) or not skills:
            self.err(w, "missing skills")
        else:
            for s in skills:
                sid = s.get("id", "")
                if s.get("area") not in AREAS:
                    self.err(w, f"skill {sid}: bad area {s.get('area')!r}")
                elif not re.fullmatch(re.escape(s["area"]) + r"\.[a-z0-9]+(-[a-z0-9]+)*", sid):
                    self.err(w, f"skill id {sid!r} must be '<area>.<kebab-name>'")
                self.need_l(f"{w} skill {sid}", s, "title")
                declared.add(sid)
        guide = unit.get("guide")
        if not isinstance(guide, list) or not 1 <= len(guide) <= 5:
            self.err(w, "guide must have 1-5 cards")
        else:
            for i, card in enumerate(guide):
                gw = f"{w} guide[{i}]"
                self.need_l(gw, card, "title")
                body = self.need_l(gw, card, "body")
                if body and max(len(body[0].split()), len(body[1].split())) > 80:
                    self.err(gw, "body too long (max ~60 words)")
                for e in card.get("examples") or []:
                    self.ro_text(gw, e.get("ro"), "example.ro")
                    self.need_l(gw, e, "tr")
                table = card.get("table")
                if table is not None:
                    if not (isinstance(table, list) and len(table) >= 2 and all(isinstance(r, list) and all(isinstance(c, str) for c in r) for r in table)):
                        self.err(gw, "table must be a list of rows of strings (header + rows)")
                    elif len({len(r) for r in table}) != 1 or len(table[0]) > 4:
                        self.err(gw, "table rows must have equal length, max 4 columns")
        lessons = unit.get("lessons")
        used_skills = set()
        if not isinstance(lessons, list) or not lessons:
            self.err(w, "missing lessons")
            return declared
        for li, lesson in enumerate(lessons, 1):
            lid = lesson.get("id", "?")
            if lid != f"{base}-l{li}":
                self.err(w, f"lesson id should be {base}-l{li}, found {lid}")
            self.need_l(f"lesson {lid}", lesson, "title")
            exs = lesson.get("exercises")
            if not isinstance(exs, list) or not 11 <= len(exs) <= 13:
                self.err(f"lesson {lid}", f"needs 11-13 exercises (has {len(exs) if isinstance(exs, list) else 0})")
                if not isinstance(exs, list):
                    continue
            types = [e.get("type") for e in exs]
            if len(set(types)) < 4:
                self.warn(f"lesson {lid}", f"low variety of exercise types: {sorted(set(types))}")
            seen_ro = set()
            for n, ex in enumerate(exs, 1):
                self.exercise(ex, lid, declared, n)
                used_skills.add(ex.get("skill"))
                key = (ex.get("type"), normalize(ex.get("ro") or ex.get("answer") or json.dumps(ex.get("pairs"), ensure_ascii=False) or ""))
                if key in seen_ro:
                    self.warn(f"lesson {lid}", f"repeated item {key[1]!r}")
                seen_ro.add(key)
        for s in declared - used_skills:
            self.warn(w, f"skill {s} declared but unused")
        return declared


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def main():
    args = sys.argv[1:]
    outline = load(os.path.join(SRC, "outline.json"))
    outline_units = {u["id"]: u for s in outline["sections"] for u in s["units"]}

    if args and args[0] == "--check":
        ok = True
        for path in args[1:]:
            c = Checker()
            try:
                unit = load(path)
            except Exception as e:  # noqa: BLE001
                print(f"{path}: INVALID JSON: {e}")
                ok = False
                continue
            base = os.path.splitext(os.path.basename(path))[0]
            c.unit(unit, path, outline_units.get(base))
            for wmsg in c.warnings:
                print("warning:", wmsg)
            for p in c.problems:
                print("ERROR:", p)
            n_ex = sum(len(l.get("exercises", [])) for l in unit.get("lessons", []))
            print(f"{path}: {'OK' if not c.problems else 'FAILED'} ({len(unit.get('lessons', []))} lessons, {n_ex} exercises, {len(c.problems)} errors, {len(c.warnings)} warnings)")
            ok = ok and not c.problems
        sys.exit(0 if ok else 1)

    # Every unit's stamp is a city on the app's map; a stamp without coordinates would have no stop.
    decor = os.path.join(ROOT, "Pasaport", "Pasaport", "UI", "Decor.swift")
    if os.path.exists(decor):
        places = set(re.findall(r'"([^"]+)":\s*\(\d+\.\d+,\s*\d+\.\d+\)', open(decor, encoding="utf-8").read()))
        stamps = [u["stamp"] for s in outline["sections"] for u in s["units"]]
        for stamp in stamps:
            if stamp not in places:
                print(f"ERROR: stamp {stamp!r} has no coordinates in RomaniaGeo.places (UI/Decor.swift)")
                sys.exit(1)
        if len(set(stamps)) != len(stamps):
            print("ERROR: two units share a stamp")
            sys.exit(1)

    # Full build
    os.makedirs(OUT, exist_ok=True)
    # Only this script's own output is cleared; glosses.json (word notes) is written by tools/glosses.py.
    for f in os.listdir(OUT):
        if f.endswith(".json") and (f.startswith("section-") or f == "skills.json"):
            os.remove(os.path.join(OUT, f))
    all_skills = {}
    total_problems = 0
    missing = []
    stats = []
    for si, section in enumerate(outline["sections"], 1):
        units = []
        for ou in section["units"]:
            path = os.path.join(UNITS, ou["id"] + ".json")
            if not os.path.exists(path):
                missing.append(ou["id"])
                continue
            c = Checker()
            try:
                unit = load(path)
            except Exception as e:  # noqa: BLE001
                print(f"ERROR: {path}: invalid JSON: {e}")
                total_problems += 1
                continue
            c.unit(unit, path, ou)
            for p in c.problems:
                print("ERROR:", p)
            total_problems += len(c.problems)
            if c.problems and "--lenient" not in args:
                continue
            for s in unit.get("skills", []):
                prev = all_skills.get(s["id"])
                if prev and prev["title"] != s["title"] and "--verbose" in args:
                    print(f"note: skill {s['id']} title differs between units; keeping first")
                all_skills.setdefault(s["id"], {"id": s["id"], "area": s["area"], "title": s["title"]})
            units.append({k: unit[k] for k in ("id", "titleRo", "title", "subtitle", "icon", "stamp", "guide", "lessons")})
        if not units:
            continue
        out = {k: section[k] for k in ("id", "titleRo", "title", "subtitle", "color", "icon")}
        out["units"] = units
        name = f"section-{si:02d}-{section['id']}.json"
        with open(os.path.join(OUT, name), "w", encoding="utf-8") as f:
            json.dump(out, f, ensure_ascii=False, separators=(",", ":"))
        n_l = sum(len(u["lessons"]) for u in units)
        n_e = sum(len(l["exercises"]) for u in units for l in u["lessons"])
        stats.append(f"{name}: {len(units)} units, {n_l} lessons, {n_e} exercises")
    for sid, (he, en) in SHARED_SKILLS.items():
        if sid in all_skills:
            all_skills[sid]["title"] = {"he": he, "en": en}
    with open(os.path.join(OUT, "skills.json"), "w", encoding="utf-8") as f:
        json.dump(sorted(all_skills.values(), key=lambda s: s["id"]), f, ensure_ascii=False, separators=(",", ":"))
    print("\n".join(stats))
    print(f"skills: {len(all_skills)}")
    if missing:
        print(f"missing units ({len(missing)}): {', '.join(missing)}")
    print(f"errors: {total_problems}")
    sys.exit(1 if total_problems else 0)


if __name__ == "__main__":
    main()
