#!/usr/bin/env python3
"""Boil the Wiktionary Romanian extract (kaikki.org, CC BY-SA) down to the words this course uses.

Usage: python3 -I tools/wikt_index.py <kaikki-dictionary-Romanian.jsonl.gz> <forms.txt> <out.json>

`forms.txt` holds one lower-case Romanian word form per line (every form the course uses).
The output maps each of those forms to the dictionary entries it can belong to:

    {"nouă": [{"lemma": "nouă", "pos": "num", "glosses": ["nine"]},
              {"lemma": "nou", "pos": "adj", "glosses": ["new"], "tags": "feminine singular"}]}

It is a build-time aid only: it gives the people (and agents) who write the word notes the real
dictionary senses to choose from, and it lets `tools/glosses.py crosscheck` flag notes that match none.
The file being read is downloaded data: this script only parses JSON lines from it and never runs it.
"""
import gzip
import json
import sys


def norm(word):
    return word.lower().replace("ş", "ș").replace("ţ", "ț").strip()


def main():
    src, forms_path, out = sys.argv[1], sys.argv[2], sys.argv[3]
    wanted = {norm(line) for line in open(forms_path, encoding="utf-8") if line.strip()}

    lemmas = {}        # (lemma, pos) -> glosses
    by_form = {}       # form -> {(lemma, pos): tags}
    with gzip.open(src, "rt", encoding="utf-8") as fh:
        for line in fh:
            try:
                entry = json.loads(line)
            except ValueError:
                continue
            word, pos = norm(entry.get("word", "")), entry.get("pos", "")
            if not word:
                continue
            glosses, form_of = [], []
            for sense in entry.get("senses", []):
                for target in sense.get("form_of", []) or []:
                    if target.get("word"):
                        form_of.append((norm(target["word"]), " ".join(sense.get("tags", []))))
                if sense.get("form_of"):
                    continue
                for gloss in sense.get("glosses", [])[:1]:
                    if gloss and gloss not in glosses:
                        glosses.append(gloss)
            if glosses:
                lemmas.setdefault((word, pos), [])
                for gloss in glosses:
                    if gloss not in lemmas[(word, pos)]:
                        lemmas[(word, pos)].append(gloss)
                if word in wanted:
                    by_form.setdefault(word, {}).setdefault((word, pos), "")
                # The inflection table: every listed form points back at this entry.
                for form in entry.get("forms", []):
                    f = norm(form.get("form", ""))
                    for piece in f.split():
                        if piece in wanted and piece != word and form.get("source") in ("declension", "conjugation", None):
                            tags = " ".join(t for t in form.get("tags", []) if t not in ("table-tags", "inflection-template"))
                            by_form.setdefault(piece, {}).setdefault((word, pos), tags)
            # "form of" entries (plural of X, feminine of Y …).
            if word in wanted:
                for target, tags in form_of:
                    by_form.setdefault(word, {}).setdefault((target, pos), tags)

    result = {}
    for form, entries in by_form.items():
        rows = []
        for (lemma, pos), tags in entries.items():
            glosses = lemmas.get((lemma, pos))
            if not glosses:
                # A "form of" entry whose target is filed under another part of speech.
                glosses = next((g for (l, _), g in lemmas.items() if l == lemma), None)
            if not glosses:
                continue
            row = {"lemma": lemma, "pos": pos, "glosses": glosses[:4]}
            if tags:
                row["tags"] = tags
            rows.append(row)
        if rows:
            result[form] = rows[:8]
    json.dump(result, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    missing = sorted(wanted - set(result))
    print(f"forms wanted {len(wanted)}, found {len(result)}, missing {len(missing)}")
    print("missing sample:", ", ".join(missing[:60]))


if __name__ == "__main__":
    main()
