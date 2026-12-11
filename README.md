# Anastasia

[![CI](https://github.com/giladmanor/anastasia/actions/workflows/ci.yml/badge.svg)](https://github.com/giladmanor/anastasia/actions/workflows/ci.yml)

Anastasia is a set of educational games for kids. The games speak Hebrew first, with a
right-to-left layout and a Hebrew voice. A child who cannot read yet can play.

The first game is "cross math": a crossword puzzle of addition and subtraction expressions with
two-digit and three-digit numbers.

## Platforms

- macOS
- Android tablet

The app uses Flutter, with one codebase for the two platforms.

## Status

The project skeleton (milestone M1) is done. The app has an RTL shell and a placeholder for
the first game. There is no game logic yet. The project brief is in
[docs/BRIEF.md](docs/BRIEF.md).

## Build

You need Flutter 3.50 or later. For Android, you need the Android SDK with platform 36. For
macOS, you need Xcode.

1. Get the packages. This command also makes the l10n code from the ARB files in `l10n/`.

   ```
   flutter pub get
   ```

2. Run the checks and the tests.

   ```
   dart format --output=none --set-exit-if-changed lib test
   flutter analyze
   flutter test
   python3 tools/check_asset_licenses.py
   ```

3. Build the app for Android. The result is `build/app/outputs/flutter-apk/app-debug.apk`.

   ```
   flutter build apk --debug
   ```

4. Build the app for macOS. The build is not signed (ad-hoc). The result is
   `build/macos/Build/Products/Debug/anastasia.app`.

   ```
   flutter build macos --debug
   ```

   If `xcode-select -p` shows the CommandLineTools, this build fails. Set the Xcode path for
   the command:

   ```
   DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer flutter build macos --debug
   ```

## Licenses

- Code: [MIT](LICENSE).
- Our own art and text: [CC-BY 4.0](https://creativecommons.org/licenses/by/4.0/).
  Attribution: "Anastasia project", https://github.com/giladmanor/anastasia.
- Third-party assets: see the `LICENSES.md` file in the folder of each asset.
