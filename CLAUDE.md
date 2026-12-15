# Anastasia

Anastasia is a set of educational games for kids. Anastasia is the project name and the code
name. The app name that the user sees is "Home School" (English, the same text on all platforms):
the Android launcher label, the macOS `PRODUCT_NAME` (`Home School.app`), and `appTitle` in the
ARB files. The app ID, the Dart package name, the channel names, and the copyright holder
"Anastasia project" do not change. The first game is "cross math", a crossword puzzle of
arithmetic expressions (`+`, `−`, `×`, `:`). The full brief is in
[docs/BRIEF.md](docs/BRIEF.md). Read it before you start a task.

## Status

M0 (brief), M1 (project skeleton), M2 (voice), M3 (curriculum and puzzle logic), and M4
(cross-math UI) are done. The tests of M2 and M4 on the Tab A9+ are pending: no tablet was
connected. M5 (profiles and settings) is in progress: the stars, the stored progress, the
adaptation, the child profiles, the soft time limit, the voice settings, and the level choice are
done (see below). The smooth levels with `×` and `:` (12 levels, a level mix, progress format 5)
are done (see "Smooth levels" below). The skills on or off, the hint setting, and the no-reading mode are not built. The star store with 7 characters and the
peeking character are done (see below). Game 2, the music lab, has all its phases (brief, section 13.2;
see below): the menu, the instrument picker, the MIDI service, the 7 modules, and the capstone
are done. The tests of the music lab on the Tab A9+ are pending.

The M1 skeleton has the RTL app shell, the l10n with gender forms, a `MathExpression` stub,
widget tests, CI, the asset license check, and the secret check. There is no game logic yet.

M2 added `lib/core/tts/` (the voice service, the Hebrew number words, the geresh fix, the speech
of math expressions), the first-run voice check screen, a "test voice" button in the settings
placeholder, and the spoken greeting on the home screen.

M3 added the curriculum data (`curriculum/skills/`, `curriculum/levels/`), the loader and the
validation (`lib/core/curriculum/`), and the cross-math logic (`lib/games/cross_math/logic/`):
the layout, the puzzle model, the generator, and the solver. The logic is pure Dart.

M4 added the game screen (`lib/games/cross_math/cross_math_screen.dart` and `ui/`): the LTR
grid, the number pad, the keyboard on macOS, the check of each cell, the stepped hints, the
voice reading of the equations, and the feedback of each action (brief, 5.8). The pure Dart
round state is in `logic/round.dart` and `logic/hints.dart`. M4 also added:

- `lib/core/events/`: the game event bus. The app logs each event (`[game_event] {...}`). M8
  sends the events to the tutor.
- `lib/core/audio/`: the `SoundEffects` interface. The app uses `SilentSoundEffects` until M6
  adds the theme sounds. The game already calls `play` at each feedback event.
- `lib/core/adapt/`: `GridResult`. M5 replaced the minimal `LevelRules` with
  `AdaptationRules` (see below).

After the first try by the user, the game changed (brief, 5.1 to 5.4.1):

- A grid is a crossword of 10 to 15 equations (`logic/layout.dart`,
  `logic/layout_generator.dart`). Each grid has a new layout from the seed.
- The generator fills the full solution, then removes as many numbers as possible. A blank stays
  only if the solver (one blank in an equation, again and again) fills all the blanks.
- No equation comes two times in one grid (`equationKey` in `logic/puzzle.dart`). A commuted
  addition (`25 + 34 = 59`, `34 + 25 = 59`) is the same equation. A fact family with a different
  operation (`59 − 34 = 25`) is permitted. The fill search refuses a repeated equation.
- The game accepts a correct number at once, with no "OK". A wrong number gets its response
  when it has as many digits as the correct number.
- The game uses the full screen: a maximized window on macOS (`MainFlutterWindow.swift`),
  immersive landscape on Android (`main.dart`, `AndroidManifest.xml`). The game screen has no
  app bar. The board scales to the free space (`boardUnits` in `ui/grid_board.dart`).

M5 (first part) added:

- Stars: one star for each correct cell. `ChubbyStar` (`lib/core/ui/chubby_star.dart`) paints a
  chubby felt star in the `accent` color of the theme, with stitches and a face. `StarFlights`
  (`lib/core/ui/star_flight.dart`) flies each star in the `Overlay`, from the global position of
  the cell to the star of the counter (about 1 second). The counter goes up when the star
  arrives. With "reduce motion", there is no flight.
- `lib/core/progress/`: `ProfileProgress` (the level, the stars, the statistics of each skill,
  the grid results; versioned JSON) and `ProgressRepository` (the shared preferences, one key for
  each profile; `MemoryProgressRepository` for tests). `ProgressScope` gives the repository. The
  game saves after each answer, each wrong try, each hint, and each grid.
- `lib/core/adapt/adaptation_rules.dart`: the rules engine (brief, 7.2). See "Smooth levels"
  below. Inside a level, it gives more weight to the skills that are hard for the child. The
  values are in `curriculum/adaptation.yaml`. The rules are pure Dart.
- A new profile starts at `level_00` (step 0, + and − to 10). The game continues at the saved
  position after a restart.
- The progress view in the settings screen (`lib/core/settings/progress_panel.dart`): the level,
  the position, the mix of the next grid, the level choice, the stars, the accuracy of each
  level and each skill, and "reset progress" with a confirmation dialog.

Smooth levels with `×` and `:` (brief, 4, 5.1, 5.2, 5.7, 7.2; research in
`docs/pedagogy/arithmetic_progression.md`):

- 12 levels (`level_00` to `level_11`, steps 0 to 11 with no gap) in the common order of the
  programs of Israel, India, China, and Russia: + and − to 10, to 20, through ten, tens and
  units, 2-digit (carry), × by 2, 5, 10, the table to 5 and :, the full table, + and − to
  1,000, whole tens, 2-digit × and : 1-digit. A level also has skills of earlier levels with a
  small weight, so one grid mixes the operations.
- `Operation` (`lib/core/curriculum/skill.dart`) has `add`, `sub`, `mul` (`×`), and `div`
  (`:`, the Israeli sign). `apply` gives null for a division with a remainder or by 0. The
  skill data can give `first`/`second` ranges with a `step` and a `factors` table.
- The child has a position (for example 3.4). `AdaptationRules.mixAt` gives the `LevelMix`
  (`lib/core/adapt/level_mix.dart`) of the next grid. `AdaptationRules.update` moves the
  position after each grid (Elo-type rule, the answers count for the level of their equation).
  `positionOf` maps an old record with `legacy_ids`.
- `PuzzleGenerator.generate(level, seed, mix:)`: each equation samples its level from the mix
  and keeps it (`Equation.levelId`). `equationKey` treats `×` as commutative. The solver skips
  `0 × ? = 0` (`isUndetermined`). About 10 ms for a grid of the highest level on a Mac.
- Hints for `×` and `:`: equal jumps on the number line (`HintMethod.skipCount`,
  `HintMethod.countJumps`, types F to J, hints.md 5.9). The voice says "כפול" and "חלקי".
- Progress format 5: `position`, `level_stats`, `legacy_level`; no `grids_at_level` and no
  `level_window`. Events: `level_change` with the old and new position and the reason;
  `grid_start` with the position and the mix.
- Tests: `firstPuzzleOf` in `test/support/test_game.dart` makes the same first puzzle as the
  game (with the mix of the start position).

M5 (second part) added the child profiles (brief, section 6) and removed the parent gate:

- `lib/core/profiles/`: `ChildProfile` (random ID, name, gender, grade), `ProfileRepository`
  (one key `profiles` in the shared preferences, versioned JSON; `MemoryProfileRepository` for
  tests), and `ProfileController` (add, edit, delete, choose the active profile; `ProfilesScope`
  gives it). `ProfileScope` gives the active profile. There is no stub profile now.
- The progress storage uses the random profile ID as the key. The first real profile gets the
  progress of the old stub profile (ID `stub`). A delete also removes the progress.
- First run: with no profile, `AppStart` (`lib/app/app.dart`) shows `FirstRunProfileScreen`.
- The home screen greets the child by name (`greetingName`), shows the stars of the profile in a
  stitched chip with `ChubbyStar` (it loads again when the child comes back from a game), and
  shows a profile switcher if there is more than one profile.
- The settings button opens `SettingsScreen` (`lib/core/settings/settings_screen.dart`) directly.
  There is no parent gate for now (the two-circle gate did not work well on a Mac). A gate is a
  later option. The settings screen opens the profile list (`ProfileListScreen`).
- The name stays on the device. Logs, events, and the tutor get only the random ID.

M5 (third part) added the soft time limit and more settings (brief, 5.11 and 7.4):

- `curriculum/time_limit.yaml` (`TimeLimitConfig`): the default session length (20 minutes),
  the choices (0 is "no limit"), and the pause that starts a new session (15 minutes).
- Profile format 2: `ChildProfile.sessionMinutes` (`session_minutes`; null gives the default of
  the data). The app reads format 1. The settings screen sets it for the active profile.
- `lib/core/play_time/`: `PlayTimeLog` (pure Dart, the time comes from the caller),
  `PlayTimeController` and `PlayTimeScope` (injectable clock, events, the store
  `play_time` in the shared preferences), `GamePlayTime` (the home screen puts each game in it;
  the time counts only while a game is open and the app is in view), and `BreakScreen` with
  `offerBreakIfDue`.
- The hooks: cross math calls `offerBreakIfDue` 3 seconds after a complete grid and before the
  next grid. The music lab calls it before a module, an activity, or a task opens
  (`openMusicScreen`, `ModuleHubScreen._open`, `MusicLabScreen._onTap`). The home screen calls
  it before a game opens. Without a `PlayTimeScope` (a test of one game), there is no limit.
- The break screen: the sleepy `ChubbyStar` (`sleepy: true`) yawns and stretches, the voice
  speaks `breakSuggested`, and `SoundEffect.breakSuggested` plays. "Go home" (or the back
  button) goes to the home screen. A small button for adults starts a new session. Events:
  `time_limit_reached`, `break_suggested`, `break_taken`, `session_restart`.
- The voice settings for the device (`lib/core/settings/voice_settings.dart`, key
  `voice_settings`): the volume and the speed. `TtsService.setVoiceStyle` applies them.
- The progress view has a level choice. It calls `moveToLevel` and sends `level_change` with the
  source `parent`.
- Tests give `MemoryPlayTimeStore`, `MemoryVoiceSettingsStore`, a `TimeLimitConfig`, and a
  `playTimeClock` to `AnastasiaApp`. Without them, the app uses the shared preferences and logs
  an error in a test.

The hints teach the method (brief, 5.7; design in `docs/pedagogy/hints.md`):

- `logic/hint_problem.dart` (the type A–E and the method), `logic/hint_scripts.dart` (the beats
  of each model, pure Dart), `logic/hint_errors.dart` (the targeted nudges),
  `logic/hint_flow.dart` (the stages), and `logic/hint_progress.dart` (the fade levels behind
  `HintProgressStore`).
- The app saves the fade levels and the intro flag with the progress of the profile:
  `ProgressHintStore` writes them to `ProfileProgress.hintFamilies` and `hintIntroSeen`
  (progress format version 2; a version 1 record gets no hint data). The home screen gives
  `hintStoreFor: ProgressHintStore.new` to `CrossMathScreen`. Thus "reset progress" and a
  delete of the profile also remove the hint levels. Tests can give an
  `InMemoryHintProgressStore`.
- `ui/hint_painters.dart` (one `CustomPainter` for each model), `ui/hint_panel.dart` (the
  panel, the beat timing, close and replay), and `ui/hint_intro.dart` (the one-time intro).
- `tools/screenshots/hint_screenshots_test.dart` makes screenshots of the hints. Run it with
  `--dart-define=SHOTS=<folder>`. It loads a macOS system font at run time. Do not commit the
  font.

The star store and the characters (brief, 5.12, 5.13, 9.7):

- `assets/characters/`: 7 character sprites (`<id>.png` 1x, `2.0x/<id>.png`). The line drawings
  are public-domain line art (source unknown). A child in the family of the project author
  colored them (never write a name). The source photos are in `art/source/characters/`. Photos of
  brand characters stay in `art/excluded/` (ignored by git). Do not commit them.
- `tools/art/`: `clean_sprite.py` (photo of a drawing to a transparent sprite),
  `build_characters.sh` (the options of each drawing), `contact_sheet.py` (check the
  transparency on felt and on a checkerboard). Python with Pillow, numpy, scipy
  (`tools/art/requirements.txt`).
- `store/items/*.yaml`: the store catalog (id, type, Hebrew name, image, price, order). To add an
  item, edit the data. `StoreCatalog.parse` validates it. `store/peek.yaml`: the peek settings.
- `lib/core/store/`: `store_catalog.dart`, `store_rules.dart` (balance and purchase, pure Dart),
  `store_screen.dart` (the store UI), `peek_scheduler.dart` (pure Dart), `peek_layer.dart` (the
  peeking character), `store_scope.dart` (`StoreScope` gives the catalog and the peek settings;
  tests give `StoreData.of(catalog)`).
- Progress format 3: `stars` stays the earned total. `stars_spent` and `owned` are new. The
  counters show `starBalance` (earned minus spent). The game gives its own progress object to
  `StoreScreen`, so the next save of the game keeps the purchase.
- There is no "active" character. Each peek selects a random owned character, never the same
  one two times in a row.
- Events: `store_open`, `item_bought`.
- `tools/screenshots/store_screenshots_test.dart` makes screenshots of the store and a peek.

The music lab (game 2, brief 13.2), phases 1 to 5:

- The home screen has a second game entry, "מעבדת מוזיקה" (`music_lab`). Each game entry has a
  speaker button that speaks its name.
- `curriculum/music/`: `instruments.yaml` (7 GM families, 3 or 4 instruments each, the drum kit;
  1-based GM programs and a MIDI `range`), `modules.yaml` (the 7 modules, the capstone, and the
  learning graph), `pitch.yaml` (the staircase, "Higher or lower?", "Hear it", the ladders of
  the tasks, and the mastery rule), `rhythm.yaml` (the sounds, the tempos, the windows, the
  patterns, the calibration, and the mastery rule).
- `lib/games/music_lab/logic/` (pure Dart): `InstrumentLibrary.parse` (refuses the GM families 13
  and 16 and program 128 Gunshot), `MusicGraph` (parse, states, missing parents, suggestions),
  `PitchConfig`, `octaveShiftInto`, `Staircase`, `StepSequence`, `HigherLowerTask` (adaptive,
  with "same"), `PitchRecord` (the mastery rule), `pitch_tasks.dart` (contour, find, same tune,
  memory), `AdaptiveLadder`,
  `RhythmConfig`, `rhythm.dart` (patterns, `scoreBeatTaps`, `scoreEcho`, `calibrationOffset`,
  the questions, `BeatGrid`), `RhythmRecord`. Each parser gives all the errors in one
  `MusicDataException`.
- `lib/games/music_lab/`: `MusicLabScreen` (the menu with the graph states), `ComingSoonScreen`,
  `ui/instrument_picker.dart` (two steps), `ui/module_hub_screen.dart` (the three activities
  and the task list of a module), `ui/task_kit.dart` (`MusicTaskMixin`, `FeltButton`,
  `TaskScaffold`), `ui/felt_creatures.dart` (painted animals), `ui/stairs_view.dart`,
  `pitch/` (Hear it, the staircase with a step sequence, five tasks), `rhythm/` (Hear it, the
  Beat Grid, five tasks,
  the calibration; `RhythmTaskMixin` runs timed events), `ui/note_player.dart` (notes with a
  length, cancellable sequences). `MusicLabScope` gives the data, the clock, and the latency
  store (tests give the data from the files, a `FunctionMusicClock` on the fake time, and a
  `MemoryLatencyStore`).
- Each counted answer calls `MusicLabSession.recordAttempt`: a `music_attempt` event
  `{module, level, taskType, difficulty, correct, responseTimeMs, timestamp}`, one star
  (`progress.stars`) for a correct answer, and a save. Only the first answer to a question counts.
- `lib/core/midi/music_clock.dart`: `MusicClock` (monotonic), `BeatScheduler` (no drift).
  `lib/core/midi/latency_store.dart`: the latency for the device (`music_latency_ms`), not for
  the profile.
- `lib/core/midi/`: `MidiService` (channels 1 to 16, 0-based programs), `MidiChannels` (1 child,
  2 harmony, 3 bass, 4 demonstrations, 10 drums, 16 UI), `SilentMidiService`,
  `SoundFontMidiService` (`flutter_midi_pro`), and `MidiScope`. `AnastasiaApp` has a `midi`
  parameter. Tests use `RecordingMidiService` (`test/support/fake_midi.dart`). The synthesizer
  starts when the music lab opens. A tap plays its note on the pointer down.
- `programChange` returns a future. On macOS, the sampler does not play a note that comes less
  than about 10 ms after an instrument load. `SoundFontMidiService` loads an instrument only if
  the channel does not have it, and holds the commands of the channel until the load and
  `instrumentSettleTime` (40 ms) end. Wait for `useInstrument` before a tune. The test fake
  (`RecordingMidiService`) is strict: it fails on a note before `ensureReady`, with velocity 0,
  on a channel with no program, or with the expression at 0, and on a program that is not in the
  SoundFont.
- A "Hear it" demonstration with two parts uses `DemoEntry.steps`: a line, its sound, then the
  next line. The voice never tells about a sound that comes after the next sound.
- `assets/soundfonts/fluid_r3_lab.sf2`: a subset of FluidR3 GM (MIT), about 21.5 MB.
  `tools/music/build_soundfont.sh` builds it with `tools/music/subset_sf2.py`. To add an
  instrument, add it to `instruments.yaml` and to the preset list of the script. A test checks
  that each instrument of the data is in the SoundFont. Do not commit a file larger than about
  30 MB.
- Progress format 4: `music_modules` (one record for each module) and `music_instrument`.
- The pitch tasks are `higher_lower`, `contour`, `find_note`, `same_tune`, and `tune_memory`.
  The old task keys `sort_animals` and `going_up` can stay in `task_levels`. The game does not
  read them.
- Like real music teaching (brief 13.2, `docs/pedagogy/music_teaching.md`: Kodály, Orff,
  Dalcroze, Gordon, Suzuki, the Israeli curriculum): "Sol and mi" in pitch "Hear it" (the body
  moves with high and low), "Find my note" in the Kodály order (`find_steps`) with the note
  names (`staircase.names`, fixed do), "Move to the beat" and the rhythm syllables "טָה" and
  "טִי" (`rhythm.yaml`: `moves`, `syllables`; `RhythmSyllables`, `BodyMove` in
  `logic/rhythm.dart`; `PatternBlocks(syllables:)`), the animal orchestra in timbre (`story`,
  `StoryStage`), the Haydn surprise with piano and forte in dynamics (`surprise`), the drone
  (bordun) in harmony (`drone`, `drone_tune`), and the rondo in form (`rondo`, the ABACA step of
  "Which plan?"). Do not change the order of the activities without a reason from the research.
- "Play it back" (`tune_memory`): 20 public-domain tunes in `pitch.yaml` (`memory.tunes`): folk
  tunes and themes of composers who died more than 100 years ago. Each tune has `name` (Hebrew,
  spoken), `title`, `composer`, `composer_name` (Hebrew, spoken; none for a folk tune), `year`,
  `notes` (only the fields C4 to C5, C major or A minor, the intervals of the original),
  `rhythm` (sixteenths), and `step` (the first step of `lengths` that can ask for it). The parser
  refuses a repeated tune and a step with fewer than 2 tunes. `pickMemoryTune` and
  `memoryNoteLengths` are in `logic/pitch_tasks.dart`. `test/music_lab/memory_tunes_test.dart`
  checks all the tunes.
- Instrument pictures: `assets/instruments/` (CC0 drawings from FreeSVG, 1x and `2.0x/`,
  `LICENSES.md`). Each family and the drums have an `image` in `instruments.yaml`. An
  instrument without an `image` shows the picture of its family. `ui/instrument_pop_in.dart`:
  `InstrumentCard`, `InstrumentPopInController`, and `InstrumentPopIn` (the picture of the
  instrument that sounds slides in from the side and stays while the notes continue).
  `MusicTaskMixin` sets it up: `NotePlayer.onNote` calls it for each note, `setLook` sets the
  picture of a channel, `TaskScaffold(popIn: popIn)` shows it. The card is 240 x 240 (the
  `2.0x/` pictures keep it sharp). It shows in the top-left corner, below the app bar. The Beat
  Grid uses `popInEdge: InstrumentPopInEdge.bottom`, and `TaskScaffold` keeps the width of the
  card free at the two ends of the button row.
- The star chip of a task (`MusicStarChip` in `TaskScaffold`) opens the star store with the
  progress object of the session (source `music_lab`), as in cross math.
- Design principle (brief 13.2.1): the lab teaches how to make music on a computer. The
  music-making screen (instrument by instrument, track by track) is a memento, not built now.
- `test/support/music_test_app.dart` has the shared test app of the music lab and `pumpUntil`.
- The modules 3 to 7 (brief 13.2.12 to 13.2.16) are timbre, dynamics, melody, harmony, and form.
  Each module has a data file in `curriculum/music/` (`<module>.yaml`), a pure Dart parser and
  the questions in `logic/<module>.dart`, and a UI folder `lib/games/music_lab/<module>/`
  (`<module>_module_screen.dart` with "Hear it" and "Play with it", `<module>_tasks.dart` with
  five tasks).
- The shared parts of these modules:
  - `logic/music_yaml_reader.dart` (`MusicYamlReader`, collects all the errors);
  - `logic/tune.dart` (`MusicNote`, `Tune`, shapes, changes);
  - `logic/module_rules.dart` (`AdaptiveRule`, `MasteryRule`, `ModuleRecord`);
  - `ui/task_sound.dart` (`TaskSound`, `ModuleKit`, `recordModuleAttempt`, `playTune`);
  - `ui/choice_task.dart` (`ChoiceTaskScreen`, L1 and L2; keys `choice_<i>`, `choiceCheck`);
  - `ui/slot_task.dart` (`SlotTaskScreen`, L3; keys `slot_<i>`, `slotDone`);
  - `ui/demo_screen.dart` (the "Hear it" screen) and `ui/melody_roll.dart` (a small piano roll).
- `ModuleRecord` JSON: `{mastered, recent, passed, task_levels}` in `music_modules`. The
  progress format stays 4.
- Dynamics uses the velocity for each note and CC11 (`MidiService.expression`) for the swell and
  the held note of the loudness toy. It resets CC11 to 127 after use. The two plugin platforms
  support CC11. Test it on the Tab A9+.
- Timbre questions do not show the picture of the instrument (the pop-in), because the picture
  gives the answer.
- Harmony plays the chords on `grand_piano` (channel 2) and the bass on `cello` (channel 3). No
  new SoundFont instruments were necessary.
- The capstone (`capstone/capstone_screen.dart`, `logic/capstone.dart`,
  `curriculum/music/capstone.yaml`, brief 13.2.17): the child selects the instrument, two parts,
  the plan, the drums, the loudness, and the chords, then plays and saves the theme. A save gives
  one star and sends `music_theme` (`MusicLabSession.recordTheme`). The first save masters the
  capstone. The record keeps the newest 10 themes.
- Tutor events (brief 13.2.18): `music_attempt` and `music_theme`. `tools/tutor_mcp/` does not
  exist yet, so there is no event gate entry.
- All modules are built, so the real data never opens `ComingSoonScreen`. Tests use
  `unbuiltData(id)` from `test/support/music_test_app.dart` to show it.
- Not done yet: the music-making screen (memento 5), the tests on the Tab A9+ (the sound, the
  latency, the tap timing, and CC11).

## Mementos

The user gives notes ("mementos") for later review or implementation. Keep them in
`docs/MEMENTOS.md`.

- When the user gives a new note, add it at the end of `docs/MEMENTOS.md`. Use the format
  that the header of that file gives: the number, the title, the date, the status `open`, the
  idea, the proposal, the fit with the project, and the open questions.
- Do not implement a memento until the user asks for it.
- The status values are `open`, `approved`, `done`, and `dropped`.
- When the user approves a memento, move its design to `docs/BRIEF.md`. Then change its status.

## Self-contained repository

This repository is self-contained. Do not reference other local repositories.

## Platforms and stack

- Flutter (Dart), one codebase.
- macOS (the family computer) and Android tablet: Samsung Galaxy Tab A9+ (SM-X210, 11 inch,
  8 GB RAM, Android 16).
- Android: `compileSdk` and `targetSdk` 36 (Android 16), `minSdk` 26.
- The tablet is an entry-level device. Keep the animation light and test on the real tablet.
- Distribution: personal use (side-load). The source code is in a public open-source repository.
- macOS builds are unsigned or ad-hoc-signed and run locally. Signing and notarization come later.
- App ID (Android `applicationId` and macOS bundle ID): `io.github.giladmanor.anastasia`.
- Flutter 3.50 or later. Material is in the `material_ui` package. Import
  `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`.
- Use `appLocalizationsDelegates` from `lib/app/app.dart`. Do not use the generated
  `AppLocalizations.localizationsDelegates`, because it uses deprecated delegates.

## Hebrew first

- The default UI language is Hebrew. The layout is right-to-left (RTL).
- Keep all text in the ARB files in `l10n/`, not in code. `app_he.arb` is the template.
- `flutter gen-l10n` (see `l10n.yaml`) writes the Dart code to `lib/l10n/`. This code is
  generated. Git ignores it. Do not edit it.
- In the ARB file, start the description of each string for the child with "Child text". A
  test uses this marker. It checks that each of these strings has the `male`, `female`, and
  `other` forms.
- Use the `ChildText` widget to show a string for the child. It selects the form for the gender
  of the active profile (`ProfileScope`).
- Each string for the child has a masculine form and a feminine form (ICU `select` on
  `gender`). The profile gender is `male` or `female` only. ICU needs an `other` case: use the
  plural form there as a technical fallback.
- Write numbers with regular digits (0–9). Do not use Hebrew letter numerals.
- Show each math expression as an isolated left-to-right (LTR) run, for example `37 + 25 = 62`.
  Use the `MathExpression` widget for this. Test each sign on screen.
- Give each spoken prompt a voice. A child who cannot read must be able to play.

## Voice (TTS)

- Use the system voice at run time through `flutter_tts`. The app ships no voice recordings and
  no voice model.
- macOS: the Carmit voice (`he-IL`). Android: the Google engine `com.google.android.tts`,
  `he-IL`. Samsung TTS has no Hebrew voice.
- The app has a first-run voice check on each platform.
- Change numbers to Hebrew words before speech. Apply the geresh fix (see brief, section 3.4).
- The reference code and notes for Hebrew speech are in `reference/hebrew_tts/`. They are not
  app code.
- The app code is in `lib/core/tts/`. Use `TtsScope.of(context).speak(text)`. `speak` applies
  `prepareForSpeech` (geresh fix, number words, math signs). Use `mathCellsToSpeech` for a math
  expression. Tests use `FakeTtsService` (`test/support/fake_tts.dart`), not the plugin.
- `hebrewNumberWords(n, gender:)` gives the feminine form by default (abstract numbers in math).
- macOS rate: `flutter_tts` 0.5 gives the speed of `say -v Carmit -r 180` (measured).
- The platform channel `io.github.giladmanor.anastasia/tts_settings` opens the system voice
  screens (`MainActivity.kt`, `MainFlutterWindow.swift`).
- On Android, filter the log for `HebrewTts` to see the voice check.

## Data-driven curriculum

- Skills and levels are YAML files in `curriculum/`. A skill gives the operation (`add`, `sub`,
  `mul`, `div`), the number ranges, the carry or borrow flag (+ and − only), the table
  (`factors`, × and : only), the grades, and the prerequisites. The parser refuses a divisor
  of 0, a negative range, and a value above 999. The level steps are 0, 1, 2, ... with no gap.
- Do not put skill rules in game code. To add or change a skill, edit the data.
- Puzzle logic (generator, solver) is pure Dart with unit tests. Each puzzle must have exactly
  one solution.
- A skill file uses `carry` (or `borrow` for `sub`): `none`, `allowed`, or `required`. Addition
  accepts the operands in the two orders. The `cross_math` section of a level gives the number
  of equations (`equations: {min, max}`, from 2 to 15) and `hints` (`always` or `on_request`).
  The blanks are always the maximal set, so the level does not give them.
- The app finds each YAML file in the asset folders at run time. A new data file needs no code
  change. `Curriculum.parse` gives all the data errors in one exception.
- The values of the adaptation (the mix, the position update, the skill factors) are in
  `curriculum/adaptation.yaml` (`AdaptationConfig`, version 2). Do not put thresholds in code. `AdaptationConfig.parse` gives all the errors in one exception.

## Adaptation and the tutor

- A rules engine always decides the position (the level mix), the next activity, and the breaks
  (`AdaptationRules` in `lib/core/adapt/`, brief 7.2).
- The game works fully without the tutor and without the hub.
- In v1, the tutor is a Claude Code session. It connects to the MCP server `tools/tutor_mcp/`.
  The MCP server talks to the running app over localhost (macOS) or the LAN (tablet).
- The tutor session runs only sometimes. The tutor can connect and disconnect at any time. The
  app owns all state, and the rules engine takes over at once (see brief, 8.5).
- The app sends game events to the MCP server. The event gate
  (`tools/tutor_mcp/event_gate.yaml`, editable by the user) selects `forward`, `log`, or `drop`
  for each event. Claude Code reads forwarded events with `get_events` or `wait_for_events`.
- Tutor decisions use a fixed JSON schema. The app validates each decision. The rules engine
  decides when no tutor is connected or a decision is not valid.
- The tutor can speak to the child (one message for each grid at most). The guidelines define
  what it may say. There is no message filter in v1 (later option).
- After a grid, the app waits up to 30 seconds for a tutor decision and plays the "waiting" song
  of the theme. Then the rules engine decides.
- The event gate forwards `grid_answer` (correct, and the expression with the value of the child).
- The guidelines of the tutor are versioned prompt files in `tutor/guidelines/`.
- The tutor gets only a random profile ID, age, grade, gender, and statistics. Never send the name.
- Log each tutor call. The log gives the data for a cost estimate.
- A direct Claude API client in the app is a later option, not v1.

## Home hub

- The Mac is an optional LAN hub. It runs the tutor bridge (`tools/tutor_mcp/`) and the progress
  backup (v1). See brief, section 12.
- The hub does not send Carmit audio to the tablet. The tablet uses only Google `he-IL`.
- App-hub transport: an authenticated WebSocket. The hub uses mDNS discovery, one-time-code
  pairing, tokens, and a heartbeat. It listens on the LAN only.

## Secrets

> **Warning:** The repository is public. Never commit an API key, a pairing token, or any secret.

- Keep secrets in the secure storage of the OS (`flutter_secure_storage`), not in files.

## Licenses and attribution

- Code: MIT. Our own art and text: CC-BY 4.0.
- Copyright holder and attribution: "Anastasia project", with a link to the repository
  (`https://github.com/giladmanor/anastasia`).
- Keep the copyright and license notice in each copy of the code.
- Give attribution for each third-party asset in the `LICENSES.md` file of its folder.
- Use only third-party assets with CC0, CC-BY 4.0, MIT, or OFL (fonts). Do not use NC or ND
  licenses. For an MIT asset, copy its copyright and license notice into the `LICENSES.md` file.
- Never commit art of brand characters (from films, TV, or toys), also if a child colored it.

## Themes and assets

- Themes are packs in `themes/<theme-id>/`: colors, fonts, characters, backgrounds, sounds,
  music. A profile selects its theme. Game code does not depend on one theme.
- Each theme has a style guide (`style.md`): prompt template, palette, texture, export sizes.
- The first theme is felt unicorns: cloth cut-out (felt applique) style, pink, unicorns, fairies,
  princesses. Use original characters only, not characters from films or brands.
- Start with colors and textures only (felt backgrounds, tiles, buttons, frames). The store
  characters are colored public-domain line art (see above). AI characters and animation layers
  come later.
- The art is AI-generated, with FLUX.1 [schnell] run locally on the Mac (confirmed). The user reviews each image. Record the tool, the prompt, the date,
  and the license (CC-BY 4.0) of each image in the `LICENSES.md` of the theme.
- A check script fails if an asset has no entry in `LICENSES.md`.

## Feedback

- Each action of the child gets a motivating response (animation, sound, voice). See brief, 5.8.
- Put each voice line in `ui/feedback_lines.dart` and in the ARB files. `LinePicker` selects a
  variant, but never the same line two times in a row.
- A correct cell (every second time) and a complete equation (each time) get a random
  compliment from `FeedbackLines.compliments` ("מעולה!", "נהדר!", "אלוף!/אלופה!", ...).
- Keep each effect under about 1.5 seconds. `TickAnimation` runs an effect one time and shows
  no effect when the system asks to reduce the motion.
- Each correct cell gives one star. Use `ChubbyStar` for a reward star, not a Material icon.
- A wrong answer gets a gentle, encouraging response. A response is never negative.

## Repository layout (plan)

```
lib/app/         app shell
lib/core/        ui, tts, audio, midi, theme, settings, profiles, progress, curriculum, adapt,
                 store, play_time
lib/games/       one folder for each game (cross_math, music_lab)
curriculum/      skill and level data, music/ (the music lab data)
store/           store catalog and peek settings
assets/          shared assets (characters/, soundfonts/)
art/source/      source images (not in the app build)
themes/          theme packs
tutor/guidelines versioned tutor prompts
l10n/            ARB files
tools/           tutor_mcp/, hub/, asset export, music/ (SoundFont subset), data and license
                 checks
docs/BRIEF.md    the project brief
docs/MEMENTOS.md notes for later
```

A game uses `core` only through its public interface. A game does not import a different game.

## Privacy

- No accounts, no ads, no analytics. All profile and progress data stays on the device.
- Network by default: none. With the hub or the tutor on, the app uses the LAN to the paired hub
  only. The app does not use the internet in v1.

## Conventions

- Write prose (docs, comments, commit messages) in Simplified Technical English (ASD-STE100).
- Lint rules: `flutter_lints` (see `analysis_options.yaml`). Format the code with `dart format`.
- Before you finish a change, run these commands. Each command must pass:
  `dart format --output=none --set-exit-if-changed lib test tools`, `flutter analyze`,
  `flutter test`.
- CI (`.github/workflows/ci.yml`) runs the secret check (gitleaks), the asset license check
  (`tools/check_asset_licenses.py`), format, analyze, test, and the Android and macOS builds.
- Local macOS build: if `xcode-select -p` shows the CommandLineTools, `flutter build macos`
  fails. Set `DEVELOPER_DIR` for one command:
  `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer flutter build macos --debug`.
  A permanent fix needs sudo (`sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`).
- The macOS build needs CocoaPods (`brew install cocoapods`), because `flutter_tts` has no Swift
  Package Manager support.

### UI debug labels

The UI debug labels mode helps the user to name a part of the UI. When the mode is on, each
visible text gets a small magenta dot (radius 3 px) at a corner. The dot has a white ring (1 px)
and a black ring (1 px) outside the white ring, so its full radius is 5 px. Each dot has a unique
ID. A dark tag in the bottom-left corner shows the class name of the screen (for example `MusicLabScreen`).

- Turn the mode on in the settings ("Developer", "UI debug labels"). On a keyboard, press
  Cmd+Shift+D or Ctrl+Shift+D on any screen.
- The value is in the shared preferences (`debug_labels_enabled`, one value for the device).
- The corner rule: the center of each dot is exactly on a corner of the outline rect of its text.
  The outline rect is the rect that the hover outline draws (the area of the text, deflated by
  0.5 px, `_Dot.outlineOf`). The dot and the outline use the same rect. The layout tries the
  top-start corner (top-left for a left-to-right text, top-right for a right-to-left text), then
  the top-end, the bottom-start, and the bottom-end corners. It takes the first corner whose tap
  area is not on a control and not on a different dot. If no corner is free, it takes the first
  corner with no other dot, else the top-start corner. There is no other position and no clamp
  to the screen.
- A dot never blocks a control of the app. The scan finds the controls that take a tap (a
  gesture detector with a tap, a double tap, or a long press, and a `Listener` with a pointer
  down or up). On a control, a click goes to the control. Option+click (Alt+click) there copies
  the ID.
- Hover (a mouse): when the pointer is on a text or on its dot, the text gets a thin black
  outline (1 px), and its dot grows to radius 6 px (8 px with the rings) on the same corner. A small dark tag near the dot shows the ID.
  When the pointer leaves, the outline and the tag go, and the dot is 3 px again. If the areas
  of two texts overlap, only the smallest text gets the hover marks.
- The hover tracking is a `MouseRegion` with `opaque: false` on top of the overlay. Its hit test
  is always false, so it takes no tap, drag, scroll, or hover from the app.
- Only the dots (and the screen tag) take taps. The tap area of a dot is a 14 px square (20 px
  for the dot below the mouse). A tap on a dot copies its ID to the clipboard, and the dot is
  green (with the same two rings) for about 1 second. Then it is magenta again. A tap at any other point goes to the app.

The ID has the form `<scope>/<anchor>/<source>`, and `#<n>` only if the ID is not unique:

- `<scope>`: the screen class (for example `MusicLabScreen`), a dialog class (`AlertDialog`,
  `Dialog`), or the first widget class of this repository in a route with no screen class
  (for example `InstrumentPicker`).
- `<anchor>`: the nearest widget class of this repository, then the nearest `ValueKey<String>` in
  brackets. Examples: `ModuleTile[musicModule_pitch]`, `PadKey[pad_7]`, `[game_cross_math]`.
  Generic widgets (`Stitched`, `FeltButton`, `TickAnimation`, `ChildText`) are not anchors.
- `<source>`: the ARB key (`musicLockedNeeds`), two or more keys of a joined text
  (`fillMissing+hintStartRow`), the YAML file and path (`modules.yaml:pitch.name`), `text` for
  other text (numbers, math, names), or `input` for the text in a text field.
- `#<n>`: the index in the reading order, when the same ID shows more than one time.

Examples: `MusicLabScreen/ModuleTile[musicModule_form]/musicLockedNeeds`,
`StoreScreen/_Celebrating[storeItem_pinky]/characters.yaml:pinky.name`,
`CrossMathScreen/PadKey[pad_7]/text`.

To find an ID in the code:

1. Grep the scope class in `lib/` to find the screen file.
2. Grep the key in brackets (for example `musicModule_` or `storeItem_`) to find the widget.
3. Grep the ARB key in `l10n/` and `lib/`, or open the YAML file and the path.

Notes:

- A YAML path uses the `id` of a list item and not the key of the list. Thus `pitch.name` is the
  `name` of the module with `id: pitch` in `curriculum/music/modules.yaml`.
- A tooltip of the framework (for example "הקודם" of the back button, when the mouse is on it)
  gets a dot with the source `text`. Example: `PitchHearItScreen/TaskScaffold/text`.
- A text behind a modal barrier (a dialog) or behind a colored layer over the full screen (the
  hint intro) gets no dot.
- The hint painters (`ui/hint_painters.dart`, `ui/hint_intro.dart`) paint some text with a
  `TextPainter`. This text is not in the render tree, so it gets no dot.
- The code is in `lib/core/debug/`. `DebugLabelMap` changes each ARB value to a pattern
  (placeholders, `select`, `plural`) and keeps the YAML texts. `scanDebugLabels` finds the visible
  texts after each frame. `DebugLabelsOverlay` (in `MaterialApp.builder`) paints the dots. When
  the mode is off, it does no work.
- `lib/core/debug/repo_widget_names.dart` lists the widget classes of `lib/`. It is generated. If
  you add or remove a widget class, `test/debug/repo_widget_names_test.dart` fails. Make the list
  again: `flutter test test/debug/repo_widget_names_test.dart
  --dart-define=UPDATE_REPO_WIDGETS=true`.
- The ARB files are assets for this mode (`pubspec.yaml`). The YAML files are already assets.
- `tools/screenshots/debug_labels_screenshots_test.dart` makes a shot of each screen with the mode
  on. It also writes the IDs of each shot to a `.txt` file and fails if an ID is not unique.
