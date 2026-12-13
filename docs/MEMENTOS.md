# Mementos

This file keeps the notes ("mementos") that the user gives for later review or
implementation. A memento is not a plan and not a decision. Do not implement a memento before
the user approves it. When the user approves a memento, move the design to
[BRIEF.md](BRIEF.md) and change the status.

## Format of an entry

Each entry has these parts:

1. A number and a title (heading level 2: `## <number>. <title>`).
2. The date and the status. The status is `open`, `approved`, `done`, or `dropped`.
3. The idea: the words of the user, in short.
4. The proposal: design notes.
5. The fit with the current project: the parts of the brief and the code that it touches.
6. The open questions.

Add a new entry at the end of the file. Do not change the number of an entry.

---

## 1. Surprise rewards

- Date: 2026-12-12
- Status: `open`

**Idea.** "Every number of points gained, there should be a surprise that pops up, with
something nice."

**Proposal.**

- Trigger: a surprise comes each N stars that the child earns. The trigger uses the earned
  total (`stars`), not the balance. Thus a purchase in the store does not take a surprise back,
  and a surprise does not come again after a purchase.
- Data: N comes from a YAML file, for example `store/surprise.yaml`. The gap can grow, for
  example 15, 20, 25, 30, then 30 each time. A list of thresholds or a formula in the data
  can give this.
- Moment: a surprise never shows in the middle of a grid. It shows after the grid celebration,
  or on the home screen. If more than one surprise is due, the app gives them one at a time.
- Look: a felt gift box with stitches falls in and wiggles. The child taps the box. The box
  opens, and the prize jumps out with sparkles. Each effect is under about 1.5 seconds. With
  "reduce motion", the box fades in and opens with no jump.
- Voice: a voice line with the `male` and `female` forms, for example "הפתעה! מה יש בקופסה?"
  and "קיבלת מדבקה חדשה!". The lines go in `ui/feedback_lines.dart` and in the ARB files.
- The store: a prize is an exclusive item that the store does not sell. Thus the store keeps
  its value, and a surprise is special.
- Order: the same prize does not come again until the child has all the prizes. The order can
  be random or fixed in the data.
- Storage: the owned prizes go in `owned` of `ProfileProgress`, with a new type for each kind.
  The progress keeps the count of the given surprises (new progress format version). "Reset
  progress" also removes the prizes.
- Events: `surprise_given` (the prize ID, the type, the earned total). The event gate can
  forward it to the tutor.

Prize types (examples):

| Type | Example |
|------|---------|
| Sticker | A felt sticker for a sticker album (brief, 5.8 "new sticker"). |
| Exclusive character | A character that only a surprise gives. It peeks in (5.13). |
| Accessory or costume | A crown, wings, or a scarf for an owned character. |
| Background or frame | A felt background or a frame for the home screen. |
| Tune | A new tune in MIDI for the music lab (13.2.7). |
| Dance | A short dance of a character (sprite animation, light on the tablet). |
| Riddle or joke | A short riddle or joke. The voice speaks it. |
| Coloring page | A line drawing that the child can color in the app (later). |

Licenses: each prize asset must have CC0, CC-BY 4.0, OFL (fonts), or MIT (code) licenses, or be
our own art. Record each asset in the `LICENSES.md` of its folder. Never use brand characters,
also if a child colored them.

**Fit with the project.** The store catalog (`store/items/`, `StoreCatalog`), the star counter,
`ChubbyStar`, the peek (5.13), the music lab (13.2), the progress format (7.5), the events
(8.4), and the feedback rules (5.8).

**Open questions.**

1. Which value of N, and does the gap grow?
2. Does the child open the box at once, or keep it for later on the home screen?
3. Do we need a sticker album screen in the first version?
4. Is a riddle in the data (YAML with gender forms), or does the tutor give it?
5. Which prize types come first? Proposal: stickers and exclusive characters.

---

## 2. Dance game

- Date: 2026-12-12
- Status: `open`

**Idea.** "A dancing game, where the kid stands in front of the camera, and the game teaches a
dance."

**Proposal.**

- Pose estimation: the app finds the body points of the child on the device. Candidates are
  Google ML Kit pose detection and MediaPipe Pose Landmarker. Check the support on macOS and on
  Android in the implementation step. ML Kit has no macOS support at this time (to verify).
- Privacy: the camera frames never leave the device. The app never stores a frame. The app
  uses no network for this game (v1 rule). Only the scores and the events go to the progress.
- Permission: the app asks for the camera permission only when the child opens the game. A
  short text for the parent tells why. Without the permission, the game can work in a "trust
  mode" with no check.
- Performance: the Tab A9+ is an entry-level device. Use a low camera resolution, about 10 to
  15 analyzed frames each second, and a light model. Measure on the real tablet first.
- Teach a dance:
  1. A character shows a short move (2 to 4 seconds).
  2. The child copies the move.
  3. The game compares the pose of the child to the target pose, with a tolerance (angles of the
     joints, not exact positions).
  4. The moves grow into a sequence: move 1, then 1 + 2, then 1 + 2 + 3.
- Music: the tunes come from the MIDI of the music lab (13.2.7). The beat gives the time of
  each move.
- Data: the dance moves are YAML data (target angles, the time on the beat, the tolerance). A new
  dance needs no code change.
- Feedback: always positive. A move that is not near gets "almost, again together", never a
  red X or a lost point.
- Safety: the game asks for free space around the child. A screen asks an adult to check the
  space before the first dance. Moves stay on the spot (no jumps near furniture).

**Fit with the project.** This idea is near the "potato dance" (brief, 13.1). The questions
there (camera or trust, the character rig) apply here too. It uses the MIDI audio of the music
lab, the characters (9.7), the feedback rules (5.8), and the privacy rules (no network).

**Open questions.**

1. Which pose library works on Android and on macOS? Is the dance game Android-only?
2. Does the tablet keep a usable frame rate together with the music and the animation?
3. How does the child see the screen from 2 meters away (big shapes, voice)?
4. How do we make the target poses: record an adult (on the device, then keep only the angles),
   or write the angles by hand?
5. Is it one game with the potato dance, or two games?

---

## 3. Story game

- Date: 2026-12-12
- Status: `open`

**Idea.** "Help the kid write a story, explain the concepts of story telling, and show
examples, then ask questions to guide the kid in writing a story. An advanced version is to
write short stories with a concept or with a particular vocabulary."

**Proposal.**

- Concepts: the characters, the setting (where and when), the problem, the events, and the
  solution. A simple frame for small children: beginning, middle, end.
- Examples: short model stories. The voice reads each story aloud and points to each part (the
  character, the problem, the solution).
- Guiding questions: data in YAML, with gender forms. Examples: "מי הגיבור של הסיפור?", "איפה
  זה קורה?", "מה הבעיה?", "מה קרה אחר כך?", "איך זה נגמר?".
- Input for a child who cannot write well:
  - picture cards: the child selects a character, a place, a problem, and an end;
  - typing in Hebrew, for an older child;
  - dictation: speech-to-text is a new dependency. On-device recognition only, because of the
    privacy rules. Check the Hebrew support on each platform.
- The tutor: the app has no internet in v1. The tutor is a Claude Code session through the hub
  (brief, 8). A story game that needs an LLM depends on the tutor or on the later direct API
  option (8.10). The rule "the tutor never gets text that the child typed" (8.11) must change
  for this, with the consent of the parent.
- Scripted version (no tutor): the app asks the fixed questions and fills a story template from
  the answers and the picture cards. This version works fully without the tutor. The tutor can
  later add a free question or a suggestion.
- Advanced version: a theme ("friendship", "a lost thing") or a vocabulary list as data. The
  child uses each word, and the app marks each used word.
- Storage: the stories go in the profile on the device. They never leave the device in v1.
- Read back: the voice reads the full story of the child, with the child as the author.

**Fit with the project.** The voice (3), the gender forms (5.9), the no-reading mode (5.10),
the tutor and its privacy rules (8, 8.11), the progress storage (7.5), and the characters
(9.7, for picture cards).

**Open questions.**

1. Is the scripted version good enough without an LLM?
2. Does dictation in Hebrew work on the device on macOS and on the Tab A9+?
3. Can the tutor get the story text? If yes, what does the parent see and approve?
4. Do the picture cards need new art (license, our own art)?
5. Can the child print or export a story (for example, as a PDF for the family)?

---

## 4. Instruction games: recipe and quest

- Date: 2026-12-12
- Status: `open`

**Idea.** "A recipe game, where the kid follows instructions and makes a cake in the app or in
real life. Or wanders in a quest, following a list of directions."

**Proposal.** The core skill is to follow a sequence of instructions: listen, remember, and do
the steps in the correct order. The game has two variants.

- Recipe, in the app: the voice reads each step. The child drags the ingredients and the tools
  on a felt kitchen to measure, pour, mix, bake, and decorate. Links to math: count the eggs,
  measure with cups and spoons, and simple fractions ("חצי כוס").
- Recipe, in real life: a step-by-step mode with an adult. The voice reads one step, and the
  child taps "done" (big button) for the next step.
- Safety, before the first real recipe:
  - A screen tells the adult that an adult is always present.
  - The oven, the stove, and the knives are steps for the adult only. The app marks them.
  - Each recipe lists the allergens. The parent confirms the list.
- Photo of the result (option): the photo stays only on the device. The camera is a privacy
  question (see below).
- Quest, in the app: a felt map with a character. The directions are "ימינה", "שמאלה", "קדימה 3
  צעדים", "למעלה", "למטה". This trains right and left, a frequent confusion. The arrows of the
  map must agree with the words, and the RTL layout must not flip them.
- Quest, in real life: a home treasure hunt that a parent prepares. The parent writes or selects
  the clues and marks the hiding places in the app. The clues come as printed cards or as voice.
  There is no GPS and no network.
- Data: the recipes, the steps, the ingredients, the quantities, and the quests are YAML files
  with gender forms. A new recipe or quest needs no code change.
- Difficulty (levels in the data):
  1. The number of steps (2 to 8 or more).
  2. One step at a time, or all the steps at once (memory).
  3. Steps with a condition ("אם הבצק דביק, הוסיפי קמח").
- Voice: each step has a voice. A child who cannot read can play. The child can hear a step
  again at any time.
- Feedback: always positive. A step in the wrong order gets a gentle nudge ("רגע, מה בא קודם?").
  Each correct step gives one star (`ChubbyStar`). A full recipe or quest can give a surprise
  (memento 1).
- Events: `step_done`, `step_out_of_order`, `recipe_done`, `quest_done`. The event gate can
  forward them to the tutor. The tutor can suggest the next recipe or a harder level.

**Fit with the project.** Hebrew with gender forms (5.9), the no-reading mode (5.10), the
voice (3), data in YAML (4), the feedback and the stars (5.8, 5.12), the felt theme (9.2, new
kitchen and map art), the tutor and the events (8.4), and the privacy rules (14.2). The drag
animation must stay light on the Tab A9+.

**Open questions.**

1. Which variant comes first: the recipe in the app, or the quest in the app?
2. Is the real-life mode in v1? Who checks that an adult is present?
3. Does the app use the camera for a photo of the cake? Where does the photo stay?
4. How does the parent prepare a home quest: in the app, or with printed cards?
5. Does the recipe show a fraction as a picture, a word, or a number (½)?
6. Do the kitchen and the map need new felt art (FLUX, CC-BY 4.0)?

---

## 5. Music maker: tracks and instruments

- Date: 2026-12-13
- Status: `open`

**Idea.** "The aim of the sound lab games is to help kids understand how to make music on a
computer. All the play screens need to build towards that. The next level of these games would
be to unlock (and of course develop) a music-making UI that would let the kids make their own
music, instrument by instrument, track by track." The user wants only to register the concept
now. Do not implement it.

**Proposal.**

- Aim: each "Play with it" toy of the music lab teaches one part of the music maker. Thus the
  child knows each part before the music maker opens.
- Unlock: the music maker opens when the child masters the capstone (13.2.3). An option is to
  open it after all 7 modules, with the capstone as its first song.
- The path from the lab toys to the music maker:

| Lab toy | Part of the music maker that it teaches |
|---------|------------------------------------------|
| Instrument picker (13.2.6) | The instrument of a track. |
| Pitch staircase (13.2.5) | The notes of a melody track, in a scale. |
| Beat Grid (13.2.11) | The step grid and the drum track. |
| Melody Painter (Melody, planned) | The piano roll of the melody track. |
| Chord Blocks (Harmony, planned) | The chord track and the bass track. |
| Band Builder (planned) | More tracks together, mute and solo, the volume. |
| Song Builder (Form, planned) | The pattern blocks on the timeline, A/B sections. |

- The tracks: one track for each instrument. The first set is melody, chords, bass, and drums.
  Each track shows the picture of its instrument and speaks its name on a tap.
- The editor of a track: a step grid (as the Beat Grid), or a simple piano roll. The piano roll
  shows only the notes of one scale (for example C major or the pentatonic scale). Thus a
  wrong note cannot occur.
- The timeline: the child puts pattern blocks in a row, for example A A B A. A loop button plays
  the song again and again.
- The controls: mute and solo on each track, a volume slider on each track (velocity or CC7),
  and the tempo dial of the Beat Grid (the turtle and the rabbit).
- Playback: a marker moves over the grid and the timeline. The timing uses `MusicClock` and
  `BeatScheduler` (13.2.8), so there is no drift.
- MIDI: one channel for each track, from the channel plan of the lab (13.2.7). Melody on
  channel 1, chords on channel 2, bass on channel 3, drums on channel 10. More tracks use the
  free channels (5 to 9, 11 to 15).
- Export: the app writes a Standard MIDI File (SMF, format 1, one MIDI track for each track).
  The song stays in the profile on the device (new progress format version). "Reset progress"
  and a delete of the profile also remove the songs.
- Reuse: each creation of the lab becomes a pattern block in the library of the child. Examples:
  a going-up tune (pitch L3), a Beat Grid bar, a rhythm for the dragon (rhythm L3), and the
  capstone theme.
- Feedback: always positive (5.8). The app praises a new block, a new track, and a full song.
  There is no right or wrong in the music maker. Each effect is under about 1.5 seconds.
- Voice: each button, track, and instrument has a voice. Big pictures and colors replace text,
  so a child who cannot read can make a song (5.10).
- The tablet: keep the drawing light (one moving marker, no heavy animation). Measure the number
  of notes at the same time on the Tab A9+, because FluidSynth uses the CPU.
- Events: `song_saved`, `track_added`, `song_exported`. The event gate (`event_gate.yaml`) can
  forward them. The tutor gets only the counts (tracks, blocks, length), never the name.

**Fit with the project.** The music lab (13.2): the learning graph (13.2.3), the instrument
library (13.2.6), the MIDI service and the channel plan (13.2.7), the clock and the latency
(13.2.8), the progress (13.2.9), and the phases (13.2.10, a new phase after phase 5). Also the
feedback rules (5.8), the no-reading mode (5.10), the events and the tutor (8.4), and the
privacy rules (14.2). Melody Painter, Chord Blocks, Band Builder, and Song Builder are not in
the brief yet. Their design must agree with this memento.

**Open questions.**

1. How many tracks: the 4 fixed tracks, or more (up to the free MIDI channels)?
2. A piano roll, or only step grids? Which scales can the child select?
3. Can the child share a song with the family? How, with no internet in v1 (the hub, a file)?
4. Which export target: a MIDI file only, or also an audio file (WAV) that any player can play?
5. Is the unlock the capstone only, or all the modules?
6. What is the maximum length of a song (bars, blocks) on the Tab A9+?
7. Does a song give stars, or is the music maker free play with no stars?
