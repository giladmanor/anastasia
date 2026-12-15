# Anastasia — project brief

Status: draft 6. Date: 2026-12-12. Drafts 2 to 5 add the answers of the user to the open
questions of the earlier drafts. Draft 6 adds game 2, the music lab (section 13.2), and permits MIT
for third-party assets (section 9.6).

This brief describes the plan for the project. It gives the decisions and the recommendations.
There are no open questions for v1 (see section 16).

## 1. Goals and audience

Anastasia is the project name and the code name. It is a set of small educational games for kids.
The app name that the user sees is "Home School" (English, the same text on all platforms). The
games run on macOS and on an Android tablet. The first game is "cross math": a crossword puzzle made of math
expressions.

Goals:

1. Teach and practise school skills in a short, fun game loop (5–10 minutes).
2. Speak Hebrew first. A Hebrew voice reads each instruction aloud.
3. Let a child play without reading. A child of 6–9 years must be able to play alone.
4. Address each child with the correct grammatical gender, in speech and in text.
5. Keep the curriculum in data files, so that we can add or change skills without code changes.
6. Adapt the level to the child. An optional LLM tutor helps with this decision.
7. Share one core (shell, voice, audio, themes, settings, progress) between all games.

Audience:

- Primary: children in grades 1–3 (about 6–9 years old) in Israel. Hebrew is their language.
- Secondary: the parent. The parent sets up the profiles and the settings, and looks at the
  progress.

Distribution: personal use (side-load on the family devices). The source code is in a public
open-source repository. Licenses: MIT for the code, CC-BY 4.0 for our own art and text.

## 2. Platforms and tech stack

### 2.1 Decision: Flutter

The user accepted Flutter (Dart). The reasons, from draft 1:

1. Flutter has a stable target for macOS and for Android from one codebase.
2. The RTL support of Flutter is very good (`Directionality`, `flutter_localizations`, ARB files).
3. The `flutter_tts` plugin gives one API for Carmit on macOS and for Google `he-IL` on Android.
4. Rive, Lottie, and Flame give enough animation for small games.
5. Hot reload and widget tests make the development fast.

Godot, Kotlin Multiplatform with Compose, and a web app in Tauri and Capacitor were the other
options. Draft 1 compared them. We do not use them.

### 2.2 Target devices

| Device | Facts | Effect on the design |
|--------|-------|----------------------|
| Mac (the family computer) | macOS, mouse and keyboard, large screen. No Apple Developer account yet. | Support the keyboard for the number pad. Window can resize. Run unsigned or ad-hoc-signed builds locally. Signing and notarization come later. |
| Samsung Galaxy Tab A9+ (SM-X210, 11 inch, Wi-Fi) | 1920 × 1200 screen (about 1280 × 800 dp). Entry-level Snapdragon 695 CPU, 8 GB RAM, Android 16 (confirmed by the user). | See the list below. |

Android build settings:

- `compileSdk` and `targetSdk`: 36 (Android 16).
- `minSdk`: 26 (Android 8.0). This is a reasonable minimum for `flutter_tts` and
  `flutter_secure_storage`. We test only on Android 16.

Rules for the tablet:

- Design for landscape first, at 1280 × 800 dp. Also support portrait.
- Keep the animation light. Use Rive or Lottie with vector art, and a small number of
  particles. Do not use full-screen shaders or video backgrounds.
- Target 60 frames per second. Test on the real tablet in each milestone, not only on the Mac.
- Keep the images at the size that the screen needs. Keep the app under about 60 MB.
- Samsung TTS has no Hebrew voice. The app needs the Google TTS engine (see 3.3).

## 3. Voice (TTS)

### 3.1 Decision: system voices at run time

The app uses the voice of the operating system at run time. The app does not contain voice
recordings and does not contain a voice model.

| Platform | Engine | Voice |
|----------|--------|-------|
| macOS | `AVSpeechSynthesizer` through `flutter_tts` (the same engine as the `say` command) | Carmit (`he-IL`) |
| Android | `TextToSpeech` through `flutter_tts`, engine `com.google.android.tts` | Google Hebrew voice (`he-IL`) |

The user asked for "a TTS model as part of the app". Carmit is not a model file that the app can
contain. Carmit is a system voice of macOS. The app asks the operating system to speak, and the
operating system uses its installed voice. Because the app contains no Apple voice data and no
recordings, there is no problem with the redistribution of an Apple voice.

The voice on Android is different from Carmit. The user accepted this.

### 3.2 Reference files

The folder `reference/hebrew_tts/` contains reference code and notes for Hebrew speech. The files
come from an earlier project by the same author. `reference/hebrew_tts/README.md` describes each
file.

| Fact | Value | Reference |
|------|-------|-----------|
| macOS engine | `say -v Carmit -r 180 "<text>"` | `reference/hebrew_tts/macos/macos_say.py` |
| Text fix | Replace an ASCII apostrophe after a Hebrew letter with the geresh U+05F3. Else Carmit reads the bytes aloud. | `for_speech()` in `macos_say.py`, `android/SpeechText.kt` |
| Carmit files | A system asset of macOS, not a file of the app. The compact voice is about 6.2 MB. | `reference/hebrew_tts/NOTES.md` |
| Missing Carmit | The user adds the voice in System Settings → Accessibility → Spoken Content. | `NOTES.md` |
| Android engine | `TextToSpeech` with locale `he-IL` and the Google engine. Samsung TTS has no Hebrew voice. Select the Google engine when it is installed. | `android/Speaker.kt`, `android/VoiceSettings.kt`, `NOTES.md` |
| Missing Hebrew on Android | Open the voice installer (`ACTION_INSTALL_TTS_DATA`). | `android/TtsSettingsIntents.kt` |
| Engine query | Android 11 and later need the `TTS_SERVICE` query in the manifest. | `android/AndroidManifest-tts-queries.xml` |

### 3.3 First-run voice check

The app checks the voice at the first start, and again from the settings screen.

On Android:

1. Get the list of TTS engines. Look for `com.google.android.tts`.
2. If the engine is missing, show a parent screen with a button to the Play Store page of
   "Speech Services by Google".
3. Select the Google engine for the app. Do not depend on the default engine of the system.
4. Check that `he-IL` is available. If the voice data is missing, open the system screen that
   installs it (`ACTION_INSTALL_TTS_DATA`).
5. Speak a test sentence. Ask the parent to confirm that they heard it.

On macOS:

1. Get the list of voices. Look for Carmit (`he-IL`).
2. If Carmit is missing, show the steps: System Settings → Accessibility → Spoken Content →
   System Voice → Manage Voices → Hebrew → Carmit.
3. Speak a test sentence.

If no Hebrew voice is available, the game still works. It shows the text and a "no voice" icon.

### 3.4 Text rules for speech

- Apply the geresh fix (`reference/hebrew_tts/`) to each text before the app speaks it.
- Do not give digits to the TTS engine. A small Dart function `hebrewNumberWords(n, gender)`
  changes a number to Hebrew words. Abstract numbers in math use the feminine form ("שלוש ועוד
  ארבע"). A number with a noun agrees with the noun ("שלושה תפוחים").
- Test each engine for the reading of numbers and of math words. Keep a list of problem words and
  their fixes in a data file.
- Speak a math expression from left to right, in the order that the child sees it.

### 3.5 Later option: a voice model in the app

A later version can use an open Hebrew voice model, for example Piper with phonikud through
sherpa-onnx. This gives the same voice on both platforms. The model can run in the app or on the home
hub (section 12). Check the license of the model and the app size before this work. It is not
part of v1.

## 4. Curriculum as data

### 4.1 First content

The content is the arithmetic of grades 1 to 4: addition and subtraction from "within 10" to
3-digit numbers, then multiplication and division to "2-digit by 1-digit". The order of the
levels comes from a comparison of the primary programs of Israel, India, China, and Russia
(`docs/pedagogy/arithmetic_progression.md`).

### 4.2 Skill definitions

A skill is a data file (YAML in the repository, compiled to JSON at build time). The game code
reads the skill and generates questions from it. To add or change a skill, edit the data file.

```yaml
# curriculum/skills/add_2d_carry.yaml (example)
id: add_2d_carry
name_he: "חיבור דו-ספרתי עם המרה"
operation: add            # add | sub
operands:
  digits: [2, 2]          # digits of each operand
  min: 10
  max: 99
result:
  min: 20
  max: 198
carry: required           # none | allowed | required  (borrow for sub)
grades: [2, 3]
prerequisites: [add_2d_no_carry]
difficulty: 3             # 1..5
```

A skill can also give each operand range with `first` and `second` (`{min, max}`, and an
optional `step`, for example 10 for the whole tens). The operations are `add`, `sub`, `mul`, and
`div`. `mul` and `div` have no carry rule. They can give a table, `factors`: for `mul`, one of
the two factors is in the list; for `div`, the divisor is in the list. The rules of each skill
are fixed: no negative numbers, whole-number results only, and no division by 0 (the parser
refuses a divisor range with 0).

```yaml
# curriculum/skills/div_2_5_10.yaml
id: div_2_5_10
operation: div
operands:
  first: {min: 4, max: 100}    # the dividend
  second: {min: 2, max: 10}    # the divisor
result: {min: 2, max: 10}      # the quotient
factors: [2, 5, 10]            # the divisor is from this list
```

The skills of `curriculum/skills/` (see `docs/pedagogy/arithmetic_progression.md`, section 4)
cover: + and − to 10 and to 20 (without and through ten), whole tens, 2-digit ± 1-digit,
2-digit ± 2-digit (with and without carry or borrow), 3-digit ± 2-digit and 3-digit, × by 2, 5,
and 10, the table to 5, the full table, : as the inverse of the table, × and : of whole tens,
and 2-digit × and : 1-digit. The first skill set of M3 was this (the files stay, and old
progress can show their names):

| Skill id | Content | Difficulty |
|----------|---------|------------|
| `add_2d_small` | 2-digit + 2-digit, operands 10–49, no carry (level 0) | 1 |
| `sub_2d_small` | 2-digit − 2-digit, operands 10–59, result 10–49, no borrow (level 0) | 1 |
| `add_2d_no_carry` | 2-digit + 2-digit, no carry | 1 |
| `sub_2d_no_borrow` | 2-digit − 2-digit, no borrow | 1 |
| `add_2d_carry` | 2-digit + 2-digit, with carry | 2 |
| `sub_2d_borrow` | 2-digit − 2-digit, with borrow | 2 |
| `add_3d_2d` | 3-digit + 2-digit | 3 |
| `sub_3d_2d` | 3-digit − 2-digit | 3 |
| `add_3d_3d` | 3-digit + 3-digit, result to 999 | 4 |
| `sub_3d_3d` | 3-digit − 3-digit, result 0 or more | 4 |

### 4.3 Levels

A level is a data file that lists skills with weights and limits. A profile has a grade. The grade
selects a default level. The parent can change the level (in the progress view of the settings) and turn single
skills on or off (later). The
adaptation (section 7) moves the child between difficulty steps inside the allowed skills.

A new profile starts at the simplest level, `level_00` (step 0): 10 equations, + and − to 10,
and a first equation that the game shows at the start. Levels 1 to 11 follow (see
`curriculum/levels/` and the table in `docs/pedagogy/arithmetic_progression.md`, section 4).
The steps are 0, 1, 2, ... with no gap, because the position of the child counts them (section
7.2). A level can give `legacy_ids`: the level IDs of the old curriculum (progress format 4)
that map to it.

## 5. Game 1 — cross math

### 5.1 The puzzle

Cross math is a crossword of equations. Each equation has the form `a op b = c`. An across
equation goes from left to right. A down equation goes from top to bottom. Two equations share a
number where they cross. All the equations make one connected structure. Some numbers are blank.
The child fills each blank cell with the correct number.

Example (a small part of a grid; the real grid has 10 to 15 equations):

```
 25  +  13  =  38
  +             −
 14             26
  =             =
 39  −  27  =  12
```

- One grid has 10 to 15 equations (the level gives the limits).
- Each cell holds a whole number (one, two, or three digits). A cell is not a single digit.
- The signs and the "=" cells are fixed. Only number cells can be blank.
- The operations are `+`, `−`, `×`, and `:` (the division sign of the Israeli schoolbooks).
  The levels 0 to 5 have `+` and `−` only. `×` comes at level 6, `:` at level 7.
- No negative numbers. All values are from 0 to 999. A division has a whole-number result and
  a divisor of 2 or more.
- One grid mixes the operations of its levels (at least two operations).
- One grid can mix equations of two or three levels (section 7.2).

### 5.2 Grid generation

1. Make a new crossword layout with the number of equations of the level. Start with one across
   equation. Then add, again and again, an equation that crosses a number of an earlier equation
   at a right angle. The layout rules:
   - Two numbers that are next to each other must be in the same equation. Thus the child
     cannot read a false equation, and two equations do not touch end to end.
   - Each equation shares at most two of its three cells.
   - The layout fits in 8 rows × 10 columns of numbers (the tablet screen in landscape).
2. Fill the full solution. Each equation samples its level from the level mix (section 7.2).
   Then the generator selects a skill of that level (by weight) and values that obey the skill
   (ranges, carry or borrow, the table of `×` and `:`, no negative numbers, whole-number
   results). If no skill of the sampled level fits, a skill of a different level of the mix can
   fill the equation. A search goes back if an equation has no valid value. Equations with a
   zero or two equal numbers come last. Each equation keeps its level ID: the answer counts
   for that level.
   - No equation comes two times in one grid. The same numbers with the same operation are the
     same equation. An addition with the operands in the other order is also the same equation:
     `25 + 34 = 59` and `34 + 25 = 59`. The same applies to a multiplication: `3 × 4 = 12` and
     `4 × 3 = 12`. A division keeps its order: `12 : 4 = 3` and `12 : 3 = 4` are two
     equations. Equations of the same fact family with a different operation are permitted:
     `25 + 34 = 59` and `59 − 34 = 25`, `3 × 4 = 12` and `12 : 4 = 3`. The search refuses the values
     that repeat an earlier equation, and goes back if necessary.
3. Remove as many numbers as possible. Try to blank each number cell, in a random order. Keep a
   blank only if the solver still fills all the blanks. The solver fills, again and again, each
   equation that has only one blank. Thus the child can always solve the grid step by step,
   without a guess, and the grid has exactly one solution. Repeat until a pass removes nothing.
4. If a layout or a fill fails, try a new layout.
5. Keep the generator deterministic with a seed. A test can then repeat each puzzle.

Each blank needs its own equation, so a grid has at most one blank for each equation. The
maximal removal gives this number in almost all grids: 10 to 15 blanks and about 12 to 15 given
numbers. Unit tests check that each grid has one solution, that the removal is maximal, that
the layout obeys the rules, that each equation obeys its skill, and that no equation comes two
times.

### 5.3 Difficulty controls

| Control | Easy | Hard |
|---------|------|------|
| Number of equations | 10–11 | 13–15 |
| Number size | to 10 | 3-digit |
| Carry or borrow | None | Required |
| Operations | `+` and `−` | `+`, `−`, `×`, and `:` |
| Level mix | the level of the position | more equations of the next level |
| Hints | Always shown (a first equation at the start) | On request |

The blanks are always the maximal set (see 5.2).

### 5.4 Input

- The child taps a blank cell. A large number pad is on the side of the board. The pad has
  0–9, delete, and "OK".
- The cell shows the number while the child types it. The maximum length is 3 digits.
- The app accepts the number at once when it is correct. The child does not need "OK".
- When the number has as many digits as the correct number (or 3 digits) and is wrong, the app
  gives the gentle wrong response at once. "OK" and Enter can also submit a shorter number.
- After a correct number, the app selects the next cell only if a crossing equation now has one
  blank. If not, the child selects a cell.
- On macOS, the keyboard works also: digits, Backspace, Enter, and the arrow keys.
- Each check gives a response at once (see 5.8).

### 5.4.1 Full screen

- The game uses the full screen. The board scales to all the space next to the number pad.
- macOS: the window opens with the size of the visible screen area. Real full screen is
  available (Control-Command-F).
- Android: landscape, immersive full screen (the system bars are hidden).

### 5.5 RTL rule for the grid

- The app layout is RTL (menus, buttons, text).
- The grid and each expression are LTR, as in Hebrew schoolbooks: `25 + 13 = 38`.
- One widget, `MathExpression`, shows all expressions with a forced LTR direction.
- Use the minus sign U+2212. Test each sign on screen, because the bidi algorithm can mirror or
  move signs in RTL text.

### 5.6 Voice

- A tap on a sign or on the "=" of an equation reads the equation, from left to right (across)
  or from top to bottom (down). A blank cell is read as "כמה". Example: "עשרים וחמש ועוד כמה
  שווה שלושים ושמונה?"
- A long press on a cell reads its number.
- The voice reads each instruction, the feedback, and the hints.

### 5.7 Hints

A hint teaches the method on the real numbers of the equation. The research and the design are
in `docs/pedagogy/hints.md`. A hint comes in stages. Each stage gives more help:

1. Highlight an equation that has only one blank. "נתחיל מהשורה הזאת."
2. A spoken nudge: the voice reads the equation and gives one short question (for example
   "בדקי: יש מספיק יחידות כדי להוריד 8?").
3. A model animation on the real numbers, with voice. The animation stops before the last
   step.
4. The guided last step: the child does the last step and types the answer.
5. After 2 more wrong tries, the model shows the answer. The child types it.

Rules:

- The method depends on the type of the equation: base-ten blocks for `a + b = ?` and
  `a − b = ?`; a count-up on the number line for numbers near a whole ten or a small
  difference; a bar model and a count-up for `a + ? = c` and `a − ? = c`; a bar model and an
  addition for `? − b = c`. The hints support numbers with 3 digits.
- `×` and `:` use equal jumps on the number line from 0 (hints.md, section 5.9): skip counting
  for `a × b = ?` and `? : b = c`, and a count of the jumps for a missing factor, `a : b = ?`,
  and `a : ? = c`. Ten jumps or more come as large jumps of 10 first.
- The next stage comes only after one more try or a wait of 5 seconds. Before that, the hint
  button shows the current stage again.
- A known error (for example 75 for 47 + 38, or 53 for 85 − 38) gets a targeted nudge.
- The hints fade for each child and each method and type: L3 (the full model) to L0 (no
  automatic hint). Three correct answers in a row without a hint go down one level. The column
  form comes only at L1 and L0.
- The panel of the model does not cover the equation. It has a close button and a replay
  button. It respects the "reduce motion" setting of the system.
- The first hint comes after a short intro of three words: "יחידה", "עשרת", and "קפיצה".
- An answer after a hint gets a star. An equation with a shown answer gets more weight in the
  next grid.

The game records the hints that the child used. The adaptation uses this data.

### 5.8 Feedback and rewards

Each action of the child gets a motivating response: an animation, a sound, and often a voice
line. A wrong answer gets a gentle, encouraging response. A response is never negative. There is
no "buzzer", no red X, no lost points, and no sad character.

| Event | Animation | Sound | Voice (examples, feminine form) |
|-------|-----------|-------|----------------------------------|
| Tap a blank cell | The cell glows and grows a little. | Soft tap | — |
| Correct cell | The number jumps in. Small sparkles from the theme. A chubby felt star pops out of the cell and flies on a curve to the star counter in the top bar. The counter bumps and goes up by 1 when the star arrives (about 1 second; more stars can fly at the same time). With "reduce motion", no flight: the counter goes up at once with a small bump. | Bright chime | A random compliment: "מעולה!", "נהדר!", "כל הכבוד!", "אלופה!", "גאונה!", "את תותחית!" (not every time, to keep it fresh) |
| Wrong cell | The cell wobbles gently. The number fades out. The character nods with a smile. | Soft "boop" | "כמעט! בואי ננסה שוב." |
| Second wrong try on the same cell | The game offers a hint (see 5.7). | Soft "boop" | "רוצה רמז? הנה עזרה קטנה." |
| Hint used | The equation glows. The model panel opens next to it and plays the animation. | Magic sound | "נתחיל מהיחידות: 7 ועוד 8." |
| Cell correct after a hint | The same as a correct cell, also a flying star, plus a small star in the cell. | Chime | "הצלחת! כל הכבוד על ההתמדה." |
| Equation complete | The full equation lights up, and a wave of color goes along it. | Short melody | A random compliment from the same list (each time): "מצוין!", "וואו!", "בדיוק!" |
| Streak (3, 5, 10 correct cells in a row) | A theme character flies across the screen. Bigger effect for a longer streak. | Rising notes | "שלוש ברצף! את אלופה!" |
| Grid complete | Full-screen celebration from the theme. (The stars came one for each correct cell.) | Fanfare | "פתרת את כל התשבץ! איזה יופי!" |
| New sticker or decoration | The sticker flies into the album. | Sparkle | "קיבלת מדבקה חדשה!" |
| Break suggested | The character yawns and stretches (now the felt star, see 7.4). | Calm melody (M6) | "עבדת יפה. בואי ננוח קצת." |
| Wait for the tutor (after a grid, up to 30 seconds) | The character dances. | The "waiting" song of the theme | — |
| Tutor message | The character speaks with a speech bubble. | — | Text from the tutor (see 8.7) |

Rules:

- Keep each effect short (under about 1.5 seconds) so that the game does not slow down.
- Vary the voice lines. Do not repeat the same praise two times in a row.
- The compliments for a correct cell and for a complete equation come from one list of about 18
  short lines (`FeedbackLines.compliments`). The game selects one at random. The same compliment
  never comes two times in a row.
- Praise the effort and the strategy, not only the result.
- The child gets one star for each correct cell. The star count of each profile stays on the
  device (section 7.5). It shows in the top bar of the game and in a felt chip on the home screen.
- The child spends stars in the star store (section 5.12). Later, stars also open stickers and
  new decorations of the theme.
- No timers by default. No streaks that punish a day without play. A streak ends quietly.

### 5.9 Hebrew text with gender

The profile has a gender. Each text for the child has a masculine form and a feminine form. We
use the ICU `select` form in the ARB files of Flutter:

```json
"tryAgain": "{gender, select, male{כמעט! נסה שוב.} female{כמעט! נסי שוב.} other{כמעט! נסו שוב.}}",
"wellDone": "{gender, select, male{כל הכבוד! פתרת את התשבץ.} female{כל הכבוד! פתרת את התשבץ.} other{כל הכבוד! פתרתם את התשבץ.}}",
"chooseCell": "{gender, select, male{בחר משבצת ריקה.} female{בחרי משבצת ריקה.} other{בחרו משבצת ריקה.}}"
```

Rules:

- Each string for the child has a `male` and a `female` form. The profile gender is only
  `male` or `female`. ICU requires an `other` case. Use the plural form there as a technical
  fallback only.
- A test fails if a string for the child does not have the two forms.
- The text on the screen and the spoken text come from the same string.

More example prompts:

| Use | Masculine | Feminine |
|-----|-----------|----------|
| Start | "שלום! בוא נפתור תשבץ מספרים." | "שלום! בואי נפתור תשבץ מספרים." |
| Instruction | "מלא את המספרים החסרים." | "מלאי את המספרים החסרים." |
| Correct | "מצוין! צדקת." | "מצוינת! צדקת." |
| Hint | "נסה לחבר קודם את העשרות." | "נסי לחבר קודם את העשרות." |
| Break | "עבדת יפה. הגיע הזמן להפסקה קטנה." | "עבדת יפה. הגיע הזמן להפסקה קטנה." |

### 5.10 No-reading mode

This mode is on by default for grades 1–2.

- The voice reads each instruction and each equation.
- Navigation uses icons only. No screen needs text to continue.
- A long press on any element reads it aloud.

### 5.11 Settings

The settings button on the home screen opens the settings screen directly. There is no parent gate
for now: the first gate ("hold the two circles for 3 seconds") did not work well on a Mac, so the
app removed it. A parent gate (for example, a math question for adults) is a later option.

Settings:

- Child profiles (see 6).
- The level and the skills of each profile.
- Hints, no-reading mode.
- Volume of the voice, the music, and the sound effects. Voice speed.
- The soft time limit (see 7.4).
- The tutor: on or off for the full app, the pairing with the hub (see 8 and 12).
- The voice check (see 3.3).
- The progress screen, and a reset of the progress.

What the settings screen has now (M5):

- The profile list, the voice check, and the "test voice" button.
- The voice (for the device, in the shared preferences, key `voice_settings`, versioned JSON):
  the volume (20% to 100%; the voice never goes silent, because a child who cannot read needs
  it) and the speed (slow, normal, fast: 0.8, 1.0, and 1.2 times the normal rate of the
  platform). `VoiceSettingsController` (`lib/core/settings/voice_settings.dart`) gives the
  values to `TtsService.setVoiceStyle`.
- The play time of the active profile (7.4): the session length, the play time of the current
  session, and a button that starts the play time again.
- The progress view of the active profile, with a level choice (4.3). A new level starts the
  window and the grid count again, as a move of the rules does. The app sends `level_change`
  with the source `parent`.
- The developer section (the UI debug labels).

Not built yet: the skills on or off for each profile, the hint setting, and the no-reading
mode (they change the rules of the game), the volume of the music and the sound effects (M6,
there is no theme audio yet), the theme of a profile (M6), and the tutor (M8).

### 5.12 Star store

The child spends stars in the star store ("חנות הכוכבים"). A tap on the star counter of the game
(also the star chip of a music lab task) or on the star chip of the home screen opens the store.

- The catalog is data: YAML files in `store/items/`. The app finds each file through the asset
  manifest, as for the curriculum. A new item or a new file needs no code change. Each item has:
  `id`, `type` (`character` now; `background` and `sticker` later), `name` (Hebrew), `image` (an
  asset path), `price` (stars), and `order` (the place in the store).
  `StoreCatalog.parse` (`lib/core/store/store_catalog.dart`) gives all the data errors in one
  exception.
- The first items are 7 characters (section 9.7). The prices go up by 3 stars for each group of 3
  items: 17, 17, 17, 20, 20, 20, 23. The order goes from the simplest and cutest character to the
  most special one.
- Balance: the progress keeps the earned stars (`stars`) and the spent stars (`stars_spent`)
  separately (section 7.5). The counters show the balance (earned minus spent). The progress
  also keeps the owned items (`owned`). "Reset progress" also removes the purchases. The confirm
  text says so.
- The store screen (`lib/core/store/store_screen.dart`) is a grid of stitched felt cards: the
  sprite, the Hebrew name, and the price with `ChubbyStar`. The states of a card:
  - affordable: the price shows;
  - need more stars: the card is gently dimmed and shows how many more stars ("עוד 3 ותוכלי
    לקנות!"). The text is encouraging, never negative;
  - owned: a heart and "שלך!".
- Buy: a tap opens an in-app confirm dialog. After "yes", the balance goes down, stars fly from
  the balance into the item (the star flight of the game), the card bounces with sparkles, and
  the voice speaks a gendered line ("יש! עינון הצטרף אלייך!"). A tap on a card that costs more
  gives an encouraging voice line. There is no "active" character: all the owned characters
  peek in (section 5.13).
- The game gives its own progress object to the store, so the next save of the game keeps the
  purchase.
- Events: `store_open` and `item_bought` (section 8.4).

### 5.13 Peeking character

When the child owns one or more characters, a character peeks in from time to time, in the game
and on the home screen.

- Each peek selects a random owned character. With 2 or more characters, the same character
  never peeks two times in a row.
- The character slides in partly from the left, the right, or the bottom edge, tilted. It stays
  1.5 to 3 seconds with a small wiggle and bounce. Then it slides out. The interval is random,
  from 40 to 90 seconds.
- No peek during a hint, the intro of the hints, a star flight, or a celebration. No peek when a
  different screen is on top. The character never covers the top bar, the number pad, a cell of
  the board, or the equations of the active cell. If no place is free, the peek waits.
- A tap makes the character bounce and giggle ("הִי הִי! מצאת אותי!"), at most one voice line
  each 30 seconds.
- With "reduce motion", the character fades in and out in place.
- The settings are in `store/peek.yaml` (`PeekConfig`). `PeekScheduler` (pure Dart) decides the
  time, the character, the edge, and the place. `PeekLayer` paints one image, so the peek is
  light on the tablet.

## 6. Child profiles

The app supports more than one child. Each profile has:

| Field | Use |
|-------|-----|
| First name | Shown on the screen. It stays on the device. It is never sent to the tutor. |
| Gender | `male` or `female` only. Selects the text form. |
| Age and grade | Select the default level. |
| Theme | The theme pack of the child (see 9). |
| Avatar | From the theme. |
| Progress | Mastery of each skill, history of the rounds, hints, time of play. |
| Profile ID | A random ID. The tutor gets only this ID, never the name. |

All profile data stays on the device, in local storage.

The implementation (`lib/core/profiles/`):

- `ProfileRepository` keeps all the profiles and the ID of the active profile in one key of the
  shared preferences (`profiles`, versioned JSON, `"format": 2`). Tests use
  `MemoryProfileRepository`. The fields of a profile: `id`, `name`, `gender`, `grade` (1 to 6,
  default 2), and `session_minutes` (the session length of the soft time limit, 7.4; 0 is "no
  limit"; no value gives the default of the data). Format 2 added `session_minutes`. The app
  reads format 1 records (no session length) and writes format 2. The theme and the avatar from
  the theme come later. The avatar is now the first
  letter of the name.
- `ProfileController` adds, edits, and deletes profiles, and selects the active profile. A new
  profile gets a random ID (`p_` and 12 hex digits). The progress storage (7.5) uses this ID as
  the key. A delete also removes the progress of the profile.
- Before real profiles, the app used one stub profile (ID `stub`). When the parent adds the first
  profile, the app moves the progress of `stub` to the new profile, so no stars are lost.
- `ProfileScope` gives the active profile to the widgets. `ChildText` uses its gender.
- First run: if there is no profile, the app shows a first-run screen. The parent types the name
  and selects "בן" or "בת". Then the app shows the home screen.
- The home screen greets the child by name (`greetingName`, with the gender form). The voice
  speaks the same greeting. With more than one profile, the home screen shows a profile switcher
  (felt chips with the avatar and the name).
- The settings screen has the profile list: add, edit, delete (with a confirmation dialog in the
  app), and "choose" (the active profile).
- The name stays on the device. The tutor, the hub, and the event log get only the random ID.

## 7. Adaptation and time limit (rules)

The app always has a rules-based adaptation. The LLM tutor (section 8) is optional. When the tutor
is off, offline, or gives an error, the rules decide.

### 7.1 Data per skill

For each profile and skill, the app keeps: the number of tries, the correct answers at the first
try, the hints, the time for each answer, and a mastery value from 0 to 1.

### 7.2 Rules for the level: the smooth position

The level moves smoothly. The child has a **position**: a number from 0 to the step of the last
level (11). For example, 3.4 is level 3, with some equations of level 4. The level of the
position (the whole part, 3) gives the settings of the grid (the number of equations, the hint
mode). The position gives the **level mix** of the next grid. The values are in
`curriculum/adaptation.yaml` (format version 2), not in code. The rules engine is pure Dart in
`lib/core/adapt/` (`AdaptationRules`).

**The level mix.** Each level gets a weight from its distance to the position. A level above
the position gets `1 − distance / up_reach` (1.0). A level below the position gets `1 −
distance / down_reach` (1.2). A weight below 0 is 0. The weights are scaled to a total of 1. A
share below `min_share` (5%) is removed. Examples:

| Position | Mix |
|----------|-----|
| 0.0 | level 0: 100% |
| 3.0 | level 3: 86%, level 2: 14% (review) |
| 3.4 | level 3: 62%, level 4: 38% |
| 3.8 | level 3: 29%, level 4: 71% |
| 4.0 | level 4: 86%, level 3: 14% |

The shares are continuous: a small move of the position gives a small change of the mix. Each
equation of the next grid samples its level from the mix (with the seed of the grid).

**The update after each grid** (an Elo-type rule, as in the Math Garden, Klinkenberg et al.
2011). An answer is one blank cell that the child filled correctly. Each answer counts for the
level of its equation, and it gets a credit: 1.0 at the first try with no hint, 0.5 after a
wrong try, 0.0 after a hint. The expected credit of an equation of level k for a child at
position p is

```
expected = 1 / (1 + exp(−(logit(target) + slope × (p − k))))     target 0.80, slope 1.4
```

Then:

```
residual = Σ (credit − expected)          over the answers of the grid
move     = gain × residual                 gain 0.10
```

- A correct answer on a harder equation (low expected credit) moves the position up more. An
  error on an easier equation (high expected credit) moves it down more.
- Hysteresis: if the mean residual is nearer to 0 than `dead_band` (0.05), the position stays.
  A child with about 75% to 85% credit at the level stays.
- A grid with fewer than 6 answers does not move the position.
- One grid moves the position at most 0.35 up and 0.5 down. The position stays from 0 to the
  last step.
- In the first 6 grids of a profile, the gain and the limits are 2 times larger. The start
  position (level 0) can be too easy, so a strong child moves up fast.
- With these values, a child with no errors goes from level 0 to level 5 in about 15 grids
  (about 3 grids for each level). The new position applies to the next grid.

The time of each answer is recorded (statistics), but the rule does not use it yet.

**Inside a level, the skill weights adapt** (this rule did not change). The rules look at the
last 10 answers of each skill (5 or more answers are necessary). A skill with less than 60% at
the first try gets 3 times its level weight. A skill with less than 85% gets 2 times. All other
skills keep the weight of the level file. A skill where a hint showed the answer gets 3 times
its weight in the next grid. These weights apply to each level of the mix.

**The parent level choice** (settings, progress view) sets the position to the step of the
level.

**Migration.** A progress record of format 4 or older has an old level ID. The rules map it to
the step of the level that has the old ID in its `legacy_ids`.

Later rules (not yet in the engine):

- Use the answer time in the credit.
- Add a new skill only when the mastery of its prerequisites is 0.8 or more.

### 7.2.1 Events of the adaptation

After a grid that moves the position, the app sends `level_change`: `from` and `to` (the
positions), `delta`, `reason` (`up` or `down`), `answers`, `credit_pct`, `expected_pct`,
`from_level`, `to_level`, `move`, and the source `rules`. A parent choice sends `level_change`
with `move` `set` and the source `parent`. `grid_start` gives the level, the step, the
position, the mix (percent for each level), the level of each equation, and the skill weights
of each level. `cell_correct` gives the level of the equation. `grid_complete` gives the new
position. All events have the random profile ID only.

### 7.3 Next activity

After each grid, the rules select: a new grid at the same level, a grid at a new level, or a
break. When there is more than one game, the rules can also select a different game.

### 7.4 Soft time limit

- The parent sets a session length. The default is 20 minutes.
- At the limit, the app finishes the current grid. Then it suggests a break with a friendly
  animation and voice.
- The child can finish the grid, but the app does not start a new grid until a parent allows it
  (a later parent gate can protect this step).
- The tutor can suggest an earlier break (for example, after many errors in a row).

The implementation (M5, `lib/core/play_time/`):

- The data is in `curriculum/time_limit.yaml` (`TimeLimitConfig`): the default session length
  (20 minutes), the lengths that the parent can select (0 is "no limit"), and the pause that
  starts a new session (15 minutes). `TimeLimitConfig.parse` gives all the errors in one
  exception.
- The session length belongs to the profile (`session_minutes`, section 6). The parent selects
  it in the settings.
- The play time counts in all the games (cross math and the music lab), while a game screen is
  open and the app is in view. The home screen, the settings, and the break screen do not count.
  The home screen puts each game in `GamePlayTime`.
- A pause of 15 minutes or more with no play starts a new session: the play time is 0 again.
  The play time stays when the app stops (shared preferences, key `play_time`, versioned JSON,
  one record for each random profile ID). Thus a new start of the app is not a new session.
- `PlayTimeLog` is the logic (pure Dart, the time comes from the caller). `PlayTimeController`
  adds an injectable clock, the store, the events, and a timer that sends `time_limit_reached`
  one time at the limit.
- The break comes only at a good point. The app never stops a running grid or a running
  activity. `offerBreakIfDue` opens the break screen before a new grid (cross math: 3 seconds
  after the grid celebration, and again at the "next grid" button or Enter), before a new
  module, activity, or task of the music lab, and before a game opens from the home screen.
- The break screen (`BreakScreen`): the felt star yawns (closed eyes, open mouth) and stretches
  one time (1.4 seconds; no motion with "reduce motion"). The voice says "עבדת יפה. בואי ננוח
  קצת." (the gender form of the profile). The sound effect `breakSuggested` plays (silent until
  the calm melody of M6). The theme characters replace the star later.
- The child taps "חזרי הביתה" (or the system back button): the app goes back to the home screen.
  A game that the child opens then shows the break screen again.
- A small button for adults ("הורה: אפשר עוד זמן משחק") starts a new session, and the game
  continues (for example, the next grid starts). There is no parent gate now. The settings
  also have a button that starts the play time again.
- No warning comes before the limit. The brief does not ask for one. It is a later option.
- Events: `time_limit_reached` (`session_minutes`, `limit_minutes`), `break_suggested` and
  `break_taken` (source `rules`), and `session_restart` (source `parent`). The events have the
  random profile ID only.

### 7.5 Stored progress

The app keeps the progress of each profile on the device (`lib/core/progress/`), behind the
`ProgressRepository` interface. The app uses the shared preferences (one key for each profile,
`progress.<profile ID>`, with JSON text). Tests use `MemoryProgressRepository`. The game saves
after each answer, each wrong try, each hint, and each grid. When the app starts again, the game
continues at the saved position.

The JSON format has a version (`"format": 5`). Version 2 added the hint data. Version 3 added
`stars_spent` and `owned`. Version 4 added the music lab data. Version 5 added the smooth
position (`position`, `level_stats`) and removed `grids_at_level` and `level_window`. The app
reads the records of versions 1 to 4 (migration with default values). The `level` of a version
1 to 4 record goes to `legacy_level`, because the level IDs changed; the rules map it to a
position (section 7.2). The app does not read a format that it does not know. It then starts a
new progress. The fields:

| Field | Content |
|-------|---------|
| `profile` | The random profile ID. |
| `level` | The level of the position (the whole part). Null for a new profile (the game uses the first level). |
| `position` | The position of the child (section 7.2), for example 3.4. Null for a new profile. |
| `legacy_level` | The old level ID of a version 1 to 4 record, until the game maps it to a position. Else null. |
| `level_stats` | For each level: the statistics of the answers of the equations of that level (the same fields as `skills`). |
| `stars` | The total earned stars (one for each correct cell). The store does not change it. |
| `stars_spent` | The stars that the child spent in the star store. The balance is `stars` − `stars_spent`. |
| `owned` | The IDs of the store items that the child bought. |
| `skills` | For each skill: `answers`, `first_try`, `wrong`, `hints`, `seconds`, `recent` (the last 50 answer codes; 1 first try, 2 after a hint, 0 after a wrong try). |
| `grids` | The last 100 grid results: grid ID, level, blanks, first try, wrong, hints, seconds, time, and the position after the grid. |

The parent view (in the settings screen) shows the current level, the position, the mix of the
next grid (for example "שלב 3: 63%, שלב 4: 37%"), a level choice, the stars, the accuracy of
each level and each skill at the first try, the wrong tries, and the hints. It has a "reset
progress" button with a confirmation dialog in the app.

## 8. Pedagogic tutor (LLM)

### 8.1 Purpose

An optional LLM tutor helps with pedagogic decisions. It decides:

- the change of level or skill;
- the next activity or game;
- when to suggest a break;
- which hint style to use for this child.

The tutor can also speak to the child in its own words, within the pedagogic guidelines (see
8.7). The tutor is turned on or off for the full app, not for each profile. The game does not wait
for the tutor during a grid.

### 8.2 Decision: the tutor is a Claude Code session (v1)

In v1, the tutor is a Claude Code session on the Mac of the user. The app does not call the Claude
API directly. The reason: we do not have a cost estimate yet. The tutor log (8.9) gives the data
for this estimate.

The tutor session runs only sometimes. At other times, the rules engine decides (see 8.5).

Claude Code connects to an MCP server that is part of this repository (`tools/tutor_mcp/`). The
MCP server talks to the running app. A direct Claude API client in the app is a later option
(8.10).

```
Claude Code session ──MCP (stdio)──► tutor_mcp server (on the Mac)
                                          │
                     LAN (tablet) or localhost (macOS app)
                     authenticated WebSocket (two-way)
                                          ▼
                    app: tutor bridge ──► validator ──► game, rules engine
```

The WebSocket carries data in two directions:

- from the MCP server to the app: decisions and messages from the tutor;
- from the app to the MCP server: game events (see 8.4) and state.

### 8.3 MCP tools

| Tool | Input | Result |
|------|-------|--------|
| `list_apps` | — | The paired apps that are online (Mac app, tablet). |
| `get_progress` | profile ID | The progress summary of the profile (see the example below). |
| `get_session_state` | app ID | The current profile, the screen, the current grid, the session time, the errors in a row. |
| `send_decision` | decision JSON (fixed schema) | `accepted`, or `rejected` with the validation errors. |
| `set_level` | profile ID, skill ID, difficulty | `accepted` or `rejected`. A shortcut for one field of a decision. |
| `suggest_break` | app ID, reason | `accepted` or `rejected`. |
| `send_message_to_child` | app ID, text | `queued` (the app speaks it at the next good point), or `rejected` with the reason (for example, a second message for the same grid). |
| `get_events` | optional: app ID, maximum count | The pending events that the gate forwarded (see 8.4). It returns at once, also with an empty list. |
| `wait_for_events` | optional: app ID, time limit (seconds) | The same as `get_events`, but it waits until at least one forwarded event arrives, or the time limit ends. |
| `get_guidelines` | — | The current guidelines file and its version. |

The MCP server never decides by itself. It passes data between Claude Code and the app, and it
applies the event gate (8.4).

Example progress summary (result of `get_progress`):

```json
{
  "profile_id": "p_7f3a",
  "age": 8, "grade": 2, "gender": "female",
  "session_minutes": 12, "soft_limit_minutes": 20,
  "skills": [
    {"id": "add_2d_carry", "difficulty": 2, "mastery": 0.82, "last_grids": [0.9, 1.0], "hints": 1},
    {"id": "sub_2d_borrow", "difficulty": 2, "mastery": 0.45, "last_grids": [0.5, 0.6], "hints": 6}
  ],
  "errors_in_a_row": 0
}
```

Example decision (input of `send_decision`, fixed schema):

```json
{
  "schema_version": 1,
  "profile_id": "p_7f3a",
  "next_activity": "cross_math",
  "focus_skills": ["sub_2d_borrow"],
  "difficulty_change": {"sub_2d_borrow": 0},
  "hint_style": "blocks",
  "suggest_break": false,
  "message_to_child": "את מתקדמת יפה בחיסור. בואי ננסה עוד תשבץ עם עזרה של קוביות.",
  "reason": "Mastery of borrow is low. Keep the level and give visual hints.",
  "guidelines_version": "v1"
}
```

The `reason` is for the parent log only. The child does not see it.

### 8.4 Game events and the event gate

The app sends game events to the MCP server over the WebSocket. Each event has a type, the time,
the app ID, the profile ID, and a small data object.

| Event type | Data (example) |
|------------|----------------|
| `session_start`, `session_end` | profile ID, theme |
| `grid_start` | grid ID, skills, difficulty, number of blanks |
| `cell_correct` | cell, skill, try number, time in seconds |
| `cell_wrong` | cell, skill, the wrong value, the correct value, try number |
| `grid_answer` | `correct` (true or false), `expression` with the value of the child (for example `"47 + 38 = 85"`), cell, try number. The app sends it for each answer that the child enters in a cell. |
| `hint_used` | cell, hint stage (0–4, or `targeted`), method, hint family, fade level |
| `equation_complete` | equation, skill |
| `streak` | length |
| `grid_complete` | grid ID, correct at first try (%), hints, time |
| `break_suggested`, `break_taken` | source (`rules` or `tutor`) |
| `time_limit_reached` | session minutes, limit minutes |
| `session_restart` | session minutes, source `parent` (a parent allowed more play, 7.4) |
| `idle` | seconds without input |
| `decision_applied`, `decision_rejected` | decision ID, reasons |
| `tutor_connected`, `tutor_disconnected` | — |
| `store_open` | source (`home` or the game ID), balance, number of owned items |
| `item_bought` | item ID, type, price, balance after the purchase |

The MCP server has an event gate. The gate is a configuration file in the repository:
`tools/tutor_mcp/event_gate.yaml`. The user can edit it. For each event type, the gate selects one
action:

- `forward`: put the event in the queue for Claude Code, and log it;
- `log`: log the event only;
- `drop`: ignore the event.

A rule can also have a condition, for example "forward `cell_wrong` only if the try number is 2 or
more", or "forward `streak` only if the length is 5 or more".

```yaml
# tools/tutor_mcp/event_gate.yaml (the accepted defaults)
version: 1
default: log
rules:
  grid_answer:        forward
  grid_complete:      forward
  time_limit_reached: forward
  idle:               { action: forward, when: "seconds >= 60" }
  cell_wrong:         { action: forward, when: "try >= 2" }
  streak:             { action: forward, when: "length >= 5" }
  hint_used:          log
  cell_correct:       log
```

The flow:

1. The child plays. The app sends each event to the MCP server.
2. The gate logs each event. It puts the `forward` events in a queue.
3. Claude Code calls `wait_for_events` (or `get_events`). It gets the forwarded events.
4. Claude Code reads the progress (`get_progress`) if it needs more data.
5. Claude Code sends a decision or a message (`send_decision`, `send_message_to_child`), or does
   nothing.
6. The app validates the decision and applies it at the next good point. It sends
   `decision_applied` or `decision_rejected` back.
7. Claude Code calls `wait_for_events` again.

The queue has a maximum size. If Claude Code does not read the queue, the oldest events go out of
the queue. They stay in the log.

### 8.5 Handover between the tutor and the rules engine

The tutor can connect and disconnect at any time. The app state stays consistent:

1. The app is always the owner of the state (profiles, progress, current grid, level). The tutor
   never keeps state that the app needs.
2. With no tutor, the rules engine decides each time.
3. When the tutor connects, the app sends `tutor_connected` and a state snapshot. From then on,
   a valid tutor decision has priority over the rules for the next decision point.
4. After `grid_complete`, the app waits for a tutor decision for up to 30 seconds. While it
   waits, the app plays the "waiting" song of the theme with an animation. If no valid decision
   arrives in 30 seconds, the rules engine decides. With no tutor connected, the app does not
   wait.
5. When the tutor disconnects (the WebSocket closes, or no heartbeat for 30 seconds), the app
   sends `tutor_disconnected` to the log and goes back to the rules engine at once.
6. A decision applies to one decision point only. It does not stay active after a disconnect,
   except a level change, which the app saves as normal progress.
7. A decision that arrives late, for an old grid, is rejected with the reason `stale`.

### 8.6 App side: the tutor bridge

1. The app has a small tutor bridge. It is off by default. The parent turns it on in the settings.
2. The bridge accepts connections only from a paired MCP server (pairing token, see 12.4).
3. The app validates each decision: the schema, the allowed values, and the limits (for example,
   a level change of one step at a time, and only skills that the parent allowed).
4. If the decision is valid, the app uses it at the next good point (after a grid, not in the
   middle of a grid).
5. If no tutor is connected, or the decision is not valid, the rules engine decides (section 7).
6. The game works fully without the tutor.

### 8.7 Messages from the tutor to the child

The tutor can write its own text for the child. The app speaks it with the voice and shows it in
a speech bubble.

- The pedagogic guidelines (8.8) define what the tutor may say and what it must not say.
- In v1, the app does not filter the text of a message.
- Rate: a maximum of one message for each grid.
- Time: the app speaks the message only at a good point (between grids, or at a break).
- The app logs each message for the parent.

Later option: a message filter in the app (length, Hebrew only, gender form, no links, no
personal questions).

### 8.8 Pedagogic guidelines

- Claude writes a draft of the guidelines. The user reviews and approves it.
- The guidelines are a prompt file in the repository: `tutor/guidelines/v1.md`.
- Each decision and each message records the version of the guidelines.
- A change to the guidelines is a new version (`v2.md`), not an edit of the old file.
- The guidelines include:
  1. the aims of the app and the tone (warm, short, encouraging);
  2. the rules for a level change;
  3. the signs of frustration and of boredom;
  4. the rules for a break;
  5. what the tutor can say to the child, and what it must not say;
  6. the limits of the tutor (no personal questions, no promises, no comparisons with other
     children).

### 8.9 Tutor log

The app and the MCP server log each tutor call. Each log entry has:

- the time, the tool, the profile ID, and the guidelines version;
- the size of the input and of the result (characters, and an estimate of the tokens);
- the decision or the message, and the validation result.

The log stays on the Mac and on the device. A script in `tools/` reads the log and estimates the
cost of a direct API tutor (8.10). The event log of the gate (8.4) is part of this log.

### 8.10 Later option: direct Claude API client

After the cost estimate, the app can call the Claude Messages API directly. This removes the need
for a running Claude Code session. The design of draft 2 stays as the plan for this option:

- The same summary and the same decision schema. Structured output (`output_config.format`).
- Dart has no official Anthropic SDK. The client calls `POST https://api.anthropic.com/v1/messages`.
- Models: `claude-opus-5-5` (default, $4 / $20 per 1M tokens), `claude-sonnet-5-5` ($2 / $10),
  `claude-haiku-5-5` ($0.10 / $0.50). The IDs and the prices are from the model list of
  2026-11-03. Verify them before this work.
- The parent enters the API key in the settings. The app keeps the key in the OS secure
  storage (`flutter_secure_storage`). Never put a key in the repository.
- This option needs internet access. It is off unless the parent turns it on.

### 8.11 Privacy of the tutor

- The tutor is off by default. The parent turns it on for the full app.
- The tutor gets only: the random profile ID, the age, the grade, the gender, and the learning
  statistics. It never gets the name, the avatar, or text that the child typed.
- In v1, the data goes from the app to the Mac over the LAN. Then Claude Code sends it to
  Anthropic as part of the session.
- The parent can turn off the tutor at any time.

## 9. Themes

### 9.1 Theme packs

A theme pack changes the look and the sound of the app. The game code does not change.

```
themes/<theme-id>/
  theme.json        colors, fonts, names of the assets
  style.md          the style guide of the theme (see 9.3)
  textures/         felt backgrounds, tiles, buttons, frames (first)
  characters/       layered images, Rive or Lottie files (later)
  backgrounds/
  stickers/
  sounds/           sound effects
  music/
  source/           the original high-resolution images (not in the app build)
  LICENSES.md       the source and the license of each asset
```

Each profile selects a theme. The core loads the theme and gives it to the game through a
`Theme` interface.

### 9.2 First theme: felt unicorns

The first theme is for a girl: pink colors, unicorns, fairies, and princesses. The art style is
cloth cut-outs: felt and fabric applique, with visible stitches and soft fabric texture. Use
original characters only.

Start simple. The first version of the theme has only colors and textures: felt backgrounds,
grid tiles, buttons, and frames. Characters and animation layers come later. The feedback
animations of 5.8 use these textures and simple shapes (stars, sparkles) at the start. Do not use characters from films or brands (for example Disney
princesses), because they are trademarks.

### 9.3 Style guide

The art style belongs to the theme pack. Each theme has a `style.md` file with:

- a prompt template for the AI image tool, with the fixed style words and a slot for the subject;
- the color palette (hex values) and the rules for each color (background, accent, text);
- the texture and the material (for example: felt, stitched edges, soft shadow);
- the shapes (round, soft corners) and the line rules;
- the rules for the characters (proportions, face style, the same character in each image);
- negative rules (for example: no text in images, no realistic faces, no brand characters);
- the export sizes.

Example prompt templates for the first theme:

```
# textures (first)
Seamless tileable texture of {color} felt fabric, soft fibers, subtle stitching at the edges,
flat top-down view, even lighting, no objects, no text

# characters (later)
Felt fabric applique illustration of {subject}, cut-out cloth pieces with visible stitching,
soft pastel pink and lavender palette, gentle shadows, flat front view, plain background,
children's picture book style, no text
```

### 9.4 AI image tool (confirmed)

- The tool: **FLUX.1 [schnell]**. Its weights have the Apache-2.0 license, with no limit on
  the use of the output. It runs locally on the Mac, for example with `mflux` or Draw Things.
  No images go to an online service.
- Alternative, if the quality is not sufficient: a hosted model whose terms give the output
  rights to the user (for example the OpenAI image API). Check the current terms first.
- Record the tool, the model version, and the settings (seed, steps) in `LICENSES.md`.

### 9.5 Asset pipeline

Phase 1 (v1): textures only. Phase 2 (later): characters and animation layers.

1. **Generate.** Make the image with the AI tool and the prompt template of the theme. In phase
   2, the AI tool also makes the cut-out layers of a character (one image for each part).
2. **Review.** The user approves each image. Check the style, the content for a child, and that
   there is no text and no brand character.
3. **Edit.** Make textures seamless. Remove the background of a shape. Crop and set the size.
4. **Export.** A script in `tools/` makes the sizes for the app (for example 1x and 2x for the
   tablet and the Mac) in WebP or PNG. Keep the original in `source/`.
5. **Record.** Add an entry to `LICENSES.md`: the file, the tool and its version, the full prompt,
   the date, and the license.
6. **Check.** A check script fails if an asset file has no entry in `LICENSES.md`.

### 9.6 Licenses of art and text

> **Caution:** The repository is public. Each asset must have a license that allows this.

- Our own art and text: CC-BY 4.0. The attribution is "Anastasia project" and a link to the
  repository (`https://github.com/giladmanor/anastasia`).
- Code: MIT. The copyright holder is "Anastasia project".
- AI-generated images may not be protected by copyright in some countries. We still publish them
  under CC-BY 4.0, and we record the tool and the prompt in `LICENSES.md`. Check the terms of the
  AI tool: they must allow this use.
- Third-party assets: only CC0, CC-BY 4.0, or MIT (with attribution in `LICENSES.md`). For an
  MIT asset, keep the copyright and license notice in the `LICENSES.md` of its folder.
- Do not use CC-BY-NC or CC-BY-ND assets.
- Fonts: Hebrew fonts with the SIL Open Font License (OFL), for example Rubik, Heebo, or Varela
  Round.

### 9.7 Characters from colored line art

The first characters of the store come from photos of colored drawings. The line drawings are
public-domain line art (the original source is not known). A child in the family of the project
author colored them. The colored and cleaned images are released under CC-BY 4.0 by the
Anastasia project.

- Privacy: no image shows a face, a name, handwriting, or a home background. Never write the name
  of a child in the repository.
- Do not use drawings of brand characters (for example from films or TV). Two photos showed
  brand characters. They stay out of the repository (`art/excluded/`, ignored by git).
- The source photos are in `art/source/characters/` (not in the app build).
- `tools/art/clean_sprite.py` cleans a photo: it flattens the light and sets the white balance
  (a smooth surface fitted to the paper), removes the paper to transparency (flood fill from the
  borders, so the white areas inside the lines stay), gives soft edges with no white fringe,
  removes specks and the pencil lines of the ground, corrects the colors a little, trims, and
  pads evenly. `tools/art/build_characters.sh` gives the options of each drawing.
  `tools/art/contact_sheet.py` makes a sheet on felt and on a checkerboard to check the result.
- The sprites are in `assets/characters/`: `<id>.png` (1x, longest side 400 px) and
  `2.0x/<id>.png` (800 px), PNG with a palette of 256 colors (about 25 to 140 KB each).
- `assets/characters/LICENSES.md` records each image.

## 10. Audio

- Three audio channels: voice, music, and sound effects. Each has its own volume control.
- Background music: short loops from the theme. Music can be off.
- The "waiting" song: a short track of the theme. It plays while the app waits for the tutor
  after a grid (see 8.5).
- Sound effects: one for each feedback event (see 5.8).
- Voice ducking: when the voice speaks, the music volume goes down (to about 30%). The app uses
  the start and the end events of the voice. After the voice stops, the music volume goes up again.
- A sound effect does not play over the voice, except very short tap sounds.
- On Android, the app asks for audio focus. It stops the music when the app goes to the
  background.
- Music, sound effects, and SoundFonts must have a CC0, CC-BY 4.0, or MIT license, or be our own.
  CC-BY-NC and CC-BY-ND are not permitted.
- The music lab (13.2) uses General MIDI through a SoundFont synthesizer (`lib/core/midi/`), not
  audio files.

## 11. Shared architecture

```
lib/
  app/           app shell: start screen, profile picker, game picker
  core/
    ui/          RTL widgets, MathExpression, number pad, feedback animations
    tts/         Voice interface: system TTS, number words, text fixes, voice check
    audio/       music, sound effects, ducking
    midi/        MIDI service: SoundFont synthesizer, channel plan (music lab)
    theme/       theme pack loader
    settings/    settings store, settings screen
    profiles/    child profiles
    progress/    mastery values, round history (local storage)
    curriculum/  skill and level loader
    adapt/       rules engine, validator, decision log
    hub/         hub client: discovery, pairing, WebSocket, tutor bridge, event stream, backup
  games/
    cross_math/  game 1
    music_lab/   game 2 (section 13.2)
curriculum/      skill and level data (YAML)
themes/          theme packs
tutor/guidelines versioned prompt files
l10n/            ARB files (Hebrew with gender forms)
tools/
  tutor_mcp/     MCP server for the Claude Code tutor, event_gate.yaml
  hub/           home hub service (section 12)
                 also: asset export, data checks, license checks, log cost estimate
docs/BRIEF.md
```

Rules:

1. Each game implements one `Game` interface: id, name, icon, skills, start(profile), result.
2. A game reads its skills from the curriculum data. The core does not know the rules of a game.
3. A game does not import a different game.
4. Game logic (generator, solver, checks) is pure Dart with unit tests and no UI.
5. Platform code (TTS engine check, secure storage, network) stays behind interfaces in `core`.
6. The app works fully without the hub and without the tutor.

## 12. Home hub (optional LAN server)

### 12.1 Purpose

The user approved the home hub. The hub is a service on the Mac of the user. The tablet and the
Mac app connect to it over the home network (LAN) with an authenticated WebSocket.

### 12.2 What stays on the tablet

- The UI and the game logic.
- The puzzle generator and the solver (light work).
- The rules engine.
- The voice: Google `he-IL` only. (The Mac app uses Carmit locally.)
- All profile and progress data (the main copy).

The game must work fully without the hub.

### 12.3 What runs on the hub

| Function | Description | When |
|----------|-------------|------|
| Tutor bridge | The MCP server of section 8 (`tools/tutor_mcp/`), with the event gate. | v1 |
| Backup and sync | A copy of the profiles and the progress of each device. The tablet sends changes to the hub when it is connected. | v1 |
| Open TTS model | A Hebrew voice model (Piper, sherpa-onnx) on the hub. | Later option |
| Local LLM | A local model for the tutor. | Later option |

The hub does not send Carmit audio to the tablet.

### 12.4 Discovery, pairing, and security

1. The hub announces itself on the LAN with mDNS (Bonjour), for example `_anastasia._tcp`.
2. To pair, the parent opens the hub settings. The hub shows a one-time
   code. The parent types the code on the tablet.
3. The pairing gives each device a token. The app sends the token when it opens the WebSocket.
4. The hub listens on the LAN only. It does not open a port to the internet.
5. The app and the hub send a heartbeat. A lost heartbeat closes the connection (see 8.5).
6. The parent can remove a paired device.

### 12.5 Trade-offs

| Advantage | Disadvantage |
|-----------|--------------|
| The tutor, the event gate, and the logs in one place. | The Mac must be on and awake for the tutor. |
| Space for heavy models later. | More parts to build, test, and maintain. |
| The tablet stays light. | Pairing and security add work. |

The hub comes after the first family test, together with the tutor bridge (see section 15).

## 13. More games

### 13.1 Later idea: potato dance (idea only, not in v1)

The app gives the child silly movement instructions in English, for example "Touch your nose!",
"Touch your head!", "Touch your knees!". A potato figure on the screen does each move with an
animation. The child does the same move. The idea needs more thought. We will not design it now.

Open questions for the potato dance:

1. Which English voice: the system English voice, or a different voice?
2. Does the app use the camera to check the move (pose detection), or does it trust the child?
   A camera adds privacy and performance concerns on the tablet.
3. Does the game teach English words (body parts), or is it only for movement and fun?
4. How do Hebrew and English mix in this game (instructions in English, help in Hebrew)?
5. How does the potato figure move: a Rive rig with bones, or pre-made animations?

### 13.2 Game 2 — music lab

The user approved this design on 2026-12-12. The music lab ("מעבדת מוזיקה") teaches 7 building
blocks of music, then a capstone: the child composes a short theme. The code is in
`lib/games/music_lab/`. The data is in `curriculum/music/`.

**Like real music teaching (2026-12-14).** The activities follow the methods that teachers use
with children of 5 to 9: Kodály (sol and mi first, then la, then the pentatonic scale; the
rhythm syllables ta and ti-ti), Orff (body percussion, the bordun before the chords), Dalcroze
(the body moves with the beat and with high and low), Gordon (listen, then echo, then name),
Suzuki (listen to known music, then imitate), and the Israeli curriculum for grades 1 and 2
(piano and forte, AB, ABA, and the rondo, the name of the piece and of the composer). The
research, the gaps, and the sources are in `docs/pedagogy/music_teaching.md`.

#### 13.2.1 Principles

- All sound is General MIDI (GM). A SoundFont synthesizer plays it. The app has no recorded
  music.
- Each demonstration changes one variable only. For example, the pitch demonstration keeps the
  instrument, the velocity, and the note length the same.
  The animal orchestra of the timbre module is a listening story, so it is the one exception
  (see 13.2.12).
- The child picks the instrument of each toy. The toys move their notes into the range of the
  instrument.
- A wrong answer is never punished. The game plays both options again, shows the difference, and
  offers a retry. There is never a harsh sound.
- The voice speaks each prompt and each name (a child who cannot read can play).
- The rules and the thresholds are data (YAML), not code.
- Each time a note sounds with an instrument, the picture of the instrument pops in from the
  side of the screen (see 13.2.6).

**Design principle: the lab teaches how to make music on a computer.** The music lab helps the
child understand how people make music on a computer. Each "Play with it" toy is a step to this
skill: the child picks an instrument, puts notes on steps or on beats, plays the result, and
changes it. The pitch staircase has a step sequence (a note for each beat), and the Beat Grid
of the rhythm module has a drum and note grid. When the child knows these steps, the next level
is a music-making screen: the child builds a piece instrument by instrument and track by track.
The lab unlocks this screen. It is not built now. It is a memento for a later phase
(`docs/MEMENTOS.md`).

#### 13.2.2 The loop of a module and the levels

Each module has the same loop of three activities:

| Activity | Hebrew (child text) | What happens |
|----------|---------------------|--------------|
| Hear it | "שמע/י את זה" | A demonstration that changes one variable. |
| Play with it | "שחק/י עם זה" | A free toy with the instrument that the child picks. No right or wrong. |
| Show it | "הראה/י מה למדת" | Adaptive tasks at three levels. |

The levels of "Show it":

- L1, discriminate: the child hears two or three examples and selects the difference.
- L2, manipulate: the child changes a sound to match a target.
- L3, create: the child makes a short pattern with a given property.

#### 13.2.3 The learning graph

A solid arrow is a prerequisite. A dashed arrow is a recommendation.

```mermaid
graph TD
  pitch[Pitch]
  rhythm[Rhythm]
  timbre[Timbre]
  dynamics[Dynamics]
  melody[Melody]
  harmony[Harmony]
  form[Form]
  capstone[Capstone: compose a theme]
  pitch --> melody
  rhythm --> melody
  melody --> harmony
  melody --> form
  rhythm -.-> form
  harmony --> capstone
  form --> capstone
  timbre --> capstone
  dynamics --> capstone
```

Rules:

1. A module unlocks when all its solid parents are mastered. A dashed parent never locks a
   module.
2. Pitch, Rhythm, Timbre, and Dynamics have no prerequisites. A new child gets Pitch and Rhythm
   as the suggestions.
3. The suggestion engine (`MusicGraph.suggestions`) selects from the available modules that are
   not mastered. The best rank wins: (0) a new branch whose recommended parents are mastered,
   (1) a good first module (`suggested_first`), (2) a new branch with a recommended parent that
   is not mastered, (3) the other modules.
4. The menu shows each module with its state: mastered (a `ChubbyStar`), available (full color,
   a badge on a suggestion), or locked (pale, a lock, and the names of the missing parents). A
   tap speaks the name. A tap on a locked module speaks what it needs.
5. Mastery stays. A child does not lose a mastered module.

The graph is data: `curriculum/music/modules.yaml` (`requires`, `recommended`,
`suggested_first`, `built`). `MusicGraph.parse` finds unknown parents, loops, and a graph with
no root, and gives all the errors in one exception.

#### 13.2.4 The modules

| Module | Hebrew name | Teaches | Prerequisites |
|--------|-------------|---------|---------------|
| Pitch | גובה הצליל | High and low, up and down, the size of a step. | none |
| Rhythm | קצב | The beat, long and short notes, simple patterns. | none |
| Timbre | צבע הצליל | The instruments and their families, by ear. | none |
| Dynamics | חזק וחלש | Loud and soft, louder and softer (velocity, CC11). | none |
| Melody | מנגינה | Pitch and rhythm together: a tune, its contour. | Pitch, Rhythm |
| Harmony | הרמוניה | Notes together: a chord, a bass under a tune. | Melody |
| Form | מבנה | Repeat and contrast: AB, ABA, a question and an answer. | Melody (Rhythm recommended) |
| Capstone | מלחינים מנגינה | Compose a short theme with all the blocks. | Harmony, Form, Timbre, Dynamics |

A module that is not built yet opens a friendly "coming soon" screen. All the modules and the
capstone are built now, so the real data does not show this screen.

#### 13.2.5 Module 1: pitch

- **Hear it.** An elevator rides up and down, and a note rises and falls with it. Each floor is
  a shelf at the bottom of the car when it stops there. The car moves first, and the note of the
  floor starts when the car stands on the floor. The floor lights up while its note sounds. Then
  a bear (low) and a bird (high) sing. One instrument, one velocity, one note length. The
  picture of the instrument pops in while the notes play.
  "Sol and mi" (`sol_mi` in the data): the voice says "This is sol, a high note. Put your hands
  on your head!", sol plays, then "This is mi, a lower note. Put your hands on your
  shoulders!", and mi plays. Then a chant with sol, mi, and la plays in the elevator, and the
  voice asks the child to move the hands with the notes. Reason: Kodály starts with sol and mi,
  the falling third of the calls of children. Dalcroze teaches high and low with the body.
- **Play with it: the pitch staircase.** 8 steps play the C major scale, MIDI 60 to 72, moved by
  octaves into the range of the instrument. A character moves up and down. Each step plays its
  note at once (on the pointer down). The "giant leap" buttons move the staircase 12 semitones
  up or down, if the range permits it. The steps go from left (low) to right (high), as on a
  piano, also in the RTL layout. Next to the free play, a step sequence: a grid with one column
  for each beat and one row for each step. The child selects one step (or none) for each beat,
  and "Play" plays the sequence in a loop. A marker moves on the beats, and the character jumps
  to the step of each beat. The child selects 4, 8, or 16 beats (8 at the start). A change of
  the instrument pops in its picture.
- **Show it.** A list of five task cards. Each card shows the level (1, 2, or 3).
  - "Higher or lower?" (L1): two notes. The screen shows "first ? second" as a left-to-right
    run. The child moves a knob on a track. The sign between the notes changes with the knob:
    "<" (the second note is higher), "=" (the same note), ">" (the second note is lower). Small
    bar pictures at the stops show the meaning (a short bar is low, a tall bar is high), and the
    voice says the meaning of each stop. The arrow keys also move the knob. "Check" gives the
    answer. After the answer, a bear stands on a short bar (the low note) and a bird on a tall
    bar (the high note), or two chicks on equal bars (the same note). The interval gets smaller
    with success: octave, fifth, third, whole step. From the second step (`same_from`), 25% of
    the questions play the same note two times.
  - "Up, down, or same?" (L1): a contour of 3 notes against 3 pictures of dots and lines. The
    step between the notes gets smaller with success: 5, 3, then 2 semitones.
  - "Find my note" (L2): a target note plays. The child taps a step. The step sounds at once,
    and the tap is the answer (one tap for each try, no "OK" button). The correct step gets a
    ring at once. A wrong step gets an arrow (the target is higher or lower), the voice says it,
    and the target plays again. "Hear again" plays the target at any time. The steps that the
    child can select follow the Kodály order (`find_steps`): mi and sol; then mi, sol, and la;
    then do, mi, sol, and la; then do re mi sol la (pentatonic); then all 8 steps. Each step
    that the child can select shows the name of its note (`names` of the staircase: fixed do,
    "דו" is C, as in Israeli classes; the staircase is in C, so the names are also the Kodály
    names). After a correct tap, the voice says the name ("סול! נכון מאוד!"). Reason: the child
    connects the sound to its name (Kodály, Gordon verbal association).
  - "Same tune?" (L2): the game plays a short tune two times. The second time, one note can be
    different. The child answers "the same" or "different". The ladder makes the tune longer
    and the change smaller: 3 notes and 7 semitones, then down to 5 notes and 1 semitone. After
    the answer, the dots of the two tunes move to the height of their notes, and the changed
    note gets a ring. This task replaces "Sort the animals" (removed).
  - "Play it back" (L3): a memory game on a round felt drum with tone fields, like a hand pan:
    one field in the center (the lowest note) and 7 fields on a circle. The game plays the start
    of a well-known tune with its rhythm, and each field lights up when its note plays. Then the
    child plays the notes back. The number of notes grows with success: 3, 4, 5, 6, 7, 8, 10,
    then 12. The tunes are in the public domain: 4 folk tunes ("Twinkle, Twinkle, Little Star",
    "Frère Jacques", "Mary Had a Little Lamb") and themes of classical composers who died more
    than 100 years ago (Mozart, Beethoven, Bach, Petzold, Haydn, Brahms, Grieg, Dvořák,
    Vivaldi, Rossini, Offenbach, Pachelbel, Wagner): 20 tunes in all. The notes are moved into C
    major (or A minor) and into the fields (C4 to C5), with the intervals of the original. Thus a
    theme with a sharp or a flat (for example "Für Elise") cannot be in the game. Each tune has
    its Hebrew name, title, composer, Hebrew composer name, year, rhythm (in sixteenths,
    `sixteenth_ms`), source, and the reason for the public domain. Each tune has a first step
    (`step`): a tune with big leaps comes later. The game asks only for a tune that fits the
    step (its first step, and enough notes), never the same tune two times in a row. The parser
    checks that each step has 2 tunes or more and that no two tunes are the same. After a correct
    answer, the voice says the name of the tune and of its composer ("יפה! זה מתוך: מוזיקת לילה
    קטנה, של מוצרט."). Reason: Suzuki (listen to known music, then imitate) and the Israeli
    curriculum (the name of the piece and of the composer). A Hebrew song comes only when its
    public domain status is confirmed. After a wrong note, the game
    says "listen again" and plays the notes again. This task replaces "Make a going-up tune"
    (task key `going_up`). The stored level of the old task stays in the progress. The game does
    not read it.
- **Mastery.** 8 of the last 10 "Higher or lower?" answers are correct at a third or smaller,
  and the child passed one L2 task ("Find my note" or "Same tune?" correct at the first answer).
  A question with the same note two times does not count for the mastery rule.
- **Adaptation.** After 3 correct answers in a row, the task gets one step harder. After 2 misses
  in a row, it gets one step easier. "Play it back" uses 2 and 2. "Higher or lower?" then plays
  the matching demonstration again. Only the first answer to a question counts. A retry does not
  count again. The last difficulty of each task stays in the progress (`task_levels`).
- **A wrong answer.** A gentle voice line, the notes again, a picture of the difference (the
  notes show their height, the correct picture, stop, or step gets a mark), and a second try. "Find
  my note" says if the target is higher or lower. A wrong answer never takes away a star.

The numbers are in `curriculum/music/pitch.yaml` (`PitchConfig.parse`): the sections
`hear_it` and `tasks` have the demonstrations and the ladders of the tasks.

**Attempts and stars (all modules).** Each counted answer sends a `music_attempt` event on the
game event bus with `{module, level, taskType, difficulty, correct, responseTimeMs, timestamp}`.
`difficulty` is the step of the ladder of the task (0 is the easiest). `responseTimeMs` is the
time from the moment the child can answer to the answer. For "Tap the beat", it is the distance
from the first beat to the first tap. For "Echo me", it is the time from "Your turn!" to the
first tap. A correct answer gives one star from the same star balance as cross math
(`ProfileProgress.stars`).

#### 13.2.6 The instrument library

- The library uses the 16 GM families. Version 1 shows only 7 kid-friendly families with 3 or 4
  instruments each: piano, chromatic percussion (bells and xylophones), guitar, strings, brass,
  reed, and pipe. The drum kit plays on channel 10.
- Not permitted: the Synth Effects (13) and the Sound Effects (16) families, and program 128
  (Gunshot). The parser refuses them.
- Each instrument has its GM program (1-based in the data; the code sends the program minus 1)
  and a MIDI `range`. The range is at least 12 semitones. The toys move their notes into the range
  by octaves.
- The picker has two steps: the family cards, then the 3 or 4 instruments of the family. Each tap
  speaks the name. Each card shows the picture of the family or of the instrument on a felt card
  in the color of the family.
- **Pictures.** `assets/instruments/` has a picture for each family, for most instruments, and
  for the drum kit (1x 180 px and `2.0x/` 360 px PNG, about 340 KB in all). The pictures are
  public-domain drawings (CC0) from FreeSVG. `assets/instruments/LICENSES.md` gives the source
  page of each file. In the data, each family and the drums have an `image`. An instrument
  without its own `image` shows the picture of its family.
- **The pop-in picture.** Each time a note sounds with an instrument, its picture on a felt card
  (240 x 240) slides in from the left side of the screen, a little tilted, like the peeking
  character of the store. It shows in the top-left corner, below the app bar. On the Beat Grid,
  it shows in the bottom-left corner, out of the grid, the tempo dial, and the buttons. It stays in view while the notes continue (for example a melody or the Beat Grid loop)
  and goes back about 0.7 seconds after the last note. A note on the drum channel shows the
  drum kit. With "reduce motion", the picture shows and hides in place, with no movement. The
  shared widget is `InstrumentPopIn` (`ui/instrument_pop_in.dart`). `NotePlayer.onNote` tells
  it each note. The calibration screen does not show it.
- The data is `curriculum/music/instruments.yaml` (`InstrumentLibrary.parse`). A test checks
  that each instrument of the data is in the SoundFont.

#### 13.2.7 MIDI audio

- `lib/core/midi/`: the `MidiService` interface (program change for each channel, note on and
  note off with velocity, CC11 expression, all notes off), `SilentMidiService`, and
  `SoundFontMidiService`. `MidiScope` gives the service. Tests use a recording fake.
- The plugin is `flutter_midi_pro` (MIT): FluidSynth on Android, AVFoundation
  (`AVAudioUnitSampler`) on macOS. The synthesizer starts when the music lab opens, not at the
  app start. If it cannot start, the app stays silent and shows a short note.
- On Android, the plugin build downloads the official FluidSynth binaries (LGPL 2.1, a shared
  library) on the first build, about 40 MB, and caches them.
- The SoundFont is `assets/soundfonts/fluid_r3_lab.sf2` (about 21.5 MB): a subset of FluidR3 GM
  (MIT) with only the instruments of the library and the Standard drum kit, in mono, with the
  samples above 32 kHz at half rate. `tools/music/build_soundfont.sh` makes it again from the
  source file. The license is in `assets/soundfonts/LICENSES.md`.

The channel plan:

| Channel | Use |
|---------|-----|
| 1 | The instrument of the child |
| 2 | Harmony |
| 3 | Bass |
| 4 | Demonstrations ("Hear it") |
| 10 | Drums (GM) |
| 16 | UI sounds |

#### 13.2.8 Latency and calibration

- A tap starts its note on the pointer down, with no wait for the pointer up.
- `SoundFontMidiService` asks for 48 kHz and a buffer of 128 frames (about 3 ms).
- The Rhythm module needs a latency calibration before it judges the timing of a tap. The child
  taps the drum with 8 clicks at 100 BPM. The app uses the median offset from the nearest click
  (only offsets of 300 ms or less, at least 5 taps, the result from 0 to 300 ms). It stores the
  result for the device (`music_latency_ms` in the shared preferences), not for the profile.
  "Tap the beat" subtracts this offset from each tap. "Echo me" starts its timing at the first tap
  of the child, so a constant delay does not change its score. Test it on the Tab A9+.
- The rhythm tasks read the time of each beat and each tap from a monotonic clock
  (`MusicClock`, a `Stopwatch`). `BeatScheduler` computes the wait for each event again from the
  clock, so a late timer does not move the next beats (no drift).
- The pitch module does not judge the timing, so it needs no calibration.

#### 13.2.9 Progress

- `ProfileProgress` format 4 adds `music_modules` (one JSON record for each module, for example
  `{"mastered": true, "hl_level": 2, "hl_recent": [[4, 1], ...], "l2_passed": 1,
  "task_levels": {"contour": 1}}` for pitch and `{"mastered": false, "best_tap_ratio": 0.875,
  "echo_recent": [1, 0, 1], "task_levels": {"echo": 1}}` for rhythm) and
  `music_instrument` (the ID of the last instrument). A record of format 1, 2, or 3 gets no music
  data.
- The modules 3 to 7 keep a `ModuleRecord` (see "The shared parts of the modules 3 to 7"). The
  capstone keeps its themes (13.2.17). These records do not change the format.
- "Reset progress" and a delete of the profile also remove the music data.

#### 13.2.10 Phases

| Phase | Content |
|-------|---------|
| 1 | Done: the menu with the graph states, the instrument library and the picker, the MIDI service and the SoundFont, the pitch staircase, "Higher or lower?" with its adaptation, the music data in the progress. |
| 2 | Done: the pitch module complete: "Hear it" (the elevator, the bear and the bird), the step sequence of the staircase, "Higher or lower?" with "=", "Up, down, or same?", "Find my note", "Same tune?", "Play it back", mastery, attempt events, stars, and the instrument pictures. |
| 3 | Done: Rhythm (13.2.11), Timbre (13.2.12), Dynamics (13.2.13). |
| 4 | Done: Melody (13.2.14), Harmony (13.2.15), Form (13.2.16). |
| 5 | Done: the capstone, compose a theme (13.2.17), and the events for the tutor (13.2.18). |

#### 13.2.11 Module 2: rhythm

- **Hear it.** Four demonstrations on the drum channel:
  - The bouncing ball: the ball touches the floor on each of 8 beats, with a click.
  - The turtle and the rabbit: the turtle plays a pattern at 70 BPM, then the rabbit plays the
    same pattern at 150 BPM. The blocks of the pattern light up with each note.
  - Long and short: a pattern plays, and its notes show as long and short felt blocks. Then the
    voice says "A note of one beat is ta. Two short notes are ti-ti. Say it with me:", says the
    syllables of the pattern, and the pattern plays again.
  - Move to the beat (`moves`, `move_beats`): the beat plays 8 clicks for each move, and the
    voice asks the child to clap, to pat the knees, to march, and to stamp. A felt picture of
    the move pulses on each beat. Reason: Orff body percussion and Dalcroze movement. The body
    keeps the steady beat before an instrument does.
- **The rhythm syllables** (`syllables` in the data): the Kodály syllables "טָה" (a quarter
  note), "טִי" (an eighth note, "טִי-טִי" for two), "טָה-אָה" (a half note), and "הָס" (a rest).
  The blocks of "Hear it", "Which blocks match?", "Echo me", and "A rhythm for the dragon" show
  them. In "Echo me", after a wrong answer, the voice says the syllables of the pattern after
  it plays again. We did not find a primary source for the Hebrew spelling in Israeli classes, so
  the syllables are data.
- **Play with it: the Beat Grid.** A sequencer of one bar with 8 steps (eighths) and 3 rows. The
  rows play the drums on channel 10 (hi-hat, snare, kick) or, after a tap on "My instrument",
  three notes of the instrument of the child. A tap on a cell plays its sound at once. The tempo
  dial goes from the turtle (70 BPM) to the rabbit (160 BPM). Each bar starts at the end of the
  bar before it, from the monotonic clock.
- **Show it.**
  - "Which blocks match?" (L1): a pattern plays. The child selects the one of 3 block pictures
    that matches it. The other pictures have 3, then 2, then 1 change.
  - "Faster or slower?" (L1): the same pattern plays two times. The child selects the rabbit
    (faster) or the turtle (slower). The tempo ratio gets smaller: 1.6, 1.35, then 1.2.
  - "Tap the beat" (L2): 4 count-in clicks (accent), then 8 beats. The child taps the drum on each
    beat. A beat is a hit if a tap is in the window: ±150 ms at the start, down to ±80 ms with
    success. A run passes with 80% of the beats or more.
  - "Echo me" (L2): the game plays a pattern of 4 beats. Then the child taps it back. The
    patterns start with quarter and half notes, then eighths, then rests. An echo is correct if
    each note has a tap in ±160 ms and there are no extra taps.
  - "A rhythm for the dragon" (L3): the child adds long and short blocks to a bar of 8 eighths.
    The rhythm must fill the bar and have at least one long note and one short note. The dragon
    dances while the rhythm plays.
  - "Drum check": the latency calibration (section 13.2.8). It opens by itself before the first
    "Tap the beat" on a device.
- **Mastery.** One run of "Tap the beat" with 80% or more of the beats in the window, and 4 of the
  last 5 "Echo me" answers correct.
- **Adaptation and wrong answers.** The same ladder as pitch (2 correct answers in a row up, 2
  misses in a row down). A wrong answer gets a gentle line, the pattern again with the correct
  picture marked, and a "try again" button.
- The numbers are in `curriculum/music/rhythm.yaml` (`RhythmConfig.parse`). The scoring is pure
  Dart (`logic/rhythm.dart`) with unit tests that use fake times.

#### 13.2.12 Module 3: timbre

Timbre ("צבע הצליל") is the color of a sound: each instrument sounds different, also when it plays
the same notes. In each demonstration and question, the notes, the velocity, and the lengths stay
the same. Only the instrument changes.

- **Hear it.** Four demonstrations on channel 4:
  - The instrument parade: the same short tune with one instrument of each family. The card of
    the instrument that sounds grows and lights up.
  - A family of instruments: the same tune with each instrument of one family. Each tap shows
    the next family.
  - One note: the very same note with three instruments.
  - The animal orchestra (`story`): a short story. Each animal has its own instrument and its
    own tune: the bird is the flute, the cat is the clarinet, the rabbit is the xylophone, the
    frog is the pizzicato strings, the turtle is the cello, and the bear is the tuba. The voice
    speaks the line of each animal (data), then the instrument plays its tune, the animal grows,
    and the card of the instrument shows under it. Reason: teachers use "Peter and the Wolf"
    and "Carnival of the Animals" to teach the instruments. We use only the idea; the tunes are
    our own. This demonstration is a listening story, so the tune also changes. The other
    demonstrations change only the instrument.
- **Play with it: the instrument board.** The cards of all the instruments and six felt keys. A
  tap on a card selects the instrument and speaks its name. A key plays its note at once (on the
  pointer down), moved by octaves into the range of the instrument.
- **Show it.** In a question, the picture of the instrument does not pop in, because the picture
  gives the answer. The card of the answer gets a mark after the answer.
  - "Which instrument?" (L1, `which_instrument`): a tune plays. The child selects its instrument
    card. The cards are of different families. The ladder adds cards: 2, 3, then 4.
  - "Same instrument?" (L1, `same_instrument`): the tune plays two times. The child answers "the
    same instrument" or "another instrument". About 40% of the questions use the same
    instrument. The other instrument is of another family at the first steps, and of the same
    family at the last step.
  - "Which family?" (L1, `which_family`): an instrument plays. The child selects the card of its
    family: 2, 3, then 4 family cards.
  - "Find the instrument" (L2, `match_sound`): a hidden instrument plays the tune. Each tap on a
    card plays the tune with that instrument. "Check" gives the answer. The ladder adds cards: 3,
    4, then 6. After a wrong answer, the hidden instrument plays, then the correct card.
  - "The small orchestra" (L3, `parade`): a tune has three parts. A tap on a part gives it the
    next instrument and plays the part. The child gives each part an instrument of a different
    family. "Done" plays the orchestra, then checks the rule. A voice line tells what is missing
    (an empty part, or two instruments of the same family).
- **Mastery.** 8 of the last 10 "Which instrument?" answers are correct with 3 cards or more
  (step 1 or more), and one correct first answer of "Find the instrument".
- **Adaptation and wrong answers.** The same ladder as rhythm (2 correct answers in a row up, 2
  misses in a row down). A wrong answer gets a gentle line, the sound again, and a mark on the
  correct card. Only the first answer to a question counts.
- The numbers and the instrument lists are in `curriculum/music/timbre.yaml`
  (`TimbreConfig.parse`). The questions are pure Dart (`logic/timbre.dart`). The instruments are
  IDs of `instruments.yaml`. A test checks that each ID is in the library.

#### 13.2.13 Module 4: dynamics

Dynamics ("חזק וחלש") is the loudness of the music. The loudness of a note is its MIDI velocity.
The swell of a long note uses the expression controller (CC11). In each demonstration and
question, the notes stay the same. Only the loudness changes. The questions use the grand piano
of the data (`task_instrument`), because its velocity layers make the difference clear. "Play with
it" uses the instrument of the child.

- **Hear it.** Four demonstrations on channel 4:
  - The bear and the chick: the bear plays a short tune loud (velocity 115), then the chick plays
    the same tune soft (velocity 35).
  - Louder and softer: one note repeats 8 times. It gets louder, then softer. A felt circle grows
    and gets smaller with the loudness.
  - A swelling note: one long note. Its expression (CC11) goes from 15 to 127 and back in 3
    seconds. At the end, the expression goes back to 127.
  - The surprise (`surprise`): the theme of the slow movement of the "Surprise" symphony of
    Haydn (No. 94, 1791) plays soft (piano), then again softer, and its last note is a sudden
    loud chord (forte). The voice says that soft is "piano" and loud is "forte". The lines of
    the bear and the chick also name forte and piano. Reason: the Israeli curriculum for grades
    1 and 2 names piano and forte, and teachers use this symphony to teach them.
- **Play with it: the loudness toy.** A big slider from the chick (soft) to the bear (loud), six
  keys, and a "long note" pad. A key plays at once with the velocity of the slider (20 to 127).
  While the child holds the pad, the slider changes the expression (CC11) of the note at once.
  When the screen closes, the expression goes back to 127.
- **Show it.**
  - "Which is louder?" (L1, `loud_soft`): the tune plays two times. The child selects 1 or 2.
    The difference of the velocities gets smaller: 80, 60, 40, then 28. After the answer, the two
    circles show the two loudness levels.
  - "Louder or softer?" (L1, `louder_softer`): one note repeats 5 times. The child selects
    "louder", "softer", or (from step 1) "the same". Bar pictures show each answer. The change
    gets smaller: 90, 60, then 40.
  - "Find the loud note" (L1, `accent`): 4 notes, one of them louder. The child taps its
    number. The extra velocity gets smaller: 60, 40, then 25.
  - "Match the loudness" (L2, `match_level`): a note plays at one level. The child tries the
    loudness buttons (each tap plays its level), then taps "Check". The ladder adds levels: 2,
    3, then 4.
  - "The loudness hill" (L3, `hill`): a tune of 6 notes. A tap on a note gives it the next of
    three loudness steps and plays it. The tune must get louder to a top, then softer (at least
    one step up, at least one step down, and no dip). A voice line tells what is missing.
- **Mastery.** 8 of the last 10 "Which is louder?" answers are correct at step 2 or more (a
  difference of 40 or less), and one correct first answer of "Match the loudness".
- **Adaptation and wrong answers.** The same as timbre.
- **CC11.** `flutter_midi_pro` sends a control change on Android (FluidSynth, `fluid_synth_cc`)
  and on macOS (`AVAudioUnitSampler.sendController`). Thus the app uses CC11 for the swell and
  the held note, and the velocity for the other notes. Test the swell on the Tab A9+.
- The numbers are in `curriculum/music/dynamics.yaml` (`DynamicsConfig.parse`). The questions and
  the check of the hill are pure Dart (`logic/dynamics.dart`).

#### 13.2.14 Module 5: melody

A melody ("מנגינה") joins pitch and rhythm: notes of different heights, each with a length. The
module needs Pitch and Rhythm. All the sound uses the instrument of the child on channel 1. The
melodies move by octaves into the range of the instrument. The main picture is the piano roll of
a music program (`MelodyRoll`, `ui/melody_roll.dart`): one felt block for each note, the height
is the pitch and the width is the length, always left to right.

- **Hear it.** Three demonstrations:
  - The rhythm joins: the same notes, first all of the same length, then with a rhythm. Two piano
    rolls show the two plays (only the widths change).
  - The notes join: the same rhythm, first on one note, then with the notes (only the heights
    change).
  - The melody draws a line: a tune goes up, then down, like a hill. Each block lights up when
    its note plays.
- **Play with it: the melody maker.** A grid of 8 eighth notes (the columns) and the 6 steps of a
  pentatonic scale (the rows, C D E G A C). A tap on a cell puts a note there and plays it. A
  second tap removes it. An empty column after a note holds the note, so the note gets long. An
  empty column at the start is a silence. "Play" plays the bar in a loop, with a marker on the
  column.
- **Show it.**
  - "Which line?" (L1, `melody_contour`): a tune plays. The child selects the line of its shape:
    up, down, a hill, or a valley. The ladder: 4 notes and 2 shapes, 5 notes and 3 shapes, then 6
    notes and 4 shapes. After the answer, the piano roll of the tune shows.
  - "What changed?" (L1, `what_changed`): the tune plays two times. The child selects "the
    rhythm", "the notes", or (from step 1) "nothing". A change of the rhythm swaps the lengths
    of two neighbor notes. A change of the notes moves one note by 5, then 3, then 2 semitones.
    After the answer, the two piano rolls show the change.
  - "Which picture?" (L1, `which_tune`): a tune plays. The child selects its piano roll. The
    ladder: 2 pictures with 2 changes, 3 pictures with 2 changes, then 3 pictures with 1 change.
  - "Finish the tune" (L2, `finish_tune`): a tune plays with no last note. The picture shows a
    "?" in the place of the last note. Each tap on a step plays the tune with that ending and
    shows it. "Check" gives the answer. The correct ending is the home note. The ladder adds
    choices: 2, 3, then 4.
  - "My melody" (L3, `make_tune`): one bar of 8 slots. A tap on a slot gives it the next step
    (a slot after the first can also hold the note before it). The tune must start and end on
    the home note (the lowest step), use 3 different notes or more, and have a long note and a
    short note. A voice line tells what is missing.
- **Mastery.** 8 of the last 10 "Which line?" answers are correct at step 1 or more, and one
  correct first answer of "Finish the tune".
- **Adaptation and wrong answers.** The same as timbre.
- The numbers and the tunes are in `curriculum/music/melody.yaml` (`MelodyConfig.parse`). The
  questions are pure Dart (`logic/melody.dart`, `logic/tune.dart`).

#### 13.2.15 Module 6: harmony

Harmony ("הרמוניה") is notes together: a chord, and a bass under a tune. The module needs
Melody. The chords play on channel 2 with the grand piano, and the bass on channel 3 with the
cello (`chord_instrument` and `bass_instrument` in the data). The tune plays with the instrument
of the child on channel 1. The SoundFont needs no new instrument. The four chord pads are data:
the home chord (C, "דו"), F ("פה"), G ("סול"), and A minor ("לה"), each with its notes, its bass
note, its color, and its name. The song is "Ode to Joy" (Beethoven, 1824, public domain), with a
chord for each bar.

- **Hear it.** Four demonstrations:
  - One and together: one note, then a chord.
  - The drone (`drone`, `drone_tune`): do and sol together (a bordun) on the cello, then a
    pentatonic tune with the instrument of the child over the drone. Reason: in Orff teaching,
    the bordun is the first harmony, before the chords.
  - Happy and sad: a major chord (a sun), then the minor chord on the same root (a cloud). Only
    one note changes.
  - A bass under the tune: the first 4 bars of the song alone (a bird), then with the chords and
    the bass (a bird and a bear).
- **Play with it: the chord pads.** Four big felt pads. A pad plays its chord at once (on the
  pointer down), and its bass if "Bass" is on. "The tune" plays the song with the instrument of
  the child, so the child can play chords with it.
- **Show it.**
  - "One or many?" (L1, `one_or_many`): one note, or a chord. The ladder: a wide chord, a close
    chord, then two notes. One note is a note of the chord.
  - "Happy or sad?" (L1, `major_minor`): a major or a minor chord on a random root. The chord
    gets shorter: 1.8, 1.2, then 0.7 seconds.
  - "Same chord?" (L1, `same_chord`): two chords. About 40% are the same. The other chord has
    its root 7, then 5 semitones away, and at the last step the same root in the other mode.
  - "Find the chord" (L2, `match_chord`): a bar of a tune plays with its chord and bass. The
    notes of each bar are notes of its chord only (the parser checks it). Each tap on a pad plays
    the bar with that chord. "Check" gives the answer. The wrong pads do not have all the notes
    of the bar. The ladder adds pads: 2, 3, then 4.
  - "Chords for a song" (L3, `chord_song`): the last 4 bars of the song. A tap on a bar gives it
    the next chord and plays the bar with it. A chord fits a bar if the notes of the chord sound
    for half of the bar or more. The last bar must have the home chord. A voice line tells what
    is missing.
- **Mastery.** 8 of the last 10 "Happy or sad?" answers are correct at step 1 or more, and one
  correct first answer of "Find the chord".
- **Adaptation and wrong answers.** The same as timbre.
- The numbers, the chords, and the song are in `curriculum/music/harmony.yaml`
  (`HarmonyConfig.parse`). The questions and the checks are pure Dart (`logic/harmony.dart`).

#### 13.2.16 Module 7: form

Form ("מבנה") is the plan of a piece: parts that repeat and parts that change. The module needs
Melody (Rhythm is recommended). A part is a phrase of one bar (8 eighths). Each phrase has a felt
shape and a color (circle, square, triangle, diamond), so the plan shows as a row of shapes: the
same shape is the same phrase. A plan in the data is a text of letters, for example `aba`. The
game gives a random different phrase to each letter. The phrases play with the instrument of the
child on channel 1.

- **Hear it.** Four demonstrations:
  - Same and new: a phrase, the same phrase again, then a new phrase. Each shape lights up when
    its phrase plays.
  - The sandwich: a phrase, a new phrase, then the first phrase again (ABA).
  - The rondo (`rondo`): circle, square, circle, triangle, circle (ABACA). The first phrase
    comes home again and again. Reason: the Israeli curriculum for grades 1 and 2 names AB, ABA,
    and the rondo.
  - Question and answer: a phrase that ends up in the air (a "?"), then a phrase that ends at the
    home note (a house).
- **Play with it: the form blocks.** A palette of the 4 shapes and a row of 6 places. A tap on a
  shape plays its phrase and selects it. A tap on a place puts the selected phrase there, or
  takes it away. "Play" plays the row, and each place lights up with its phrase.
- **Show it.**
  - "Same or new?" (L1, `same_new`): two phrases. The child answers "the same" or "new". About
    40% are the same. The other phrase is another phrase at step 0, then the same phrase with 2
    changed notes, then with 1 changed note.
  - "Which plan?" (L1, `which_form`): some phrases play. The child selects the row of shapes of
    the plan. The ladder: AB or AA, then AAB, ABA, or ABB, then AABA, ABAB, or ABBA, then
    ABACA (the rondo), ABABA, or ABCBA.
  - "Question or answer?" (L1, `question_answer`): one phrase. The child answers "a question"
    (it ends up in the air) or "an answer" (it ends at the home note). The last note gets
    shorter: 6, 4, then 2 eighths.
  - "Finish the song" (L2, `finish_form`): a plan plays with no last phrase (ABA, ABAB, AABA, or
    ABCA). The last letter is always an earlier letter, so the answer is a repeat. Each tap on a
    shape plays the plan with that ending and shows it. "Check" gives the answer. The ladder adds
    shapes: 2, then 3.
  - "Build a song" (L3, `build_form`): 4 places. A tap on a place gives it the next phrase and
    plays it. The song must start and end with the same phrase (a repeat), and have 2 different
    phrases or more (a contrast). A voice line tells what is missing.
- **Mastery.** 8 of the last 10 "Which plan?" answers are correct at step 1 or more, and one
  correct first answer of "Finish the song".
- **Adaptation and wrong answers.** The same as timbre.
- The numbers, the phrases, and the plans are in `curriculum/music/form.yaml`
  (`FormConfig.parse`). The questions and the check are pure Dart (`logic/form.dart`).

#### 13.2.17 The capstone: compose a theme

The capstone ("מלחינים מנגינה") needs Harmony, Form, Timbre, and Dynamics. The child composes a
short theme from the blocks of the modules, then plays it. It is one screen with no tasks and no
levels. It is small on purpose: the full music-making screen (instrument by instrument, track by
track) is memento 5, and it is not built now.

- **The choices.** Each row has a label (a tap speaks it) and some chips:
  - the instrument (the picker of 13.2.6);
  - the first part (A): 3 bars of a melody, each one shown as a small piano roll;
  - the second part (B): 3 bars that are a contrast to A;
  - the plan: AB, ABA, AABA, or ABAB, as a row of felt shapes (form);
  - the drums: no drums, a march, or a dance (rhythm);
  - the loudness: soft, medium, loud, or louder and louder (dynamics);
  - the chords: on or off (harmony). The chords play on a piano (channel 2) and the bass on a
    cello (channel 3). Each part has its own chord and bass note in the data.
  A tap on a part plays it. A tap on a drum rhythm or a loudness speaks its name.
- **Play.** "Play my melody" plays the theme bar by bar on a grid of eighth notes: the melody on
  channel 1, the chords and the bass, and the drums on channel 10. The shapes of the plan light
  up bar by bar. "Hear an example" plays the example theme of the data with its own instrument.
- **Save.** "Save" plays the theme first if the child did not play it after the last change.
  Then it keeps the theme in the record of the capstone (the newest 10 themes), gives one star,
  speaks a compliment, and sends the event `music_theme`. The first saved theme masters the
  capstone. There is no wrong answer in the capstone.
- **Record.** `{"mastered": true, "themes": [{"instrument": "flute", "part_a": "a1", "part_b":
  "b2", "form": "aba", "groove": "march", "dynamic": "grow", "harmony": true}, ...]}` in
  `music_modules["capstone"]`. The progress format does not change.
- The parts, the plans, the drum rhythms, the loudness levels, and the example are in
  `curriculum/music/capstone.yaml` (`CapstoneConfig.parse`, `logic/capstone.dart`).

#### 13.2.18 The events for the tutor

The music lab sends two event types on the game event bus. The events have the random profile
ID and never the name of the child.

- `music_attempt` (each module, each counted answer): `{module, level, taskType, difficulty,
  correct, responseTimeMs, timestamp}`. Only the first answer to a question counts. An L3 task
  sends one event for the first "Done" of each creation (difficulty 0, level 3).
- `music_theme` (the capstone, each saved theme): `{module: "capstone", instrument, partA,
  partB, form, groove, dynamic, harmony, bars, first, timestamp}`. `first` is true for the first
  theme of the child.

The event gate of the tutor (`tools/tutor_mcp/event_gate.yaml`, milestone M8) does not exist
yet. When M8 adds it, the proposal is: `forward` for `music_theme` and `log` for
`music_attempt`.

**The shared parts of the modules 3 to 7.** Timbre, dynamics, melody, harmony, and form use the
same parts:

- `ModuleRecord` (`logic/module_rules.dart`): the record of the module in `music_modules`, for
  example `{"mastered": false, "recent": [[2, 1], [1, 0]], "passed": ["match_sound"],
  "task_levels": {"which_instrument": 2}}`. `recent` keeps the first answers of the task of the
  mastery rule (the step and the result). `passed` keeps the tasks that the child passed. The
  progress format does not change (version 4), because `music_modules` keeps a free map for each
  module.
- `AdaptiveRule` and `MasteryRule`: the sections `adaptive` and `mastery` of each data file. The
  mastery rule gives the task, the window, the number of correct answers, the lowest step, and the
  tasks of which one must be passed.
- `ChoiceTaskScreen` (`ui/choice_task.dart`): the generic screen of an L1 or L2 task. The child
  hears a question and selects a picture. A task with "Check" (an L2 task) plays each picture on
  a tap and takes the answer from the "Check" button.
- `SlotTaskScreen` (`ui/slot_task.dart`): the generic screen of an L3 task. The child fills a
  row of slots, plays them, and taps "Done". The first "Done" of each creation counts.
- `DemoScreen` (`ui/demo_screen.dart`): the generic "Hear it" screen.
- `MusicYamlReader` (`logic/music_yaml_reader.dart`): reads the data and collects all the errors
  for one `MusicDataException`. A tune in the data is a list of `[MIDI key, length in eighth
  notes]`.

## 14. Non-goals, privacy, and accessibility

### 14.1 Non-goals for v1

- iOS, Windows, and web versions.
- A store release (Google Play or Mac App Store), and signing and notarization of the macOS app.
- Online play, leaderboards, and cloud sync.
- Accounts and in-app purchases.
- Speech recognition of the answers of the child.
- A voice model in the app or on the hub (see 3.5).
- A direct Claude API client in the app (see 8.10).
- Multiplication and division in cross math.
- The potato dance (13.1).

### 14.2 Privacy and network

- No accounts and no sign-in.
- No ads, no analytics, and no crash reports that leave the device.
- All profile and progress data stays on the device. With the hub, a copy goes to the Mac of the
  family over the LAN.
- The app does not record audio and does not use the camera.
- Network by default: none. When the parent turns on the hub or the tutor, the app uses the LAN to
  the paired hub only.
- Internet: the app does not use the internet. Only the later direct API option (8.10) needs the
  internet, and only when the parent turns it on.
- In v1, the tutor data goes to Anthropic through the Claude Code session on the Mac (see 8.11).
  Only the events that the gate forwards go to Claude Code.
- Android requires the `INTERNET` permission at install time for any network use, LAN included. A
  test checks that the app makes no network call when the hub and the tutor are off.
- On macOS, the app sandbox needs the network client entitlement for the hub connection, and the
  local network usage description.

### 14.3 Accessibility

- Large touch targets (at least 64 × 64 dp in the child UI).
- High contrast colors. Color is never the only signal.
- Voice for all child text.
- No flashing animation. A setting reduces the animation.
- Mouse and keyboard on macOS. Touch on Android.

## 15. Milestones

| # | Milestone | Result |
|---|-----------|--------|
| M0 | Brief approved | Done (draft 5). Git repository and public GitHub repository. |
| M1 | Project skeleton | Done. Flutter project, RTL shell, l10n with gender forms, CI for macOS and Android, MIT license, asset license check, secret check. Local unsigned macOS build. |
| M2 | Voice | Done, except the test on the Tab A9+ (pending). `core/tts` over `flutter_tts`, first-run voice check on both platforms, Hebrew number words, geresh fix, speech of math expressions. Carmit speaks on macOS. |
| M3 | Curriculum and puzzle logic | Done. Skill and level loader with validation (`lib/core/curriculum/`), 8 skills and 6 levels in `curriculum/`, cross-math generator (mixed `+` and `−`, grid shapes `l2`, `u3`, `grid4`, `grid6`) and solver, unit tests (one solution, skill rules). No UI. |
| M4 | Cross-math UI | Done, except the test on the Tab A9+ (pending). Grid, `MathExpression`, number pad, keyboard, check at each cell, voice reading, hints, the feedback table of 5.8 (the sounds are placeholders until M6; the sticker, break, and tutor rows come with M5, M6, and M8), the next grid with a minimal level rule, game events to the log. After the first try by the user: crossword grids with 10–15 equations and the maximal removal of numbers, the check without "OK", and full screen. |
| M5 | Profiles and settings | In progress. Done: one star for each correct cell with the star flight to the counter, the stored progress of each profile (level, stars, statistics of each skill, grid results; versioned JSON), the rules-based adaptation (section 7.2, thresholds in `curriculum/adaptation.yaml`), level 0 for a new profile, resume at the saved level, a progress view with a reset in the settings, real child profiles (section 6: name, gender, grade, random ID, first-run screen, profile list, profile switcher, greeting by name, migration of the stub progress), and the star count on the home screen. The parent gate was removed (it did not work well on a Mac); a gate is a later option. Also done: the soft time limit (section 7.4: the session length for each profile, default 20 minutes from `curriculum/time_limit.yaml`, the play time in all the games, the break screen, the events, profile format 2), the voice volume and speed (5.11), and the level choice of the parent. Later: the skills on or off, the hint setting, the no-reading mode, the music and effect volumes (M6), the theme (M6), the tutor (M8), and the test on the Tab A9+. |
| M6 | Theme and audio | Style guide and asset pipeline (phase 1), felt unicorn theme with colors and textures only (AI images with FLUX.1 [schnell], reviewed, recorded in `LICENSES.md`), music, "waiting" song, sound effects, ducking. |
| M7 | Family test 1 | Test with the child on the Mac and the tablet, with the rules only. Fix problems. |
| M8 | Hub and tutor | Hub service, mDNS discovery, pairing, WebSocket. `tools/tutor_mcp/` with the MCP tools, the event stream, and the event gate. Guidelines v1 (Claude draft, user review). Tutor bridge, handover with the 30-second wait and the "waiting" song, decision validator, tutor log. Progress backup on the hub. |
| M9 | Family test 2 and v1 | Test with the tutor and the hub. Estimate the API cost from the tutor log. Release v1 by side-load. |
| M5b | Star store and characters | Done. 7 character sprites from colored public-domain line art (section 9.7), the star store with the catalog as data (section 5.12), the balance (earned minus spent) and the owned items in the progress (format 3), the peeking character (section 5.13). |
| ML1 | Music lab, phase 1 | Done, except the test on the Tab A9+ (pending). Section 13.2: the music lab entry on the home screen, the menu with the learning graph (data and engine), the instrument library and the two-step picker, `core/midi` with `flutter_midi_pro` and the FluidR3 GM subset, the pitch staircase with the giant leap, "Higher or lower?" with its adaptation, the music data in the progress (format 4). Open: family pictures, the sound on the tablet. |
| ML2 | Music lab, phase 2 | Done, except the family pictures and the test on the Tab A9+. The pitch module complete (13.2.5): "Hear it", the four other tasks, the task list, mastery, the `music_attempt` events, and stars. |
| ML3 | Music lab, phases 3 to 5 | Done: Rhythm, Timbre, Dynamics, Melody, Harmony, Form, the capstone, and the tutor events (13.2.10 to 13.2.18). Done (2026-12-14): the activities like real music teaching (`docs/pedagogy/music_teaching.md`): sol and mi with the body, "Find my note" in the Kodály order with the note names, 20 tunes with rhythm and composer in "Play it back", move to the beat, the rhythm syllables, the animal orchestra, the Haydn surprise with piano and forte, the drone, and the rondo. Pending: the tests on the Tab A9+ (the sound, the latency, the tap timing, and CC11). |
| M5c | Smooth levels with × and : | Done, except the test on the Tab A9+. 12 levels in the research order (`docs/pedagogy/arithmetic_progression.md`): + and − to 10, to 20, through ten, tens and units, 2-digit with and without carry, × by 2, 5, 10, the table to 5 with :, the full table, + and − to 1,000, × and : with whole tens, 2-digit × and : 1-digit. The smooth position and the level mix (section 7.2, values in `curriculum/adaptation.yaml` version 2), equations of mixed levels in one grid, `×` and `:` in the skill data, the generator, the solver, the screen, and the voice, equal-jump hints for `×` and `:` (hints.md, 5.9), progress format 5 with the migration of the old levels, the position and the mix in the parent view. |
| Later | Theme phase 2 | Characters and animation layers from the AI tool. |

## 16. Open questions

No open questions for v1. The open questions for the potato dance are in 13.1. The open
decisions of the music lab are in the milestones (section 15).
