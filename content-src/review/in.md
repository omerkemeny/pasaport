# Interview section review (in-01 … in-07)

All files re-checked with `build_content.py --check`: OK, 0 errors. Speak keywords were tested against answers from three imagined learners (married retired woman born in Israel, single male student aged 25, divorced man born in Romania), plus short answers. Empty and off-topic answers still fail.

## in-01
- in-01-l2-e12: "Sunt israeliană" (the adjective form, common in speech) was rejected → added "Sunt israeliană" / "Eu sunt israeliană" to accept.
- in-01-l3-e02: the common answer "Mă cheamă…" failed → added "cheamă" to keywords.
- in-01-l3-e04: required "am", so the short answer "Douăzeci și cinci de ani." failed → keywords are now [ani, an].
- in-01-l3-e06: required "născut", so short answers ("În 1999.", "Pe 12 mai 1999.") failed → keywords are now născut* / a year (19*, 20*) / a month name.
- in-01-l3-e07: required sunt/vin + din, so "Sunt israeliancă." and "Din Israel." failed → one group: din / israelian* / român* / născut*.
- in-01-l3-e08: "Locuim…" and "Trăiesc…" failed, and so did the short answer "În Netanya." → one group: locui* / stau / stăm / trăiesc / trăim / în / la.
- in-01-l3-e10: required a verb, so "Ebraică, rusă și puțin română." failed → one group of verbs plus language names (added ucrainean*, portughez*, turc*, persan*, olandez*, idiș*). Dropped "știu" so that "Nu știu" no longer passes.
- in-01-l3-e12: required "sunt", so "Divorțat." failed → status words only; added măritat*, celibatar*.

## in-02
- in-02-l2-e04: "Am doi copii, o fată și un băiat." is equally correct but was rejected → added to accept.
- in-02-l2-e05: "Am o soră și un frate" was rejected → added with and without "Eu".
- in-02-l2-e09: "Au emigrat în 1950 în Israel." was rejected → added to accept.
- in-02-l3-e02: required am/avem, so "Da, doi copii." failed → one group of child nouns (added copiii, copilul, fiul, fiica).
- in-02-l3-e03: "Mama mea este Dana…", "Mama se cheamă…" and "Numele mamei…" failed → added cheamă/chema/numele/este/e/era and mamă/mamei/tată/tatălui/părinți/părinților.
- in-02-l3-e04: the natural "Nu, sunt singur la părinți." failed, and so did forms with the article (fratele, sora…) → one group of sibling words plus singur*.
- in-02-l3-e06: a learner who was born in Romania himself ("Eu m-am născut în România") failed, and so did siblings, spouse and family → added eu, m-am, noi, frat*, sor*, soț*, famili*, toți (and din as an alternative to născut*).
- in-02-l3-e07: required "în", so "Au emigrat… după război." failed; "În 1950." failed too → one group: emigrat*/plecat*/venit*/imigrat*/19*/alia.
- in-02-l3-e09: required both fost and a citizenship word, so "Da, au fost." failed → one group (fost / cetățe* / român* / erau / era). A bare "Da" still fails.
- in-02-l3-e11: "Nu, niciodată." and "Da, o dată." failed → added niciodată, ori, dată, vizitat*.

## in-03
- in-03-l2-e06: "Sunt la pensie" (taught in in-07) was rejected → added to accept.
- in-03-l2-e07: the valid word order "La universitate am studiat informatică." was rejected → added to accept.
- in-03-l3-e02: "Pensionar." and "Am lucrat ca…" failed → added pensionar*, pensie, student*, lucrat, lucram, muncesc.
- in-03-l3-e04: "Am făcut facultatea…", "Am absolvit…" and other forms failed → studi*, absolvit, învățat, făcut, facultat*, universitat*, lice*, școal*.
- in-03-l3-e06: a student's day ("Merg la universitate și învăț") could fail → added studiez, învăț, stau, fac.
- in-03-l3-e08: a retiree's "Stau cu nepoții." failed → added stau, văd, vizitez, petrec, iubesc, prefer.
- in-03-l3-e10: the short answer "Un an." failed → added an, ani, luni, lună.

## in-04
- guide card 2: it taught "cetățeană română" while in-02 teaches "cetățeancă română" → it now names both forms ("cetățeană (or cetățeancă) română").
- in-04-l3-e02: "Tatăl meu s-a născut în România." and "M-am născut în România." (applicant born in Romania) failed → added că, născut*, mama, tatăl, tata, părinț*, străbunic*, rădăcin*, român*, cultur*, iubesc.
- in-04-l3-e04: only the exact word "românia" counted, so "românii…" and "Europa" failed → român*, plus europa, oraș*, mâncare*.
- in-04-l3-e08: the short answer "Mâncarea și oamenii." failed → added the likely nouns (mâncare*, munți*, oameni*, muzic*, cultur*, oraș*, natur*, istori*, mare*).
- in-04-l3-e12: "Vrem să…" and "Intenționez să…" failed → added vrem, dorim, intenționez, să.

## in-05
- in-05-l1-e10: the valid order "La ora zece am o programare." was rejected → added to accept.
- in-05-l3-e07: "Poftiți copiile și actele." was rejected → added to accept.
- in-05-l3-e10: "Vă rog, puteți vorbi mai rar?" was rejected → added to accept.
- in-05-l3-e11: the realistic "Am venit pentru interviul de cetățenie." and "Sunt aici pentru interviu." failed → one group: programar* / interviu* / cetățeni* / dosar* / venit.
- in-05-l3-e12: added "înțeleg" ("Nu înțeleg…").

## in-06 (the oath matches CIVICS_FACTS word for word everywhere; the glosses are correct)
- guide card 1 (body + example): "נותנים את שבועת האמונים" / "לתת שבועה" is a calque, not Hebrew → "נשבעים שבועת אמונים", "'להישבע' = a depune jurământul"; example tr → "השבועה נאמרת ברומנית."
- in-06-l1-e09: option "לתת את השבועה (להישבע)" → "להישבע רשמית".
- in-06-l1-e12: tr "את השבועה נותנים ברומנית." → "השבועה נאמרת ברומנית."; the explain gloss of se depune was adjusted to match.
- in-06-l3-e12: prompt "נותנים את השבועה" → "נשבעים את השבועה"; in the explain, "se depune la ceremonie" → "la o ceremonie" (more natural Romanian, he + en).
- in-06-l3-e13: tr "אני נותן את השבועה." → "אני נשבע את השבועה."

## in-07
- in-07-l1-e04: the short answer "În Cluj." to "În ce oraș…?" failed → added în, la.
- in-07-l1-e06: an applicant born in Romania ("Eu m-am născut în România.") failed, and so did "Bunicii mei, din Bacău." → added eu, m-am, noi, tata, unchi*, mătuș*; added din as an alternative to născut*.
- in-07-l1-e07: added muncesc, lucrat, studiez, predau.
- in-07-l1-e11 and in-07-l3-e11: "because" was required, so "Bunicul meu s-a născut în România." and "Vreau să păstrez legătura…" failed → added reason words (vreau, doresc, familia, bunic*, născut*, părinț*, mama, tata, rădăcin*, român*…).
- in-07-l2-e03: the short date answers failed → added years (19*, 20*) and month names.
- in-07-l2-e04: "Locuim…", "Trăim…" and "În Netanya." failed → added stăm, trăim, în, la.
- in-07-l2-e05: the valid order "Vă rog, puteți repeta întrebarea?" was rejected → added to accept.
- in-07-l2-e06: added despărțit*, măritat*, celibatar*.
- in-07-l2-e08: "Citesc și mă plimb." and "Joc fotbal." failed → added common activity verbs.
- in-07-l2-e10: exact words only → prefixes albastr*/galben*/roș*, so the agreeing forms (roșie…) also pass.
- in-07-l3-e02: "Sunt Tom Levi." failed → added sunt.
- in-07-l3-e03: the short answer "Israeliană." failed → added israelian*.
- in-07-l3-e04: an applicant born in Romania ("M-am născut în România.") failed → added eu, m-am, noi, născut*, român*, rădăcin*, rude, tata.
- in-07-l3-e08: "La un curs.", "De la bunica mea." and "Singur, pe internet." failed → added curs*, profes*, singur*, internet, online, aplicați*, bunic*, părinț*, mama, tata, școal*, familie, acasă.

## Left alone (noted)
- Hebrew formal "you": in-01 and in-02 translate the interviewer as singular (לך, את/ה), while in-03 to in-07 use plural אתם. Each unit is consistent inside itself. Unifying them is a project-wide convention decision, so it was not changed here.
- cetățeancă / cetățeană: both forms are used in the content. They are never offered side by side as options.
