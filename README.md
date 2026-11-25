# Pașaport

An iOS app that teaches Romanian to Hebrew speakers who are preparing for the Romanian citizenship
language interview. It was built for one study group and its teacher: short lessons along a map of
Romania, word-by-word help for first-time learners, natural-sounding audio, and a progress report
each student can share with the teacher.

The app is in TestFlight beta.

## What it does

- **A route across Romania.** Six sections, 65 cities, 195 lessons, about 2,400 questions. Each city is
  one topic (greetings, the clock, at the doctor, the past tense, interview questions, civics).
- **Seven kinds of question:** match pairs, multiple choice, fill the gap, build a sentence from word
  tiles, type the answer, listen, and speak.
- **Teach before asking.** Every lesson opens with a "Before you start" page listing its new words and
  the rule it practises. Any Romanian word in a question can be tapped for its meaning *in that
  sentence* (about 10,500 hand-written notes), and a word seen for the first time has its meaning
  printed under it.
- **Audio without a network.** Around 6,000 pre-recorded clips from an offline neural voice, packed
  into one file with an index.
- **Forgiving answer checking.** Missing diacritics and small spelling slips count as "almost right"
  and show the correct spelling.
- **Resume where you stopped.** A lesson left in the middle reopens on the same question.
- **Teacher view.** A student exports a report (accuracy per skill, weak spots, flagged notes) and the
  teacher's copy of the app collects them.
- Hebrew or English interface, right-to-left aware. No account, no server, no tracking: everything
  stays on the phone.

## How it is built

| Layer | What | Where |
|---|---|---|
| Screens | SwiftUI (iOS 17+), state in one `@Observable` object | `Pasaport/Pasaport/Features`, `UI` |
| Logic | Lesson sessions, answer checking, per-skill insights, word notes | `Pasaport/Pasaport/Engine` |
| Storage | Progress saved as JSON on the device | `Pasaport/Pasaport/Models`, `Services` |
| Content source | One JSON file per unit, plus an outline | `content-src/` |
| Content build | Python script that validates every exercise and bundles the lessons | `tools/build_content.py` |
| Word notes | Per-sentence meanings, checked and merged by a Python tool | `content-src/glosses/`, `tools/glosses.py` |
| Voice | Batch text-to-speech into a single pack file | `tools/make_voice.py` |
| Tests | A Swift test program that compiles the engine and runs about 31,000 checks | `tools/tests/` |
| Screenshots | Off-screen renders of every screen for visual review | `tools/snapshot/` |

Lessons are data, not code. The app only reads the bundled JSON, so a lesson can be added or fixed
without touching Swift. The build script refuses to bundle content that breaks a rule (an answer that
is not among the options, a skill that does not exist, a word asked for before it was shown).

## Building

Requires Xcode 16 or later and Python 3.

```bash
python3 tools/build_content.py     # validate and bundle the lessons
python3 tools/glosses.py merge     # bundle the word notes
tools/tests/run.sh                 # run the checks
open Pasaport/Pasaport.xcodeproj   # build and run from Xcode
```

Set your own development team in the project's signing settings before running on a device.

The teacher's original handouts are not part of this repository. `tools/glosses.py` uses them only for
optional hints and works without them.

## How it was made

The product, its audience, the features and the design direction were decided by the author, who also
tested each build on a phone and collected feedback from the study group. The code, the lesson
content and the word notes were written with AI assistance (Claude Code), under that direction, with
a write-then-independent-review pass for all content.

## Credits

- Word meanings were cross-checked against [Wiktionary](https://en.wiktionary.org) data
  (CC BY-SA 4.0), via the [Kaikki.org](https://kaikki.org) machine-readable extract.
- Audio was generated with [Piper](https://github.com/rhasspy/piper) and the Romanian
  ["Liana" voice](https://huggingface.co/eduardem/piper-liana-romanian), licensed CC BY-NC 4.0. The
  audio pack in this repository is derived from that voice and is for non-commercial use only.
- Lessons follow the course of the study group's teacher; the exercises were written for the app.
