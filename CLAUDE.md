# Anastasia

Anastasia is a set of educational games for kids. Anastasia is also the product name. The first
game is "cross math", a crossword puzzle of addition and subtraction expressions. The full brief
is in [docs/BRIEF.md](docs/BRIEF.md). Read it before you start a task.

## Status

The brief is approved for M0. There is no game code yet. The next milestone is M1 (project
skeleton).

## Platforms and stack

- Flutter (Dart), one codebase.
- macOS (the family computer) and Android tablet: Samsung Galaxy Tab A9+ (SM-X210, 11 inch,
  8 GB RAM, Android 16).
- Android: `compileSdk` and `targetSdk` 36 (Android 16), `minSdk` 26.
- The tablet is an entry-level device. Keep the animation light and test on the real tablet.
- Distribution: personal use (side-load). The source code is in a public open-source repository.
- macOS builds are unsigned or ad-hoc-signed and run locally. Signing and notarization come later.

## Hebrew first

- The default UI language is Hebrew. The layout is right-to-left (RTL).
- Keep all text in the ARB files in `l10n/`, not in code.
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
- Access to `../subvocal` (a local sibling repository) is read-only. Do not change, build, or install there.

## Data-driven curriculum

- Skills and levels are YAML files in `curriculum/`. A skill gives the operation, the number
  ranges, the carry or borrow flag, the grades, and the prerequisites.
- Do not put skill rules in game code. To add or change a skill, edit the data.
- Puzzle logic (generator, solver) is pure Dart with unit tests. Each puzzle must have exactly
  one solution.

## Adaptation and the tutor

- A rules engine always decides the level, the next activity, and the breaks.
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
- Use only third-party assets with CC0, CC-BY 4.0, or OFL (fonts). Do not use NC or ND licenses.

## Themes and assets

- Themes are packs in `themes/<theme-id>/`: colors, fonts, characters, backgrounds, sounds,
  music. A profile selects its theme. Game code does not depend on one theme.
- Each theme has a style guide (`style.md`): prompt template, palette, texture, export sizes.
- The first theme is felt unicorns: cloth cut-out (felt applique) style, pink, unicorns, fairies,
  princesses. Use original characters only, not characters from films or brands.
- Start with colors and textures only (felt backgrounds, tiles, buttons, frames). Characters
  and animation layers come later.
- The art is AI-generated, with FLUX.1 [schnell] run locally on the Mac (confirmed). The user reviews each image. Record the tool, the prompt, the date,
  and the license (CC-BY 4.0) of each image in the `LICENSES.md` of the theme.
- A check script fails if an asset has no entry in `LICENSES.md`.

## Feedback

- Each action of the child gets a motivating response (animation, sound, voice). See brief, 5.8.
- A wrong answer gets a gentle, encouraging response. A response is never negative.

## Repository layout (plan)

```
lib/app/         app shell
lib/core/        ui, tts, audio, theme, settings, profiles, progress, curriculum, adapt
lib/games/       one folder for each game (cross_math first)
curriculum/      skill and level data
themes/          theme packs
tutor/guidelines versioned tutor prompts
l10n/            ARB files
tools/           tutor_mcp/, hub/, asset export, data and license checks
docs/BRIEF.md    the project brief
```

A game uses `core` only through its public interface. A game does not import a different game.

## Privacy

- No accounts, no ads, no analytics. All profile and progress data stays on the device.
- Network by default: none. With the hub or the tutor on, the app uses the LAN to the paired hub
  only. The app does not use the internet in v1.

## Conventions

- Write prose (docs, comments, commit messages) in Simplified Technical English (ASD-STE100).
- The lint rules and the test tools are TBD — see brief.
