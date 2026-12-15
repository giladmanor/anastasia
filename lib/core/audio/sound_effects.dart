/// The sound effects interface (brief, section 10). Pure Dart.
///
/// M4 calls the sound effects at the correct events. M6 adds the sound files
/// of the theme and an implementation that plays them. Until then, the app
/// uses [SilentSoundEffects].
library;

/// One sound effect for each feedback event (brief, section 5.8).
enum SoundEffect {
  tap,
  correct,
  wrong,
  hint,
  equationComplete,
  streak,
  gridComplete,

  /// A calm melody when the app suggests a break (brief, 5.8 and 7.4).
  breakSuggested,
}

/// Plays the sound effects.
abstract class SoundEffects {
  /// Plays [effect]. A longer streak can give a larger [intensity] (1 to 3).
  void play(SoundEffect effect, {int intensity = 1});

  /// Releases the players.
  void dispose() {}
}

/// Plays no sound. This is a placeholder until the theme audio of M6.
class SilentSoundEffects implements SoundEffects {
  const SilentSoundEffects();

  @override
  void play(SoundEffect effect, {int intensity = 1}) {}

  @override
  void dispose() {}
}
