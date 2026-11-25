# Pașaport — content authoring guide

Pașaport is an iOS game (Duolingo-like) that teaches Romanian to one Hebrew-speaking study group
preparing for the **Romanian citizenship language interview**. Learners are adult beginners (A1 → B1).
The app UI and all explanations exist in **Hebrew (primary)** and **English**. Romanian is the target language.

You author **unit files**: one JSON file per unit, written to `content-src/units/<unitId>.json`.
A build script merges them into the app. Your file must pass `python3 tools/build_content.py --check <file>`.

## What makes this content good

1. **Teach the way a great private tutor (or ChatGPT) does.** Every exercise carries an `explain` that says
   *why* the answer is right and why the tempting wrong answer is wrong — a rule, a pattern, a memory trick,
   or a contrast with Hebrew. Never just restate the answer. 1–2 short sentences.
2. **Follow the group's own course.** Use the vocabulary, sentences and grammar points of the transcript(s)
   you are given, in the same order of difficulty. Stay inside what the learner has met so far in the roadmap
   (earlier units + this unit); new words must be introduced by a recognition exercise before they are demanded
   in production (`type` / `build`).
3. **Exam-focused.** Whenever natural, phrase sentences the way an interviewer at the consulate would talk
   ("Cum vă numiți?", "De unde sunteți?") and let the learner answer about themselves, family, work, home, Romania.
4. **Correct Romanian with full diacritics** (ă â î ș ț — comma-below forms ș ț, never cedilla ş ţ).
   Standard modern spelling (sunt, not sînt; â inside words). Natural sentences a native would say.
5. **Natural, modern Hebrew** without niqqud. Grammar terms follow the group's course: זכר / נקבה / ניטרלי (neuter). Write gender-inclusive forms sparingly ("אתה/את" only where needed);
   keep it short. English mirrors the Hebrew.
6. **Original work.** The transcripts are the teacher's copyrighted course. Reuse the *words, phrases and
   grammar facts*; write your **own** exercises, examples and explanations. Do not copy reading passages or
   exercise sets verbatim. **Never include personal data** from the transcripts (student names, phone numbers,
   headers/footers).

## File format

```json
{
  "id": "p1-01",
  "titleRo": "Saluturi",
  "title": {"he": "ברכות ונימוסים", "en": "Greetings & manners"},
  "subtitle": {"he": "שלום, תודה, בבקשה", "en": "Hello, thanks, please"},
  "icon": "👋",
  "stamp": "Timișoara",
  "skills": [
    {"id": "vocab.greetings", "area": "vocab", "title": {"he": "ברכות", "en": "Greetings"}}
  ],
  "guide": [
    {
      "title": {"he": "…", "en": "…"},
      "body": {"he": "…", "en": "…"},
      "examples": [{"ro": "Bună ziua!", "tr": {"he": "יום טוב!", "en": "Good day!"}}],
      "table": [["", "singular", "plural"], ["m.", "un băiat", "doi băieți"]]
    }
  ],
  "lessons": [
    {"id": "p1-01-l1", "title": {"he": "…", "en": "…"}, "exercises": [ … ]}
  ]
}
```

- `id`, `titleRo`, `icon`, `stamp` are given to you in your assignment — use them exactly.
- **Localized text** is `{"he": "...", "en": "..."}`. A plain JSON string is allowed where the text is the same
  in both languages (i.e. it is Romanian).
- `guide`: 2–4 cards. The mini grammar/usage lesson for the unit: the tutor reads these to the learner.
  `body` ≤ 60 words per language, plain text (no markdown), may contain Romanian words. `examples` (2–5) and
  `table` (optional, first row = header, ≤ 4 columns, short cells) are optional but encouraged.
- `lessons`: the number given in your assignment (usually 3). Lesson ids are `<unitId>-l1`, `-l2`, ….
  Each lesson has **12 exercises** (11–13 allowed), ordered easy → hard. Exercise ids are
  `<lessonId>-e01` … `-e12`.
  Typical arc inside a unit: L1 = new words (recognition heavy), L2 = phrases & sentences,
  L3 = grammar point + production + a mini interview-style exchange.

## Skills

Every exercise has a `skill` id. Skills drive the per-student "strong / weak points" report for the teacher,
so tag precisely: the skill is *the thing the learner gets wrong if they miss this exercise*.

- Skill id = `<area>.<kebab-name>`. `area` ∈ `vocab, verbs, nouns, articles, adjectives, numerals, questions,
  pronouns, phrases, interview, civics`.
- Declare every skill you use in the file's `skills` array (id, area, title he/en). Use 2–6 skills per unit.
- **Reuse these shared ids** when they fit (declare them too, with exactly these titles):

| id | he | en |
|---|---|---|
| verbs.a-fi | הפועל a fi (להיות) | Verb a fi (to be) |
| verbs.a-avea | הפועל a avea (יש לי) | Verb a avea (to have) |
| verbs.group1 | פעלים בקבוצה 1 (‎-a) | Group 1 verbs (-a) |
| verbs.group2 | פעלים בקבוצה 2 (‎-ea) | Group 2 verbs (-ea) |
| verbs.group3 | פעלים בקבוצה 3 (‎-e) | Group 3 verbs (-e) |
| verbs.group4 | פעלים בקבוצה 4 (‎-i / -î) | Group 4 verbs (-i / -î) |
| verbs.modal-sa | פועל + să + פועל | Verb + să + verb |
| verbs.reflexive | פעלים חוזרים (mă, te, se) | Reflexive verbs (mă, te, se) |
| verbs.imi-place | îmi place / îmi plac | îmi place / îmi plac |
| nouns.gender | מין שם העצם | Noun gender |
| nouns.plural | רבים | Plurals |
| articles.indefinite | תווית מסתמת (un, o, niște) | Indefinite article (un, o, niște) |
| articles.definite | יידוע בסוף המילה (‎-ul, -a, -le) | Definite article (-ul, -a, -le) |
| adjectives.agreement | התאמת שם התואר | Adjective agreement |
| adjectives.comparison | דרגות השוואה | Comparison |
| numerals.cardinal | מספרים | Numbers |
| numerals.ordinal | מספרים סודרים | Ordinal numbers |
| numerals.time | שעון ושעות | Telling the time |
| questions.basic | ce, cine, unde, cum | ce, cine, unde, cum |
| questions.quantity | cât, câtă, câți, câte | cât, câtă, câți, câte |
| questions.when-whose | când, de când, al cui | când, de când, al cui |
| pronouns.personal | כינויי גוף | Personal pronouns |
| pronouns.possessive | כינויי שייכות (meu, mea…) | Possessives (meu, mea…) |
| pronouns.demonstrative | כינויי רמז (acesta, acela) | Demonstratives (acesta, acela) |
| phrases.prepositions | מילות יחס (în, la, pe, cu…) | Prepositions (în, la, pe, cu…) |

  Add your own for topics (`vocab.family`, `phrases.shopping`, `interview.about-me`, `civics.symbols` …).

## Exercise types

Common fields: `id`, `type`, `skill`, `explain` (required except for `match` and `speak`), `hint` (optional;
a nudge that does not reveal the answer). `ro` is always Romanian; the app can read it aloud.

### `choice` — multiple choice
```json
{"id":"p1-01-l1-e01","type":"choice","skill":"vocab.greetings",
 "prompt":{"he":"מה פירוש המילה?","en":"What does this mean?"},
 "ro":"Mulțumesc",
 "options":[{"he":"תודה","en":"Thank you"},{"he":"בבקשה","en":"Please"},{"he":"סליחה","en":"Sorry"}],
 "answer":"Thank you",
 "explain":{"he":"Mulțumesc = תודה. כדי להדגיש: Mulțumesc mult (תודה רבה).","en":"Mulțumesc = thank you. Stronger: Mulțumesc mult."}}
```
- `prompt` required. `ro` optional (the Romanian word/sentence in focus).
- 3–4 `options`; each a string (Romanian) or `{he,en}`. Exactly one is right. Distractors must be plausible
  but unambiguously wrong.
- `answer` = the exact text of the right option; for `{he,en}` options use its **`en`** text.
- Use it for: meaning of a word, "how do you say…", pick the grammatical form, pick the right reply in a dialogue,
  true/false facts (options `{"he":"נכון","en":"True"}` / `{"he":"לא נכון","en":"False"}`).

### `cloze` — fill the blank from options
```json
{"type":"cloze","skill":"verbs.a-fi","ro":"Eu ___ din Israel.","options":["sunt","ești","este"],"answer":"sunt",
 "tr":{"he":"אני מישראל.","en":"I am from Israel."},
 "explain":{"he":"עם eu הצורה היא sunt. ești שייך ל-tu.","en":"With eu the form is sunt; ești goes with tu."}}
```
- `ro` contains exactly one `___`. Options are Romanian strings (3–4). `tr` = translation of the full sentence.

### `build` — arrange word tiles into a Romanian sentence
```json
{"type":"build","skill":"phrases.introductions","tr":{"he":"אני גר בחיפה.","en":"I live in Haifa."},
 "answer":"Eu locuiesc în Haifa.","accept":["Locuiesc în Haifa."],"distractors":["la","ești","locuim"],
 "explain":{"he":"…","en":"…"}}
```
- `answer` = the Romanian sentence, 3–8 words. `distractors` = 2–4 extra Romanian words that are wrong here.
- `accept` = other correct sentences that can be built from the tiles (e.g. different word order). Optional.
- No distractor may make a second correct sentence.

### `type` — type the Romanian answer
```json
{"type":"type","skill":"vocab.greetings","prompt":{"he":"כתבו ברומנית","en":"Write in Romanian"},
 "tr":{"he":"לילה טוב","en":"Good night"},"answer":"Noapte bună","accept":["noapte buna"],
 "explain":{"he":"…","en":"…"}}
```
- Either `tr` (text to translate into Romanian) or `ro` with one `___` (plus `tr` for the whole sentence) —
  e.g. conjugation: `"ro":"Noi ___ în București. (a locui)"`.
- Keep answers short (1–5 words). List every acceptable variant in `accept` (with/without pronoun, synonyms).
  The app already ignores case, punctuation and missing diacritics — do not add variants for those.

### `match` — match pairs
```json
{"type":"match","skill":"vocab.family","pairs":[{"ro":"mamă","tr":{"he":"אמא","en":"mother"}}, …]}
```
- 4–5 pairs. All `ro` distinct, all meanings distinct. No `explain` needed.

### `listen` — hear Romanian (text-to-speech)
```json
{"type":"listen","skill":"vocab.greetings","ro":"Bună seara!",
 "options":[{"he":"ערב טוב","en":"Good evening"},{"he":"בוקר טוב","en":"Good morning"},{"he":"לילה טוב","en":"Good night"}],
 "answer":"Good evening","explain":{"he":"seara = הערב.","en":"seara = evening."}}
```
- With `options`: learner hears `ro` and picks its meaning (options `{he,en}`) or picks what was said
  (options = Romanian strings, include near-sounding distractors). `answer` as in `choice`.
- Without `options`: dictation — learner types what they heard; then `answer` = `ro` text (≤ 6 words) and `tr` is
  shown afterwards. Keep `ro` short and clearly pronounceable.

### `speak` — interview-style open question (learner writes or dictates a free answer)
```json
{"type":"speak","skill":"interview.about-me","ro":"De unde sunteți?",
 "tr":{"he":"מאיפה אתם / אתה (בפנייה מנומסת)?","en":"Where are you from? (formal)"},
 "model":"Sunt din Israel. Locuiesc în Tel Aviv.",
 "modelTr":{"he":"אני מישראל. אני גר/ה בתל אביב.","en":"I am from Israel. I live in Tel Aviv."},
 "keywords":[["sunt","suntem","vin"],["din"]],
 "hint":{"he":"התחילו ב-Sunt din…","en":"Start with: Sunt din…"},
 "explain":{"he":"בראיון פונים בלשון מנומסת (dumneavoastră → sunteți), אבל עונים בגוף ראשון: Sunt din…","en":"…"}}
```
- `keywords`: list of groups; the answer passes when it contains **at least one alternative from every group**.
  Alternatives are matched as whole words, diacritics ignored; end with `*` for a prefix match
  (`"locui*"` matches locuiesc, locuim). Choose keywords any correct personal answer must contain — never
  specific facts about the model person (not "Israel", not "Tel Aviv").
- `model` must satisfy its own keywords. Used mainly in the Interview section; elsewhere at most one per lesson.

## Lesson mix (12 exercises)

A good default: 1 `match`, 3–4 `choice`, 2 `cloze`, 2 `build`, 1–2 `type`, 1–2 `listen` — shift toward
`type`/`build`/`speak` in later lessons of a unit. Vary prompts; do not repeat the same sentence across
exercises of one lesson, but **do** recycle the unit's key words several times across its lessons.

## Checklist before you finish

- `python3 tools/build_content.py --check content-src/units/<unitId>.json` prints `OK`.
- Every Romanian form double-checked (gender, plural, conjugation, article). When unsure, choose a
  simpler sentence you are certain about.
- No personal data, no verbatim reading passages from the transcripts.
