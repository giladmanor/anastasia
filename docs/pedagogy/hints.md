# Hints that teach: research and design

Status: research note and design (December 2026). The user answered the open questions
of section 7. The answers are in "Decisions" below. The game implements this design
(`lib/games/cross_math/logic/hint_*.dart`, `ui/hint_*.dart`).

## Decisions

The user gave these answers to the questions of section 7:

1. 47 + 38: use the base-ten blocks. Do the units first, then the המרה, then the tens.
2. Words: use "יחידות" and "ציר המספרים". The user will check the words of the school
   later.
3. The vertical (column) form comes later only. It is an advanced hint at a high fade
   level (L1 and L0).
4. The child types the answer with the number pad. There is no drag now. Actions on the
   model come later.
5. The last stage ("show the answer") comes after 2 more wrong tries. The child types the
   answer. A similar equation comes later. An answer after a hint still gives a star.
6. Do not use the compensation method now.
7. The number line goes from left (small) to right (large).
8. A hint of 15 seconds is acceptable. A longer hint stops before the last step.
9. A short intro screen teaches "עשרת", "יחידה", and "קפיצה" one time, before the first
   hint. The child can skip it. The voice uses the gender of the child.

This note answers one question: how can a hint in cross math help a grade-2 child learn
the method, and not only get the number? A hint in this design is a short animation
(about 5–15 seconds) with Hebrew voice. The animation uses the real numbers of the
equation. The animation stops before the last step, and the child does that step.

Contents:

1. Summary of the findings
2. The methods, and which method suits which equation
3. Research on hints, worked examples, and animations for young children
4. Recommended hint design (mapping, stages, fading)
5. Storyboards with Hebrew narration
6. Notes for the Flutter implementation
7. Open questions
8. Sources

---

## 1. Summary of the findings

1. The Israeli grade-2 program teaches addition and subtraction to 100 (and more, "לפי
   יכולת התלמידים"). It teaches first "בלי המרה", then "עם המרה". It teaches the horizontal
   form (במאוזן, 18 hours) before the vertical form (במאונך, 11 hours) [IL-B].
2. The Israeli program asks for the use of the inverse relation of + and − ("הכרת החיבור
   והחיסור כפעולות הפוכות זו לזו"). It asks for "simple equations" with a missing number,
   solved by "ניסוי ובדיקה" (try and check), and not by an algorithm [IL-B].
3. The Israeli program says that each child can solve "בדרך סבירה הנראית לו". It shows
   different ways for one exercise, for example `17+15=20-3+15` and `17+15=7+5+10+10`. It
   also says: "אין צורך ללמד את כל התלמידים את כל הדרכים" [IL-B].
4. The Israeli program warns against a mechanical-only vertical method. The vertical method
   must come from the decimal structure (tens and units) [IL-B].
5. The Common Core grade-2 standard (2.NBT.7) asks for models or drawings, strategies based
   on place value, properties of operations, and the relation between + and −. The child
   adds "tens and tens, ones and ones", and sometimes composes or decomposes a ten or a
   hundred [NBT].
6. The progression document shows "adding on" (counting up) for subtraction, for example
   `302 − 184` as `184 +6 +10 +100 +2`. It says that this strategy "is especially useful in
   unknown addend situations" [NBT].
7. Fuson and Beckmann recommend this order for subtraction: first check each column and
   ungroup where necessary, then subtract. The alternative order causes the error "smaller
   digit from larger digit" (for example `94 − 36 = 62`) [FB].
8. A Dutch study with 275 grade-2 children found that the empty number line is "a very
   powerful model" for addition and subtraction to 100 [KBT]. Teacher guides recommend
   jumps of ten and not jumps of one [ALB]. A learning progression moves from counting by
   ones to jumps of tens [EHF].
9. The missing-start problem ("? − 38 = 47") is the most difficult type for young children.
   The missing-change problem is a little more difficult than the missing-result problem
   [CGI].
10. Worked examples help most early in learning. The support must fade: the learner does
    more steps over time. "Backward fading" removes the last step first [EEF-WE], [RAMS].
11. Self-explanation helps children of age 8–11 to transfer a procedure [RJ].
12. Hints in tutor software have a known problem: some children tap through the hints to get
    the answer ("hint abuse"), and they learn less [AL16], [AN26]. A "bottom-out" hint can
    work as a worked example if the child studies it [SKS].
13. Multimedia research recommends: narration with the picture at the same time, short
    segments, highlights on the important part, no extra decoration, and control of the pace
    by the learner [MAY], [HKS].
14. Manipulatives and representations are a temporary scaffold. Remove them when the child
    is independent [EEF-KS2]. "Concreteness fading" (concrete, then picture, then symbols)
    gives better transfer than concrete-only or abstract-only material [FMSG].
15. Israeli teacher material uses these words: "עשרות ויחידות", "עשרת", "המרה" (10 units
    become one ten), "פריטה" / "לפרוט עשרת" (one ten becomes 10 units), "ציר מספרים",
    "ישר המספרים", "לוח המאה", "תחנה בעשרת שלמה", and "מקלות" / "קוביות" / "משטחים" /
    "לבני דינס" for base-ten blocks [IL-LP], [IL-K2].

---

## 2. The methods, and which method suits which equation

### 2.1 The methods

| Method | Hebrew words | What the child sees | Evidence and curriculum |
|--------|--------------|---------------------|-------------------------|
| Base-ten blocks (tens and units) | "עשרות ויחידות", "מקלות וקוביות", "לבני דינס" | Sticks of ten and single cubes. Ten cubes join into one stick (המרה). One stick breaks into ten cubes (פריטה). | The Israeli program asks for "אמצעי המחשה" [IL-B]. 2.NBT.7 asks for models or drawings [NBT]. The Haifa lesson uses sticks, cubes, and Dienes blocks [IL-LP]. |
| Open number line with jumps | "ציר המספרים" / "ישר המספרים", "קפיצות", "תחנה בעשרת שלמה" | A line with only the necessary numbers. Arcs show jumps of tens and units. | Strong model to 100 [KBT]. Jumps of ten [ALB], [EHF]. The Haifa lesson uses "צעידה על ציר מספרים" and a stop at a whole ten [IL-LP]. |
| Make a ten / bridge through ten | "השלמה לעשרת", "תחנה בעשרת שלמה" | A jump to the next whole ten, then the remainder. | Extension of make-a-ten [NBT]. Example `62-9 = 62-2-7` [IL-LP]. |
| Split into tens and units (expanded form) | "פירוק לעשרות ויחידות" | `47 + 38 = 40 + 30 + 7 + 8`. | `17+15=7+5+10+10` [IL-B]. "Recording combined hundreds, tens, and ones on separate lines" [NBT]. |
| Compensation | "עיגול ותיקון" | `38` becomes `40 − 2`. | `17+15=20-3+15` [IL-B]. `398 + 7` [NBT]. A special strategy for some numbers only [NBT]. |
| Counting up for subtraction (difference as distance) | "השלמה", "כמה חסר עד" | Jumps from the smaller number to the larger number. The answer is the sum of the jumps. | Useful for missing addends [NBT]. Counting up appears in the Haifa lesson [IL-LP]. |
| Column method with regrouping | "במאונך", "המרה", "פריטה" | Digits in columns. A small 1 for a new ten. A crossed digit for a broken ten. | Grade 2, after the horizontal form, without and then with regrouping [IL-B]. Check and ungroup first [FB]. |
| Part-part-whole (bar model) | "חלק, חלק ושלם" | One long bar (the whole) and two short bars (the parts). | Singapore model method, part-whole form [KAUR]. The Israeli program: "קשר אחד בין שלושה מספרים" [IL-B]. |
| Fact family (inverse relation) | "פעולות הפוכות", "תרגילים קשורים" | `47 + 38 = 85`, `85 − 38 = 47`, `85 − 47 = 38`. | [IL-B]. CET "טריו" game with number triples, grades 1–2 [CET]. I did not find the term "משפחת תרגילים" in an official source. |

### 2.2 Which method suits which equation

The game has five equation types (two for +, three for −). The table gives one main method
for each type, and one alternative.

| Type | Example | Main method | Alternative | Why |
|------|---------|-------------|-------------|-----|
| A. Missing result, + | `47 + 38 = ?` | Base-ten blocks: units first, then tens. Show the המרה. | Number line: `47 +30 → 77 +3 → 80 +5 → 85`. | The blocks show why a new ten appears. This prepares the vertical method [IL-B], [NBT]. |
| B. Missing result, − | `85 − 38 = ?` | Base-ten blocks: check the units, פריטה, then subtract. | Counting up on the number line, when the numbers are close or the first number has a zero (`302 − 184`). | The check prevents the "smaller from larger" error [FB]. Counting up avoids two פריטות across a zero [NBT]. |
| C. Missing operand, + | `47 + ? = 85`, `? + 38 = 85` | Bar model (one beat), then counting up on the number line from the known part to the whole. | Fact family: `85 − 47 = ?`. | The question is "how much more?". Counting up answers it directly [NBT]. The fact-family form is a subtraction with פריטה, which is often more difficult. |
| D. Missing subtrahend | `85 − ? = 47` | Bar model, then counting up from 47 to 85. | Blocks: `85 − 47`. | The same picture as type C. |
| E. Missing minuend (start unknown) | `? − 38 = 47` | Bar model: the whole is the two parts together. Then addition `47 + 38` on the number line (or blocks). | Try and check: "נסה 80. 80 − 38 = 42. צריך יותר." | This is the most difficult type [CGI]. The bar model makes the "+" visible. The Israeli program asks for try and check [IL-B]. |

Notes on the number features:

- No regrouping: the same methods, but the animation is shorter. Show "tens with tens,
  units with units" and stop.
- An addend that ends in 8 or 9 (for example `38`, `99`): compensation is a good special
  strategy [NBT], [IL-B]. Add it only after the main methods are stable (open question 7.6).
- 3-digit numbers: the same methods with a third column (מאות). Use a flat square for a
  hundred [NBT], [IL-LP]. Keep the animation in one or two columns of regrouping only.
- Show "the check" in each subtraction hint, also when no פריטה is necessary: "יש מספיק
  יחידות?". Then the child learns to check from the start [FB].

### 2.3 Recommended order of the methods

This order follows the Israeli program [IL-B] and the curriculum levels of the game
(`curriculum/skills/`).

1. Blocks, no regrouping (`add_2d_no_carry`, `sub_2d_no_borrow`). The child learns the
   names "עשרת" and "יחידה" and the picture.
2. Blocks with המרה (`add_2d_carry`).
3. Blocks with פריטה (`sub_2d_borrow`).
4. Number line with jumps of tens: alternative for type A and main method for C and D.
5. Bar model for the missing-operand types (C, D, E).
6. 3-digit numbers with the same models (`add_3d_*`, `sub_3d_*`).
7. Later, at a high fade level: the vertical (column) form, which links the blocks to the
   written method [NBT], [FB], [IL-B].

---

## 3. Research on hints, worked examples, and animations

### 3.1 Worked examples and fading

- A worked example decreases the cognitive load. The learner can look at the reasoning and
  not at the procedure [EEF-WE].
- A full worked example is good early in learning. Later, use partly complete examples
  [EEF-MOD].
- Fading: start with a full example. In each later problem, the learner completes more
  steps. Backward fading removes the last step first. Backward fading had positive effects
  in several studies [RAMS], [G15].
- Application to the game: the animation is a worked example on the real numbers. The child
  always does the last step. With more skill, the child does the last two steps, and so on.

### 3.2 Scaffolding and the contingent rule

- The "contingent" tutor rule: give more help after a failure, and less help after a success
  [WWM].
- A preregistered replication found the effect on later independent work was weaker than in
  the original study [SMIT]. The rule is still a sensible default, but it is not a strong
  guarantee.

### 3.3 Learned helplessness, hint abuse, and productive struggle

- NCTM lists "support productive struggle" as one of eight effective teaching practices. The
  child must have time to think before the help comes [NCTM].
- Some learners tap through all hint levels in less than one second for each level, to get
  the answer. This "hint abuse" relates to less learning [AL16], [AN26].
- A bottom-out hint (the answer) is not always bad. If the child studies it, it works as a
  worked example [SKS].
- Application: each hint level requires a try or a short wait before the next level. The
  answer comes only at the end, and the child must then type it.

### 3.4 Self-explanation and "the child does the last step"

- Self-explanation helped children of age 8–11 to learn and to transfer a procedure [RJ].
  The effect stayed when the study controlled the time on task [MDRJ].
- A 7-year-old child cannot type an explanation. A short prediction question is a simple
  replacement: "כמה עשרות יש עכשיו?". The child then sees the result.

### 3.5 Concrete → representational → abstract (CRA) and concreteness fading

- CRA moves from objects, to pictures, to symbols. Most studies are small, and most are with
  children who have learning difficulties [CRA].
- A systematic review found that "concreteness fading" can give better transfer than
  concrete or abstract material alone [FMSG].
- Representations are a temporary scaffold. Remove them when the child is independent
  [EEF-KS2].
- Application: blocks on a tablet are already a "picture" stage. The fade order in the game
  is: blocks → digits in columns with small marks → the equation only.

### 3.6 What makes an animation effective for this age

Mayer's principles [MAY]:

- Narration and picture at the same time (temporal contiguity). Narration and not on-screen
  text (modality). This is also necessary for children who cannot read (brief, 5.10).
- Short segments (segmenting). One idea in each segment.
- Highlight the important part (signaling). For example, a glow on the ten cubes that join.
- No decoration that is not necessary (coherence).
- Pre-training: teach the names of the parts first ("עשרת", "יחידה", "קפיצה").

Learner-paced animations gave better results and lower load than system-paced animations,
also when the learners used the stop button only a little [HKS].

Practical rules for this game:

1. One hint shows one method. Do not mix blocks and a number line in one hint (except the
   one bar-model beat before the number line).
2. Each beat has one sentence of 4–9 words and one movement.
3. The voice speaks the beat while the movement occurs. The next beat starts when the voice
   stops.
4. The child can tap "שוב" (replay) at any time.
5. The animation stops before the last step. The child types the answer in the cell.

---

## 4. Recommended hint design

### 4.1 The stages

The brief (section 5.7) has four steps: highlight, read, helper, first digit. This proposal
keeps the highlight and replaces the other steps with stages that teach.

| Stage | Name | What occurs | Time |
|-------|------|-------------|------|
| 0 | Select | The game highlights an equation with one blank: "נתחיל מהשורה הזאת." (existing step 1) | 1–2 s |
| 1 | Nudge | The voice reads the equation, then asks one question that points to the method. No picture. | 3–5 s |
| 2 | Model | The animation of the method on the real numbers. It stops before the last step. | 8–15 s |
| 3 | Guided last step | The final picture stays on the screen. The voice asks for the last step. The child types the answer. | child |
| 4 | Show and copy (bottom-out) | Only after two more wrong tries: the animation shows the last step and the answer. The child types it. A similar equation comes later in the round. | 3–5 s |

Rules for the stages:

- The child gets stage 1 after the second wrong try (brief, 5.8) or on request.
- The next stage comes only after one more try, or after 5 seconds with the hint button.
  This stops the tap-through of all stages [AL16].
- If the answer after a hint is wrong, and it is a known error, the game gives a targeted
  nudge before the next stage (section 4.4).
- The game records the highest stage for each equation (brief: "The game records the hints
  that the child used").
- The "first digit" step of the brief gives part of the answer without the method. This
  proposal removes it. The guided last step replaces it.
- The existing "helper" step (`38 − 25 = ?` for `25 + ? = 38`) is the fact-family form. Keep
  it as the last beat of the bar model for type E only ("47 + 38 = ?"). For types C and D,
  counting up is easier than a subtraction with פריטה.

### 4.2 Mapping: equation type → method → stages

| Type | Stage 1 nudge (neutral form) | Stage 2 model | Stage 3 last step |
|------|------------------------------|---------------|-------------------|
| A. `47 + 38 = ?` | "נתחיל מהיחידות. כמה זה שבע ועוד שמונה?" | Blocks, המרה (storyboard 5.1) | "כמה עשרות יש עכשיו?" The child types 85. |
| A, no carry. `42 + 35 = ?` | "עשרות עם עשרות, יחידות עם יחידות." | Blocks, short (5.1 without beat 3) | The child types 77. |
| B. `85 − 38 = ?` | "יש מספיק יחידות כדי להוריד שמונה?" | Blocks, פריטה (5.2) | "כמה עשרות נשארות?" The child types 47. |
| C. `47 + ? = 85` | "כמה צריך להוסיף לארבעים ושבע כדי להגיע לשמונים וחמש?" | Bar, then number line count up (5.3) | "כמה קפצנו בסך הכול?" The child types 38. |
| D. `85 − ? = 47` | "כמה צריך להוריד משמונים וחמש כדי להגיע לארבעים ושבע?" | Bar, then count up from 47 (5.4) | The child types 38. |
| E. `? − 38 = 47` | "הורידו שלושים ושמונה ונשארו ארבעים ושבע. כמה היה בהתחלה?" | Bar, then addition on the number line (5.5) | The child does the last jump. The child types 85. |
| 3-digit +. `456 + 167 = ?` | "נתחיל מהיחידות." | Blocks with three columns (5.6) | "כמה מאות יש?" The child types 623. |
| 3-digit − with a zero. `302 − 184 = ?` | "כמה חסר ממאה שמונים וארבע עד שלוש מאות ושתיים?" | Count up (5.7) | The child adds the jumps and types 118. |

### 4.3 Fading

The game keeps a "hint level" for each child and each hint family. A hint family is the
method and the equation type (for example "blocks, type A, with המרה"). This fits the
existing per-skill statistics.

| Level | First stage that the game offers | Stage 2 content |
|-------|----------------------------------|-----------------|
| L3 (new) | Stage 2 with the full animation. In mode `always`, the first equation of the round shows the full animation as a worked example. | Full blocks or full number line. |
| L2 | Stage 1. Stage 2 on the next try. | Short animation: only the regrouping column, or only the jump to the whole ten. The child does the last two steps (backward fading). |
| L1 | Stage 1 only, on request. | Digits in columns with a small mark for the new ten or the broken ten. No blocks. |
| L0 (independent) | The hint button only. | As L1. |

Rules (the numbers are first values to tune):

1. Three correct answers in a row in a family without a hint: the level goes down by one.
2. Two wrong answers on the same cell after a stage-2 hint: the level goes up by one
   (contingent rule [WWM]).
3. A new skill starts at L3. A skill that the child already passed at L0 starts at L1 after
   a long break (for example 14 days).
4. The hint is always available on request. The game never forces a hint.
5. After an answer with a hint, praise the effort ("הצלחת! כל הכבוד על ההתמדה." from the
   brief). Do not remove stars for a hint (open question 7.5).

### 4.4 Targeted nudges for common errors

The game can compute the value of a common error. If the answer of the child is equal to that
value, the game gives a short targeted nudge. This is better than the next general stage.

| Error | Example | Error value | Nudge (masculine / feminine) |
|-------|---------|-------------|------------------------------|
| Smaller digit from larger digit [FB] | `85 − 38` → 53 | Digit by digit `|a − b|` | "שים לב ליחידות: אפשר להוריד שמונה מחמש?" / "שימי לב ליחידות: אפשר להוריד שמונה מחמש?" |
| New ten not added | `47 + 38` → 75 | Digit by digit `(a + b) mod 10` | "שים לב: שבע ועוד שמונה זה יותר מעשר." / "שימי לב: שבע ועוד שמונה זה יותר מעשר." |
| Digits written together | `47 + 38` → 715 | Concatenate the sums of the columns | The same nudge as the line above. |
| Wrong operation in type C | `47 + ? = 85` → 132 | `a + c` | "בדוק: ארבעים ושבע ועוד מאה שלושים ושתיים, זה שמונים וחמש?" / "בדקי: ..." |
| Wrong operation in type E | `? − 38 = 47` → 9 | `c − b` | "בדוק: תשע פחות שלושים ושמונה, זה אפשרי?" / "בדקי: ..." |

---

## 5. Storyboards with Hebrew narration

Conventions:

- Times are approximate. The real time of a beat is the time of the voice line plus 0.3 s.
  The Carmit voice speaks about 3 words in each second at the project rate.
- Most lines use the "we" form (נחבר, נקפוץ). This form is the same for a boy and a girl. Only
  direct instructions have two forms. The table shows "masculine / feminine".
- Numbers are feminine (abstract numbers, and "עשרת", "יחידה", "מאה", "קפיצה" are feminine
  nouns). This agrees with `hebrewNumberWords(n)` (feminine by default).
- The math layer is left to right: the small numbers on the left of the number line, and the
  hundreds, tens, and units from left to right (as the digits). See open question 7.7.
- Colors: one color for tens, one for units, one for hundreds. The same colors in all hints.

### 5.1 `47 + 38 = ?`: base-ten blocks with המרה (type A)

Layout: the equation at the top. Below it, two areas: "עשרות" (left) and "יחידות" (right).

| Beat | Time | What moves | Narration |
|------|------|------------|-----------|
| 1 | 0–3 s | 4 sticks and 7 cubes appear under "47". 3 sticks and 8 cubes appear under "38". A small digit label shows the count of each group. | "נבנה את המספרים מעשרות ויחידות." |
| 2 | 3–5.5 s | All the cubes slide to the units area. All the sticks slide to the tens area. The units area glows. | "נתחיל מהיחידות: שבע ועוד שמונה." |
| 3 | 5.5–9 s | The 15 cubes line up in a row. Ten cubes glow, join into one stick, and slide to the tens area. 5 cubes stay. | "עשר יחידות הופכות לעשרת אחת. נשארות חמש יחידות." |
| 4 | 9–12 s | The tens area glows. The 4 sticks, the 3 sticks, and the new stick pulse one group at a time. A digit "5" appears under the units area. | "עכשיו העשרות: ארבע, ועוד שלוש, ועוד העשרת החדשה." |
| 5 | 12–14 s | The animation stops. The answer cell pulses. | "כמה עשרות יש? כתוב את התשובה." / "כמה עשרות יש? כתבי את התשובה." |

Stage 4 (bottom-out), only if necessary: the digit "8" appears under the tens area. "שמונה
עשרות וחמש יחידות: שמונים וחמש. כתוב שמונים וחמש." / "... כתבי שמונים וחמש."

Variant without carry (`42 + 35`): omit beat 3. In beat 4 the narration is "עכשיו העשרות:
ארבע ועוד שלוש."

Variant at L2 (backward fading): start at beat 2, show beat 3, then stop. "עכשיו תורך: חבר
את העשרות." / "עכשיו תורך: חברי את העשרות."

### 5.2 `85 − 38 = ?`: base-ten blocks with פריטה (type B)

| Beat | Time | What moves | Narration |
|------|------|------------|-----------|
| 1 | 0–3 s | 8 sticks and 5 cubes appear. Labels "8" and "5". | "שמונים וחמש: שמונה עשרות וחמש יחידות." |
| 2 | 3–6 s | A label "−8" appears above the cubes. The 5 cubes pulse. Then the units area shows an empty outline for the 3 cubes that are missing. | "צריך להוריד שמונה יחידות. יש רק חמש." |
| 3 | 6–10 s | One stick shakes, breaks into 10 cubes, and the cubes slide to the units area. Now 7 sticks and 15 cubes. | "נפרוט עשרת אחת לעשר יחידות. עכשיו יש חמש־עשרה יחידות." |
| 4 | 10–12.5 s | 8 cubes fade out one row at a time. 7 cubes stay. A digit "7" appears. | "נוריד שמונה. נשארות שבע יחידות." |
| 5 | 12.5–15 s | A label "−3" appears above the 7 sticks. The animation stops. | "עכשיו הורד שלוש עשרות. כמה עשרות נשארות?" / "עכשיו הורידי שלוש עשרות. כמה עשרות נשארות?" |

The child types 47. Stage 4: 3 sticks fade out. "נשארות ארבע עשרות ושבע יחידות: ארבעים
ושבע."

Variant without borrow (`87 − 35`): beat 2 says "צריך להוריד חמש יחידות. יש שבע. מספיק!",
and beat 3 is omitted. Always keep the check [FB].

### 5.3 `47 + ? = 85`: bar model, then counting up on the number line (type C)

| Beat | Time | What moves | Narration |
|------|------|------------|-----------|
| 1 | 0–3 s | A long bar "85" appears. Under it, a part "47" (full color) and a part "?" (dashed). | "יש לנו ארבעים ושבע. כמה חסר עד שמונים וחמש?" |
| 2 | 3–5 s | The bar shrinks into a number line. Only two marks: 47 (left) and 85 (right, with a flag). | "נקפוץ מארבעים ושבע עד שמונים וחמש." |
| 3 | 5–8 s | A small arc 47 → 50. The label "+3" appears on the arc. The mark 50 appears. | "שלוש, ואנחנו בחמישים. עשרת שלמה." |
| 4 | 8–10.5 s | A large arc 50 → 80. The label "+30". | "קפיצה של שלושים, לשמונים." |
| 5 | 10.5–12.5 s | A small arc 80 → 85. The label "+5". The flag waves. | "ועוד חמש, לשמונים וחמש." |
| 6 | 12.5–15 s | The three labels +3, +30, +5 pulse together. The "?" in the bar pulses. | "כמה קפצנו בסך הכול? חבר את הקפיצות." / "כמה קפצנו בסך הכול? חברי את הקפיצות." |

The child types 38. Stage 4: the labels move together into "38". "שלוש ועוד שלושים ועוד
חמש: שלושים ושמונה."

Variant at L2: the animation shows only beat 3 (the jump to the whole ten). "עכשיו תורך:
קפוץ עד שמונים וחמש." / "עכשיו תורך: קפצי עד שמונים וחמש." The child types the answer.

### 5.4 `85 − ? = 47`: bar model, then counting up (type D)

The same as 5.3 with a different beat 1:

| Beat | Time | What moves | Narration |
|------|------|------------|-----------|
| 1 | 0–3.5 s | A long bar "85". Under it, a part "47" ("נשאר") and a part "?" (dashed, "הורדנו"). | "משמונים וחמש הורדנו משהו, ונשארו ארבעים ושבע." |
| 2–6 | 3.5–15 s | As 5.3, beats 2–6: jumps 47 → 50 → 80 → 85. | As 5.3. Beat 6: "כמה הורדנו? חבר את הקפיצות." / "כמה הורדנו? חברי את הקפיצות." |

### 5.5 `? − 38 = 47`: bar model, then addition (type E, start unknown)

| Beat | Time | What moves | Narration |
|------|------|------------|-----------|
| 1 | 0–3.5 s | A long dashed bar "?". Under it, a part "47" ("נשארו") and a part "38" ("הורדנו"). | "הורדנו שלושים ושמונה, ונשארו ארבעים ושבע." |
| 2 | 3.5–6.5 s | The two parts slide together and fill the long bar. The text "47 + 38" appears in the bar. | "בהתחלה היו שני החלקים יחד. נחבר אותם." |
| 3 | 6.5–9 s | The bar becomes a number line from 47. A large arc 47 → 77, label "+30". | "ארבעים ושבע, ועוד שלושים: שבעים ושבע." |
| 4 | 9–11.5 s | A small arc 77 → 80, label "+3". | "ועוד שלוש: שמונים. עשרת שלמה." |
| 5 | 11.5–14 s | A dashed arc from 80, label "+5". The end of the arc has a "?". | "נשאר עוד חמש. לאן נגיע?" |

The child types 85. After a correct answer, an optional check beat (2–3 s): "נבדוק: שמונים
וחמש פחות שלושים ושמונה, ארבעים ושבע. נכון!" This shows the inverse relation [IL-B].

Alternative for this type (try and check, as the Israeli program asks [IL-B]), for a child at
L1: "נסה מספר. אם תוריד ממנו שלושים ושמונה, יישאר ארבעים ושבע?" / "נסי מספר. אם תורידי ממנו
שלושים ושמונה, יישאר ארבעים ושבע?"

### 5.6 `456 + 167 = ?`: blocks with three columns (3-digit, two המרות)

Layout: three columns "מאות", "עשרות", "יחידות". A hundred is a flat square. The blocks of
the two numbers are already in the columns, to save time.

| Beat | Time | What moves | Narration |
|------|------|------------|-----------|
| 1 | 0–2.5 s | The columns appear with 5 flats, 11 sticks, and 13 cubes, in two colors (one for each number). | "נסדר מאות, עשרות ויחידות." |
| 2 | 2.5–5 s | The units column glows. | "שש ועוד שבע: שלוש־עשרה יחידות." |
| 3 | 5–8 s | Ten cubes join into a stick and slide to the tens column. 3 cubes stay. Digit "3". | "עשר יחידות הופכות לעשרת. נשארות שלוש." |
| 4 | 8–11 s | The tens column glows. It has 12 sticks. | "חמש ועוד שש ועוד אחת: שתים־עשרה עשרות." |
| 5 | 11–14 s | Ten sticks join into a flat and slide to the hundreds column. 2 sticks stay. Digit "2". | "עשר עשרות הופכות למאה. נשארות שתיים." |
| 6 | 14–16 s | The hundreds column glows. The animation stops. | "כמה מאות יש עכשיו? כתוב את התשובה." / "כמה מאות יש עכשיו? כתבי את התשובה." |

The child types 623. This hint is about 16 seconds. For a regrouping in one column only (for
example `347 + 125` or `364 + 152`), omit beat 3 or beat 5. At L2, show only beat 3 and let
the child do the tens and the hundreds.

Performance: at most 9 flats, 18 sticks, and 18 cubes. Draw them as simple rectangles
(section 6).

### 5.7 `302 − 184 = ?`: counting up (3-digit subtraction with a zero)

Blocks for this equation need two פריטות (a hundred to tens, then a ten to units). Counting up
is easier here [NBT].

| Beat | Time | What moves | Narration |
|------|------|------------|-----------|
| 1 | 0–3 s | A number line with two marks: 184 (left) and 302 (right, flag). | "כמה חסר ממאה שמונים וארבע עד שלוש מאות ושתיים?" |
| 2 | 3–5.5 s | Arc 184 → 190, label "+6". | "שש, למאה תשעים." |
| 3 | 5.5–7.5 s | Arc 190 → 200, label "+10". | "עשר, למאתיים." |
| 4 | 7.5–10 s | Large arc 200 → 300, label "+100". | "מאה, לשלוש מאות." |
| 5 | 10–12 s | Arc 300 → 302, label "+2". The flag waves. | "ועוד שתיים, לשלוש מאות ושתיים." |
| 6 | 12–15 s | The four labels pulse. | "חבר את הקפיצות: כמה קפצנו?" / "חברי את הקפיצות: כמה קפצנו?" |

The child types 118.

### 5.8 Nudge lines (stage 1), all types

| Use | Masculine | Feminine |
|-----|-----------|----------|
| Type A | "חבר קודם את היחידות. כמה זה שבע ועוד שמונה?" | "חברי קודם את היחידות. כמה זה שבע ועוד שמונה?" |
| Type B | "בדוק: יש מספיק יחידות כדי להוריד שמונה?" | "בדקי: יש מספיק יחידות כדי להוריד שמונה?" |
| Type C | "כמה צריך להוסיף לארבעים ושבע כדי להגיע לשמונים וחמש?" | (the same) |
| Type D | "כמה צריך להוריד משמונים וחמש כדי להגיע לארבעים ושבע?" | (the same) |
| Type E | "הורידו שלושים ושמונה ונשארו ארבעים ושבע. כמה היה בהתחלה?" | (the same) |
| Guided step, general | "עכשיו תורך. מה אתה חושב?" | "עכשיו תורך. מה את חושבת?" |
| Replay | "רוצה לראות שוב?" | (the same) |

### 5.9 `×` and `:`: equal jumps on the number line (types F to J)

The levels 6 to 11 add `×` and `:` (see `docs/pedagogy/arithmetic_progression.md`). The four
programs teach multiplication first as repeated addition, and division as the inverse of the
table. The hint uses the same open number line as types C to E, with equal jumps from 0. The
painter needs no new model.

| Type | Equation | Method | The child finds |
|------|----------|--------|-----------------|
| F | `4 × 6 = ?` | skip counting: 4 jumps of 6 from 0 | where the jumps end |
| G | `4 × ? = 24`, `? × 6 = 24` | count the jumps of the known factor to 24 | the number of jumps |
| H | `24 : 6 = ?` | count the jumps of 6 to 24 | the number of jumps |
| I | `24 : ? = 4` | the inverse: jumps of 4 to 24 (? × 4 = 24) | the number of jumps |
| J | `? : 6 = 4` | skip counting: 4 jumps of 6 | where the jumps end |

Rules:

- For type F, the jump is the factor that is easier to count by: 10, then 5, then 2. Else the
  jump is the larger factor, so there are fewer jumps (`23 × 4`: 4 jumps of 23).
- With 10 or more jumps, each 10 jumps come as one large jump first ("עשר קפיצות של 4: 40").
  Thus `92 : 4` shows 40, 40, then 3 jumps of 4. This is the "chunking" method of division.
- Skip counting (F, J) stops before the last jump. The last arc is dashed and ends at "?". The
  child says where it lands. Counting (G, H, I) shows all the jumps, then asks "כמה קפיצות
  קפצנו?". The voice reads each stop of the skip counting aloud ("שש. שתים־עשרה. שמונה־עשרה.").
- The short form (L2 to L0) shows the first jump only, then "עכשיו תורך".
- The families are `skipCount.F.2d`, `countJumps.H.2d`, and so on. The fading of section 4.3
  applies to them.
- Nudges (stage 1): F and J, "ארבע פעמים שש. ספרי בקפיצות של שש."; G, H, and I, "כמה פעמים שש
  נכנס בעשרים וארבע?".
- Targeted nudges: an addition for `×` (`4 × 6 → 10`) and a subtraction for `:` (`24 : 6 →
  18`).

Not done yet: an array model (rows of dots) for the small tables, the use of a known fact
("5 × 6 is 30, so 6 × 6 is 30 and 6 more"), and the column form of `×`.

---

## 6. Notes for the Flutter implementation

### 6.1 Structure

1. Make the hint a pure Dart "script" in `logic/` (next to `logic/hints.dart`). The input is
   the equation, the missing position, the values, and the hint level. The output is a list of
   beats. Each beat has: a model state (counts of flats, sticks, and cubes in each area, or
   the marks and arcs of the number line, or the bar parts), one movement, one voice line
   key with its numbers, and a flag "stop for the child".
2. Unit-test the scripts without Flutter. Examples: `47 + 38` gives a beat with המרה; `85 −
   38` gives a beat with פריטה; `302 − 184` selects counting up; the jumps of a count up
   always add up to the answer; the last beat never shows the answer.
3. Draw the beats with one `CustomPainter` for each model (`BlocksPainter`,
   `NumberLinePainter`, `BarPainter`). The painter only draws a state between two beats. It
   has no math.
4. Use Rive or Lottie only for decoration (the helper character). The model must come from
   code, because the numbers change in each equation.

### 6.2 Drawing

- Base-ten blocks: a cube is a rounded rectangle (`RRect`). A stick is a tall rectangle with 9
  thin lines. A flat is a square with a light 10×10 grid. Use `Paint` with solid colors. Do
  not use shadows, blur, gradients, or `saveLayer`.
- "Join" (המרה): animate 10 cubes to the positions of the segments of one stick, then replace
  them with one stick. "Break" (פריטה): the reverse. Use `Offset.lerp` and `Curves.easeInOut`.
- Number line: one line, short ticks only for the marks of the script, and arcs with
  `Path.quadraticBezierTo`. Animate the arc with `PathMetric.extractPath(0, length * t)`. The
  line is "open": the distances are not to scale, but a jump of 30 must look longer than a
  jump of 3 (for example, a length of `sqrt(jump)` scaled to the width).
- Bar model: two or three `RRect` with labels. A dashed outline for the unknown part.
- Labels: create the `TextPainter` objects one time for each beat, not in each frame.
- Fade with the alpha of the `Paint` color, not with an `Opacity` widget.

### 6.3 Performance on an entry-level tablet

- Put the hint canvas in a `RepaintBoundary`. Drive it with one `AnimationController` and
  `CustomPainter(repaint: controller)`.
- Keep the maximum at about 50 shapes and 10 labels on the screen.
- Use a beat time of 0.6–1.2 s for each movement. The voice gives the rest of the time.
- Test on the real tablet (project rule). Measure the frame time with the performance
  overlay in profile mode.

### 6.4 Voice and timing

- Speak each beat with `TtsScope.of(context).speak(text)`, and wait for the end of the speech
  (`flutter_tts` `awaitSpeakCompletion(true)`). Then start the next beat. A timer fallback (for
  example the number of words × 400 ms) protects against a voice that does not send the
  completion event.
- Start the movement and the voice at the same time (temporal contiguity [MAY]).
- Put each line in `ui/` and in the ARB files with the two gender forms (project rule). Use
  ICU placeholders for the numbers, and `hebrewNumberWords` for the spoken form.
- Test the voice on Carmit and on Google `he-IL` for the words "עשרת", "פריטה", "המרה",
  "יחידות", and the numbers with "־" (for example "חמש־עשרה"). Without vowel marks, a voice can
  read "עשרת" in a wrong form. If a word is wrong, use a respelling in the spoken string only
  (as the project does for the geresh).

### 6.5 Layout and direction

- The app shell is RTL. Put the math layer of the hint in `Directionality(textDirection:
  TextDirection.ltr)`. The equations, the number line, and the place-value columns read from
  left to right, as in Israeli math books (open question 7.7).
- Show the hint in a panel above or below the grid. Do not cover the equation that the hint
  explains.
- Give a "שוב" (replay) icon and a close icon. No text is necessary (no-reading mode, brief
  5.10).

---

## 7. Open questions for the user

1. Main method for type A (`47 + 38 = ?`): base-ten blocks (recommended, it prepares the
   vertical form) or the number line? Does the child's class use one of them more?
2. Words: the curriculum uses "יחידות" and "ישר המספרים". Teachers also use "אחדות" and "ציר
   המספרים". Which words does the child's school use?
3. Does the child already know the vertical form (במאונך)? If yes, should the L1 hint show the
   column form with the small 1 and the crossed digit?
4. Interaction in stage 3: is it enough that the child types the answer? Or must the child
   also act on the model (tap 10 cubes to make a ten, or drag the last jump)? Action is more
   active, but it adds work and touch targets.
5. Bottom-out (stage 4): is the answer permitted at all? After how many wrong tries? Must a
   hint change the stars or the score?
6. Compensation (`38 → 40 − 2`): add it as a third method for numbers that end in 8 or 9, or
   keep only blocks, number line, and bar model?
7. Direction: please confirm that the number line goes from left (small) to right (large), as
   in the child's math book.
8. Mode `always` (brief, 5.7): must the first equation of each round show the full animation
   as a worked example, or only the first equation of a new skill?
9. Maximum length: is 15 seconds acceptable, or must a hint have a hard limit of 10 seconds
   (with the 3-digit hints in two parts)?
10. Should the game show a one-time "pre-training" screen that teaches "עשרת", "יחידה", and
    "קפיצה" before the first hint?

---

## 8. Sources

Israeli curriculum and teacher material:

- [IL-B] Ministry of Education, grade-2 program, "פעולות במספרים טבעיים" (operations, with
  "הבהרות" and examples):
  https://meyda.education.gov.il/files/mazkirut_pedagogit/matematika/tochnyotlemud/B.Peulot.pdf
- [IL-K2] Ministry of Education, mathematics program grades 1–6, grade 2 (place value, "ישר
  המספרים", horizontal and vertical operations):
  https://meyda.education.gov.il/files/Tochniyot_Limudim/Math/Yesodi/kita2.pdf
- [IL-LP] National Center for Mathematics Teachers (University of Haifa), grade-2 lesson plan
  "חיסור מספר חד-ספרתי ממספר דו-ספרתי עם פריטה":
  https://ymath.haifa.ac.il/images/stories/part3/teachers/films/lesson_plan_afula_updated.pdf
- [CET] CET, teacher notes for the "טריו" addition and subtraction game (number triples,
  grades 1–2):
  https://itu-presentation.cet.ac.il/wp-content/uploads/2017/11/הנחיות-להוראת-המצגת-טריו-חיבור-וחיסור.pdf

Standards and math education:

- [NBT] Common Core Standards Writing Team, Progressions for the Common Core State Standards,
  K–5 Number and Operations in Base Ten (draft, 2011), grade 2 section:
  https://www.isbe.net/Documents/number-base-ten-k-5.pdf (later edition:
  https://achievethecore.org/file/1171)
- [FB] Fuson, K. C., and Beckmann, S. (2012–2013). Standard algorithms in the Common Core
  State Standards. NCSM Journal:
  https://www.sesp.northwestern.edu/docs/faculty/fuson-standard-algorithn.pdf
- [KBT] Klein, A. S., Beishuizen, M., and Treffers, A. (1998). The empty number line in Dutch
  second grades. JRME 29(4):
  https://nctm.org/Publications/journal-for-research-in-mathematics-education/1998/Vol29/Issue4/The-Empty-Number-Line-in-Dutch-Second-Grades_-Realistic-Versus-Gradual-Program-Design
- [EHF] Ebby, C. B., Hulbert, E. T., and Fletcher, N. (2019). What can we learn from correct
  answers? Teaching Children Mathematics:
  https://cadrek12.org/sites/default/files/Ebby%2C%20Hulbert%2C%20%26%20Fletcher%202019%20What%20Can%20We%20Learn%20from%20Correct%20Answers%20tcm2019-04-346a.pdf
- [ALB] Alberta Education, Open number line (instructional strategy):
  https://www.learnalberta.ca/content/ieptLibrary/documents/en/is/open_number_line.pdf
- [CGI] Idaho State Department of Education, Cognitively Guided Instruction problem types
  (after Carpenter et al., 1999):
  https://Sde.idaho.gov/academic/math/files/elementary-resources/Cognitively-Guided-Problem-Types.pdf
- [KAUR] Kaur, B. (2019). Paper on the Singapore model method (part-whole, comparison, and
  change models). ZDM Mathematics Education:
  https://link.springer.com/doi/10.1007/s11858-018-1000-y
- [NCTM] NCTM (2014), Principles to Actions, practice "Support productive struggle in learning
  mathematics" (summary by the Colorado Department of Education):
  https://www.cde.state.co.us/node/52543

Hints, worked examples, and multimedia:

- [EEF-KS2] Education Endowment Foundation (2017). Improving Mathematics in Key Stages 2 and 3:
  https://dera.ioe.ac.uk/30457/1/KS2_KS3_Maths_Guidance_2017.pdf
- [EEF-WE] EEF blog. Ways into maths: making the most of worked examples:
  https://educationendowmentfoundation.org.uk/news/blog-ways-into-maths-making-the-most-of-worked-examples
- [EEF-MOD] EEF blog. Integrating evidence into mathematics teaching: making sense through
  modelling:
  https://educationendowmentfoundation.org.uk/news/eef-blog-integrating-evidence-into-mathematics-teaching-making-sense-through-modelling
- [RAMS] Renkl, A., Atkinson, R. K., and others, on fading of worked examples (summary and
  references): https://faculty.engineering.asu.edu/mre/wp-content/uploads/sites/31/2020/02/Exp_Rev_LI06.pdf
- [G15] Große, C. S. (2015), forward and backward fading in mathematical modelling. I read
  this result only in a summary of the fading research (see [RAMS]); I did not read the paper.
- [RJ] Rittle-Johnson, B. (2006). Promoting transfer: effects of self-explanation and direct
  instruction. Child Development 77(1):
  https://cdn.vanderbilt.edu/vu-sub/wp-content/uploads/sites/280/2023/08/04183033/ATME_Rittle-Johnson_2006.pdf
- [MDRJ] McEldoon, K., Durkin, K., and Rittle-Johnson, B. (2012). British Journal of
  Educational Psychology:
  https://cdn.vanderbilt.edu/vu-sub/wp-content/uploads/sites/280/2023/08/02214316/ATME3b_McEldoonDurkinRittleJohnson_BJEP2012.pdf
- [WWM] Wood, D., Wood, H., and Middleton, D. (1978), contingent tutoring (summary):
  https://www.tlu.ee/~kpata/haridustehnoloogiaTLU/tutoring.pdf
- [SMIT] Smit, N., and others. What it takes to tutor: a preregistered direct replication:
  https://research-portal.uu.nl/en/publications/what-it-takes-to-tutora-preregistered-direct-replication-of-the-s/
- [AL16] Aleven, V., Roll, I., McLaren, B. M., and Koedinger, K. R. (2016). Help helps, but only
  so much: https://typeset.io/pdf/help-helps-but-only-so-much-research-on-help-seeking-with-3nwq0kjvus.pdf
- [AN26] An, Mehrvarz, Stamper, and McLaren (2026). Revisiting the hint button. LAK 2026:
  https://www.cs.cmu.edu/afs/cs.cmu.edu/Web/People/bmclaren/pubs/AnEtAl-RevisitingTheHintButton-LAK2026.pdf
- [SKS] Shih, B., Koedinger, K. R., and Scheines, R. (2008). A response time model for
  bottom-out hints as worked examples. EDM:
  https://www.cmu.edu/dietrich/philosophy/docs/scheines/Shih_Koedinger_Scheines_2008_EDM.pdf
- [MAY] Mayer, R. E. Research-based principles for designing multimedia instruction:
  https://www.unh.edu/teaching-learning-resource-hub/sites/default/files/media/2023-06/itow-research-based-principles-for-designing-multimedia-instruction-mayer.pdf
- [HKS] Hasler, B. S., Kersten, B., and Sweller, J. (2007). Learner control, cognitive load and
  instructional animation. Applied Cognitive Psychology:
  https://www.bohrium.com/paper-details/learner-control-cognitive-load-and-instructional-animation/811968481640579072-6485
- [CRA] An article on the CRA sequence, which cites the synthesis of Bouck, Satsangi, and
  Park (2018):
  https://pmc.ncbi.nlm.nih.gov/articles/PMC11660403/
- [FMSG] Fyfe, E. R., McNeil, N. M., Son, J. Y., and Goldstone, R. L. (2014). Concreteness
  fading in mathematics and science instruction: a systematic review. Educational Psychology
  Review: https://www.doi.org/10.1007/S10648-014-9249-3

Limits of this research:

- I read the Israeli program documents, the Haifa lesson plan, the NBT progression, and the
  Fuson and Beckmann paper in full text. For most of the other sources, I read abstracts and
  summaries. I did not check effect sizes.
- The CRA and bar-model evidence comes mostly from small studies.
- I found no study on hint animations for 7-year-old children in Hebrew. The design applies
  general findings to this age.
- I did not find the term "משפחת תרגילים" in an official Israeli source. The curriculum uses
  "פעולות הפוכות" and "קשר אחד בין שלושה מספרים".
