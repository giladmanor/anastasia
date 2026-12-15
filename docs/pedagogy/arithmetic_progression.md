# The order of arithmetic in grades 1 to 4

This note gives the research for the levels of cross math (brief, sections 4.3 and 7.2). It
compares four national primary programs: Israel, India, China, and Russia. Then it gives the
common order and the levels of the game.

The research was done in December 2026. The sources are at the end. A fact that we could not
confirm in an official text is marked "not confirmed".

## 1. The four programs

### 1.1 Israel (Ministry of Education, program of 2006 and the guidance of 2026)

- **Grade 1:** Numbers to 100. Addition and subtraction to 10, then to 20. Whole tens to 100.
  The 2026 guidance asks for a lot of time on the addition and subtraction facts.
- **Grade 2:** Numbers to 1,000. The addition table to 9 + 9 by heart. 2-digit ± 1-digit,
  first without המרה (carry), then with המרה. Then 2-digit ± 2-digit. The meaning of
  multiplication and division starts. The table to 6 × 6 for all students (10 × 10 for
  advanced students). The 2026 guidance gives the multiples of 2, 4, 5, and 10. Division has no
  remainder and stays inside the table.
- **Grade 3:** Numbers to 10,000. Column addition and subtraction, first without regrouping,
  then with it (one פריטה, then zeros in the first number). The full 10 × 10 table by heart.
  Multiplication by whole tens and hundreds, and by a 1-digit number. Division with a remainder
  starts (to 100, 1-digit divisor).
- **Grade 4:** Numbers to 1,000,000. Multiplication by a multi-digit number, long division.

### 1.2 India (NCERT books "Joyful Mathematics" and "Maths Mela"; Delhi syllabi 2026-27)

- **Class 1:** Numbers 1–9, 10–20, then 21–99. Addition and subtraction to 20, then 2-digit
  addition.
- **Class 2:** Numbers to 99, sums to 99. Multiplication as repeated addition, division as
  equal sharing. No formal tables yet.
- **Class 3:** Numbers to 999. 2-digit and 3-digit addition and subtraction, with and without
  regrouping. The tables of 2, 3, 4, 5, and 10. Division as sharing and as repeated
  subtraction.
- **Class 4:** Numbers to 1,000. 2-digit and 3-digit multiplication. The tables to 10 × 10.
- Not confirmed: NIPUN Bharat targets (numbers to 9,999 and tables 2–10 in Class 3) were seen
  in search results only. The NCERT site did not open (a certificate error).

### 1.3 China (义务教育数学课程标准, 2022)

- **Stage 1 (grades 1–2):** Numbers to 10,000. Students must calculate mentally and fluently
  "20以内数的加减法和表内乘除法": addition and subtraction to 20, and the multiplication and
  division of the table. Mental addition and subtraction to 100. Written 2-digit and 3-digit
  addition and subtraction.
- **Stage 2 (grades 3–4):** Numbers above 10,000. Multi-digit multiplication and division, to
  "two-digit times three-digit". Mixed operations with two or three steps.
- Not confirmed (the usual PEP textbook order): grade 1, 进位加法 and 退位减法 to 20, then
  addition and subtraction to 100; grade 2, the table 表内乘法 and 表内除法, then division with a
  remainder.

### 1.4 Russia (Federal work program ФРП НОО, 2023)

- **Grade 1:** Numbers to 20. Addition and subtraction to 20. The required results say "без
  перехода через десяток": crossing ten is not required yet.
- **Grade 2:** Numbers to 100. Addition and subtraction with and without crossing a ten.
  "Табличное умножение в пределах 50": the table cases of × and ÷.
- **Grade 3:** Numbers to 1,000. The table and the "non-table" × and ÷ to 100, mentally. Written
  addition and subtraction to 1,000. × and ÷ by a 1-digit number. Division with a remainder to
  100.
- **Grade 4:** Numbers to 1,000,000. Written × and ÷ by a 1-digit or 2-digit number.
- Not confirmed: the Moro textbook teaches the addition through ten ("табличное сложение") at
  the end of grade 1.

## 2. Comparison

| | Israel | India | China | Russia |
|---|---|---|---|---|
| Grade 1: + and − | to 20; whole tens to 100 | to 20, then 2-digit | to 20, fluent (stage 1) | to 20, no crossing ten |
| Grade 2: + and − | 2-digit ± 1-digit, then 2-digit ± 2-digit; no carry, then carry | to 99 | to 100 mental; 2- and 3-digit | to 100, with carry |
| The × table starts | grade 2 (2, 4, 5, 10; to 6 × 6) | class 2 as repeated addition; class 3 tables 2, 3, 4, 5, 10 | stage 1 (grades 1–2) | grade 2 (to 50) |
| The full 10 × 10 table | end of grade 3 | class 4 | end of grade 2 | grade 3 |
| ÷ with no remainder | grade 2, in the table | class 2–3, sharing | stage 1 | grade 2 |
| ÷ with a remainder | grade 3 (to 100) | not found | grade 2 (not confirmed) | grade 3 (to 100) |
| + and − to 1,000 | grade 3 (columns) | class 3 | stage 1 (written) | grade 3 |
| × beyond the table | grade 3 (tens; × 1-digit) | class 4 | stage 2 | grade 3 (× 1-digit) |

The programs disagree on the speed. China is the fastest (the full table in grades 1–2). India
is the slowest (the full table in class 4). Russia stays at 20 in grade 1. No program permits a
negative result in primary school. This rule is implicit in each program.

## 3. The common order

1. Addition and subtraction to 10, then to 20. First without crossing ten, then through ten.
2. Whole tens, then 2-digit ± 1-digit, then 2-digit ± 2-digit. In each step, the work without a
   carry or a borrow comes before the work with it.
3. Multiplication as repeated addition. The tables of 2, 5, and 10 first (then 3 and 4), then
   the full 10 × 10 table.
4. Division as the inverse of the known table, with no remainder.
5. Addition and subtraction to 1,000, with carry and borrow.
6. Multiplication and division by whole tens, then a 2-digit number by a 1-digit number.
7. Later (not in the game): division with a remainder, × by a 2-digit number, long division.

## 4. The levels of cross math

The levels follow the common order. The data is in `curriculum/levels/` and
`curriculum/skills/`. The rules of each equation:

- No negative numbers. Each number of a cell is from 0 to 999.
- The results of `:` are whole numbers only. There is no division by 0 (the divisor is 2 or
  more).
- For `×` with a table (`factors`), one of the two factors is in the list. For `:` with a table,
  the divisor is in the list.
- A level also has the skills of the earlier levels with a smaller weight. Thus one grid mixes
  the operations, and the crossword can share the numbers.

| Step | Level | Grade | Operations | Numbers | Rule |
|---|---|---|---|---|---|
| 0 | `level_00` + and − to 10 | 1 | + − | 0–10 | — |
| 1 | `level_01` to 20, no crossing ten | 1 | + − | 0–20 | no carry, no borrow (13 + 4, 17 − 5) |
| 2 | `level_02` to 20, through ten | 1 | + − | 0–20 | carry or borrow required (8 + 5, 13 − 7) |
| 3 | `level_03` tens and units to 100 | 1–2 | + − | 0–100 | whole tens (30 + 40); 2-digit ± 1-digit, no carry |
| 4 | `level_04` 2-digit, first carry | 2 | + − | 0–100 | 2-digit ± 1-digit with carry; 2-digit ± 2-digit, no carry |
| 5 | `level_05` to 100 with carry and borrow | 2 | + − | 0–100 | 2-digit ± 2-digit with carry or borrow |
| 6 | `level_06` × by 2, 5, 10 | 2 | + − × | 0–100 | one factor is 2, 5, or 10 |
| 7 | `level_07` table to 5, ÷ by 2, 5, 10 | 2 | + − × : | 0–100 | one factor is 2–5; the divisor is 2, 5, or 10 |
| 8 | `level_08` the full table and ÷ | 2–3 | + − × : | 0–100 | factors 2–10; quotient 2–10, no remainder |
| 9 | `level_09` + and − to 1,000 | 3 | + − × | 0–999 | 3-digit ± 2- and 3-digit; some table × |
| 10 | `level_10` × and : with whole tens | 3 | + − × : | 0–999 | 30 × 4 = 120, 120 : 4 = 30 |
| 11 | `level_11` 2-digit × and : 1-digit | 3–4 | + − × : | 0–999 | 23 × 4 = 92, 92 : 4 = 23 (no remainder) |

The levels of the old curriculum (progress format 4) map to the new levels with the field
`legacy_ids` of a level file: old levels 0 to 3 (2-digit, no carry) to `level_04`, old level 4
(carry and borrow) to `level_05`, and old levels 5 and 6 (3-digit) to `level_09`.

The adaptation research for the smooth position is in the brief, section 7.2. The rule is an
Elo-type rule, as in the Math Garden (Klinkenberg, Straatemeier, and van der Maas, 2011,
"Computer adaptive practice of Maths ability using a new item response model for on the fly
ability and difficulty estimation", Computers & Education 57(2)).

## 5. Sources

Opened and read:

- Israel, grade 2: https://meyda.education.gov.il/files/Tochniyot_Limudim/Math/Yesodi/kita2.pdf
- Israel, grade 3: https://meyda.education.gov.il/files/mazkirut_pedagogit/matematika/tochnyotlemud/kita3.pdf
- Israel, grade 4: https://meyda.education.gov.il/files/Tochniyot_Limudim/Math/Yesodi/kita4.pdf
- Israel, guidance of 2026 (grades 1–6): https://meyda.education.gov.il/files/Mazkirut_Pedagogit/math/primary-school/math2025/march2026.pdf
- Israel, grade 1 plan: https://meyda.education.gov.il/files/Merkaz/Mathematics/prisot/matha.pdf
- China, the notice of the Ministry of Education: http://www.moe.gov.cn/srcsite/A26/s8001/202204/t20220420_619921.html
- China, the math standard (PDF, pages 18–22): http://www.moe.gov.cn/srcsite/A26/s8001/202204/W020220510531636118932.pdf
- Russia, ФРП НОО mathematics, a school copy: https://school16-omsk.gosuslugi.ru/netcat_files/32/315/Matematika_1_4_klassy.pdf
- India, Delhi syllabi aligned with NCERT, classes 1 to 4:
  - https://edustud.nic.in/edu/Syllabus_2026_27/1/1_math_english_2026_27.pdf
  - https://edustud.nic.in/edu/Syllabus_2026_27/2/2_math_english_2026_27.pdf
  - https://edustud.nic.in/edu/Syllabus_2026_27/3/3_math_english_2026_27.pdf
  - https://edustud.nic.in/edu/Syllabus_2026_27/4/4_math_english_2026_27.pdf

Seen in search results only (not opened):

- NCERT learning outcomes: https://www.ncert.nic.in/cncl/resources/pdf/leaning_outcomes/los_english.pdf
- NCERT foundational stage: https://ncert.nic.in/pdf/publication/otherpublications/Learning_Outcome_for_the_Foundational_Stage.pdf
- CBSE numeracy compendium, grade 3: https://cbseacademic.nic.in/fln/pdf/Numeracy%20Compendium-Grade-3.pdf
