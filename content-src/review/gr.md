# Grammar section review (gr-01 … gr-11)

Reviewed 401 exercises and 44 guide cards. All 11 files pass `build_content.py --check` (OK, 0 errors, 0 warnings).

## Terminology (all units)
- gr-01, gr-02, gr-03, gr-06, gr-07 (subtitle, skill titles, guide cards, explains): Hebrew used "נייטרלי" for neuter while gr-04/gr-05 used "סתמי". Changed every "נייטרלי/ת/ים/ות" to "סתמי/ת/ים/ות" so all 11 units use זכר / נקבה / סתמי.

## gr-01
- gr-01-l1-e11 (build): "Am un câine și o casă." can be built from the same tiles and is correct. Added it to `accept`.
- gr-01-l2-e10 (build): "Avem o mașină și un telefon." can be built from the same tiles and is correct. Added it to `accept`.
- gr-01-l3-e06 (explain): the rule said nationalities in "-an take -ancă", but the example român ends in -ân. Changed it to "-an or -ân add -că" (he/en).

## gr-02
- Guide card 1 (masculine): the rule said a final -l always disappears (copil–copii). It does not (elev–elevi, consul–consuli). Hedged it to "in some words -l too" (he/en).
- Guide card 3 (neuter): the rule said nouns in -or/-on always get oa. Hedged it to "Many nouns…" (he/en).
- gr-02-l1-e09 (explain): the same over-general -l rule. Hedged it to "In some words…" (he/en).
- gr-02-l1-e10 (build): added the valid alternative order "Sunt zece studenți în clasă." to `accept`.
- gr-02-l2-e11 (build): added the valid alternative order "Am un frate și două surori." to `accept`.
- gr-02-l3-e03 (explain): it claimed "a final -i marks the masculine", which is false because feminine plurals also end in -i (mașini, cărți). Replaced it with "Neuter plurals end in -e or -uri, so scauni is wrong" (he/en).
- gr-02-l3-e07 (explain): "Neuter nouns ending in -or take -oare" was stated as absolute. Hedged it to "Many…" (he/en).
- gr-02-l3-e09 (build): added the valid alternative orders "În oraș sunt multe muzee și parcuri." and "Sunt multe parcuri și muzee în oraș." to `accept`.

## gr-03
- Guide card 1: it said niște is for the plural only, but its own example is "niște pâine" (singular, uncountable). Changed it to "in the plural (any gender) and with uncountables" (he/en).
- gr-03-l3-e12 (speak): the keywords forced "merg/vin" + "cu/pe jos", so truthful answers such as "Iau autobuzul" or "Lucrez de acasă" failed. Widened both keyword groups.

## gr-04
- gr-04-l1-e03 (explain, en): the Hebrew transliteration "smeicha" was wrong. Changed it to "smecha" (שמחה).
- gr-04-l3-e12 (speak): the keywords required a noun like casă/apartament, so natural answers such as "Este mică și frumoasă." or "Locuiesc într-un apartament mic." failed. Replaced them with a single verb group (este/e/are/am/locuiesc/locuim).

## gr-07
- Guide card 1 table: the plural row put "primii / ultimii" under the "m. / n." column, but the neuter plural is primele/ultimele. Added "(n.: primele / ultimele)" to that cell.

## gr-08
- gr-08-l1-e12 (build): added the valid alternative order "Copiii dansează și cântă mult." to `accept`.
- gr-08-l3-e11 (build): added the valid alternative order "Lucrăm și locuim în Haifa." to `accept`.

## gr-10
- Guide card 3 (să + 3rd person): the "ending swaps" rule was presented as universal. It missed -ează → -eze (să lucreze) and the irregulars. Reworded it to "usually", added -ează → -eze, and added the irregulars să fie, să aibă, să știe, să dea, să stea, să bea, să ia (he/en).
- gr-10-l3-e09 (build): added the valid orders "Diseară nu pot veni." and "Diseară nu pot să vin." to `accept`.

## gr-11
- Guide card 2: "With no noun after it, say cât" is over-general (Câți sunteți?). Restricted it to price, time or amount (he/en).
- gr-11-l1-e09 (explain): "a verb follows, so always cât" had the same problem. Reworded it to "you are asking a price – so cât" (he/en).
- Guide card 3: "pe is used only for people" was too strong. Changed "only" to "mainly" (he/en).
- Guide card 4: the genitive was given as "m. -ului, f. -ei", but -ului is masculine and neuter (cinematograf is neuter) and the feminine is also -ii (cărții). Changed it to "m./n. -ului; f. usually -ei … or -ii (cărții)" (he/en).

## Checked and left unchanged (noted)
- gr-01-l3-e10: "profesor" is a distractor although "Ea este profesor" is sometimes heard for women. Left it, because the unit teaches the feminine forms.
- gr-05-l2-e11: `accept` includes "atât de … ca" (the standard is "atât de … cât"). The lenient accept is harmless.
- gr-03 keeps "ה' הידיעה" in titles and analogies to Hebrew. The grammatical term "יידוע" is used consistently elsewhere.
- gr-10 guide card 1 calls a putea and a ști "irregular". This is loose but harmless.
