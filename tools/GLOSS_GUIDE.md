# Writing word notes

Pașaport teaches Romanian to Hebrew speakers who are preparing for the Romanian citizenship interview.
Many of them see each lesson's material for the first time inside the app. Word notes are how the app
stops assuming they already know it:

- **Tap note.** The learner taps a Romanian word in a sentence and a small note above it shows what the
  word means *in that sentence*.
- **First-time meaning.** The first time a learner meets a word, its meaning is printed under it.
- **"Before you start" page.** Each lesson opens with the handful of words it teaches, with meanings.

The notes live in `content-src/glosses/<unit>.json`, one file per unit. `tools/glosses.py skeleton` has
already written every file with all sentences and words in place and the meanings empty. Your job is to
fill in the meanings. `tools/glosses.py` explains the file format at the top.

## What is in a skeleton file

- `sentences[]` — every Romanian sentence of the unit a learner can read: `ro` (the sentence), `he` / `en`
  (its translation, when the course has one), `tokens[]` (its words, in order), `phrases[]` (empty).
- Each token has `w` (the word as written), empty `he`, `en`, `base`, and two kinds of hint:
  - `dict` — the senses the Romanian Wiktionary lists for this spelling, e.g. for `nouă`:
    `nouă (num): nine`, `nou (adj) [feminine singular]: new`, `noi (pron): to us`.
  - `teacher` — the Hebrew the group's teacher uses for this word in her own vocabulary lists.
- `lessons{}` — one entry per lesson with empty `words` and `guide`.

The unit itself (questions, answers, the unit's `guide` sections) is in `content-src/units/<unit>.json`.
The teacher's course material is in `materials/*.md` (vocabulary lists: `materials/vocabular.md`).

## Word notes: the rules

For every token write `he`, `en` and `base`.

1. **The meaning in this sentence.** Read the sentence and its translation, then say what this word
   contributes here. `Am nouă ani` → `nouă` = nine. `O casă nouă` → `nouă` = new. Use the `dict` hints to
   pick the sense; if your meaning matches none of them, stop and check you have the right word.
2. **Short.** One to three words, like a pocket dictionary. No full stops, no explanations.
   Alternatives only when both truly apply here (`la` → `ב־ / אל`, `at / to`).
3. **Conjugated verbs say who.** `locuiesc` → `אני גר/ה`, `I live`. `locuiți` → `אתם גרים`, `you live (pl.)`.
   Infinitives after `a`: `a merge` → the `a` is `ל־ (סימן המקור)` / `to (infinitive marker)`, `merge` is
   `ללכת` / `go`.
4. **Nouns and adjectives carry what the ending adds.** `casa` → `הבית`, `the house`. `case` → `בתים`,
   `houses`. `frumoasă` → `יפה (נ׳)`, `beautiful (f.)` when the gender is the point of the sentence;
   otherwise just `יפה`, `beautiful`.
5. **Small grammar words get a meaning a beginner can use.** `să` → `ש־ / ל־`, `to / that`; `mă` →
   `את עצמי`, `myself`; `se` → `(חוזר)`, `(reflexive)`; `o` as an article → `(תווית סתמית, נ׳)`,
   `a / an (f.)`; `pe` marking a person → `את`, `(marks the person)`. When a word has no meaning of its own
   here, give its job in brackets in both languages.
6. **Hebrew.** Natural modern Hebrew, the way a teacher would write it on the board. Prefer the `teacher`
   hint whenever it fits the sentence. No niqqud. Where Hebrew needs a gender, use the masculine form with
   `/ה` only if the sentence leaves it open.
7. **English.** Lower case, except proper nouns and `I`.
8. **Names and numbers.** A name gets itself: `Maria` → `מריה`, `Maria`; `București` → `בוקרשט`,
   `Bucharest`. Digits stay digits in both (`2007` → `2007`, `2007`).
9. **`base`** is the dictionary form a learner would look up: verbs as the infinitive with `a`
   (`locuiesc` → `a locui`); nouns in the singular without the article (`casele` → `casă`); adjectives in
   the masculine singular (`frumoasă` → `frumos`); everything else the word itself in lower case.
   Hyphenated forms keep both parts (`într-o` → `într-o`; `m-am` → `m-am`).
10. **Never** change `ro`, `w`, the order of words or sentences, and never add or remove a sentence. The
    checker compares them with the course.

## Phrases

Some groups of words mean something the single words do not: `Îmi pare rău` (sorry), `La revedere`
(goodbye), `Ce mai faci?` (how are you?), `Mă numesc` (my name is), `îmi place` (I like), `Cât e ceasul?`
(what time is it?), `de la … până la` (from … to), `a avea nevoie de` (to need).

Mark each one in `phrases` with the index of its first and last word (0-based, inclusive) and its meaning
in both languages. The words inside the phrase still get their own literal notes: a learner should be able
to see both that `pare` is "seems" and that the three words together are "sorry".

Mark a phrase only when the whole is not the sum of its parts. Ordinary word groups (`o casă mare`) are
not phrases.

## Lesson entries

For each lesson fill:

- **`words`** — the 5 to 10 words or short phrases a first-time learner must know before answering this
  lesson's questions (3 to 12 are accepted). Rules:
  - Only things that appear in this lesson, written the way the lesson writes them (`ro` may be a phrase
    such as `Bună ziua`). The checker rejects a word the lesson never uses.
  - What this lesson *introduces*: leave out words already listed for an earlier lesson of the same unit,
    and everyday words every earlier unit has used.
  - For a grammar lesson include the grammar words themselves (`un`, `o`, `niște`; `mai … decât`).
  - In the order the lesson uses them. Meanings in dictionary style, in the teacher's wording where she
    has one: `{"ro": "mulțumesc", "he": "תודה", "en": "thank you"}`.
- **`guide`** — which of the unit's `guide` sections (0-based index into the unit's `guide` list) explain
  what this lesson practises. One, or two when the lesson really needs both.

## How to work

1. Read this guide, `content-src/units/<unit>.json` and the skeleton `content-src/glosses/<unit>.json`.
2. Write your answers to `build/gloss-work/<unit>.answers.json` in the compact form below, then apply
   them. This fills the skeleton in place and runs the checker:

   ```bash
   python3 tools/glosses.py apply p1-01 build/gloss-work/p1-01.answers.json
   ```

   ```json
   {"lessons": {"p1-01-l1": {"words": [["Bună ziua", "שלום (רשמי)", "hello (formal)"]], "guide": [0]}},
    "sentences": {"0": {"t": [["יש לי", "I have", "a avea"], ["תשע", "nine", "nouă"], ["שנים", "years", "an"]],
                        "p": [[0, 2, "אני בן תשע", "I am nine years old"]]}}}
   ```

   Sentence keys are indexes into the skeleton's `sentences` list; `t` has one `[he, en, base]` per word.
3. Fix whatever the checker reports and apply again until it prints `0 problem(s)` for the unit.
4. Reread your own notes once against the sentence translations, as a learner would: tap each word in
   your head and ask whether the note would help or mislead.

Work on one unit at a time and finish it before starting the next. Touch only your units' files in
`content-src/glosses/` and `build/gloss-work/`.

## House style (settled after the first pass)

- **The verb "to be".** Hebrew has no present-tense "is", and a bare pronoun as the note (`este` → `הוא`)
  reads as "he". Linking uses: `este` / `e` → `הוא/היא (להיות)`, `is`; with no subject → `זה (להיות)`,
  `it is`; `sunt` → `אני (להיות)`, `I am` or `הם/הן (להיות)`, `are`. Where something *is somewhere* →
  `נמצא/ת`, `is`; where something *exists* → `יש`, `there is`.
- **Teacher hints are a suggestion.** The `teacher` hint is the teacher's Hebrew for the word in her
  vocabulary list, which may be another sense (`mare` = sea in her list, "big" in most sentences). Use it
  only when it is the meaning the word has in the sentence.
- **Past-tense helpers** (`am`, `ai`, `a`, `au` before a participle): `(עזר לזמן עבר)`, `(past tense
  helper)`, with the person where it helps (`am` → `אני (עבר)`, `I (past)`); the participle carries the
  meaning; the pair is also a phrase (`am fost` → `הייתי`, `I was`).
- **A verb after `să`** gets the Hebrew infinitive and who, never a Hebrew future form, which a learner
  reads as "I will": `Vreau să cumpăr` → `cumpăr` = `לקנות (אני)`, `buy (I)`.
- **Polite forms** (`dumneavoastră`, `-ți` verbs addressing one person) are singular with `(מנומס)` /
  `(polite)`: `aveți` → `יש לך (מנומס)`, `you have (polite)`. The tag is always `(מנומס)`.
- **`ziua`** (the day) is `ה־יום`, with the hyphen, because `היום` reads as "today".
- **Bases:** `două` → `doi`; the article `o` → `o`; names keep their capital.
- **Future helpers.** `o să` → `(סימן עתיד)`, `(future marker: will)`, as one phrase with the verb
  (`o să merg` → `אלך`, `I will go`); the verb after it follows the `să` rule above. `voi / vei / va / vom /
  veți / vor` before an infinitive → `(עתיד, אני)` …, `will (I)` …, and the pair is a phrase (`voi merge` →
  `אלך`, `I will go`). `voi` as "you (pl.)" is `אתם`, `you (pl.)`.
- **Imperfect** (`mergeam`, `eram`): the Hebrew past with a marker of habit where it helps, `הייתי הולך`,
  `I used to go / was going`; `eram` → `הייתי`, `I was`.
- **Imperative** (`Luați!`, `Nu intrați!`): `קחו (ציווי)`, `take! (plural / polite)`.
- **Signs and form labels** (`Intrare`, `Nume`, `Accesul interzis`) are noted like any other word.

## Reviewing

A review is a second pair of eyes, not a rewrite. Read each sentence with its translation and each note
the way a beginner would, and change a note only when it is wrong or would mislead:

- the wrong meaning for this sentence (the other sense of a double-meaning word);
- the wrong person, number, gender or tense;
- Hebrew that is not what a Hebrew speaker would write, or that reads as a different word;
- Hebrew and English that say different things;
- a `base` that is not the dictionary form;
- a missing phrase where the whole clearly is not the sum of the words, or a "phrase" that is just words;
- a lesson word list that leaves out something a first-timer cannot answer the lesson without, or lists
  what the lesson never teaches.

Leave alone anything that is merely a different but acceptable wording.

`python3 tools/glosses.py view <unit>` prints a unit compactly. Corrections go through the same
`apply` command with an answers file that contains only the sentences (and lessons) you change — each
changed sentence with *all* its words.
