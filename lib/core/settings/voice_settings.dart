import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tts/tts_service.dart';

/// The speed of the voice (brief, section 5.11).
enum VoiceSpeed {
  slow(0.8),
  normal(1.0),
  fast(1.2);

  const VoiceSpeed(this.factor);

  /// The factor on the normal speech rate of the platform.
  final double factor;

  static VoiceSpeed? fromName(Object? value) {
    for (final speed in values) {
      if (speed.name == value) return speed;
    }
    return null;
  }
}

/// The voice settings of the device: the volume and the speed.
///
/// The settings are for the device, not for each profile. The music and
/// the sound effects get their volumes with the theme audio (M6).
@immutable
class VoiceSettings {
  const VoiceSettings({this.volume = 1.0, this.speed = VoiceSpeed.normal});

  /// The version of the stored format.
  static const int formatVersion = 1;

  /// The lowest volume. The voice never goes silent, because a child who
  /// cannot read needs it.
  static const double minVolume = 0.2;

  static const VoiceSettings defaults = VoiceSettings();

  /// The volume of the voice, from [minVolume] to 1.
  final double volume;

  final VoiceSpeed speed;

  VoiceSettings copyWith({double? volume, VoiceSpeed? speed}) =>
      VoiceSettings(volume: volume ?? this.volume, speed: speed ?? this.speed);

  Map<String, Object?> toJson() => {
    'format': formatVersion,
    'volume': volume,
    'speed': speed.name,
  };

  /// Reads the stored format. Throws a [FormatException] if the data is not
  /// valid.
  factory VoiceSettings.fromJson(Map<String, Object?> json) {
    if (json['format'] != formatVersion) {
      throw FormatException(
        'unknown voice settings format "${json['format']}"',
      );
    }
    final volume = json['volume'];
    final speed = VoiceSpeed.fromName(json['speed']);
    if (volume is! num || volume < minVolume || volume > 1) {
      throw const FormatException('the volume is not valid');
    }
    if (speed == null) throw const FormatException('the speed is not known');
    return VoiceSettings(volume: volume.toDouble(), speed: speed);
  }

  @override
  bool operator ==(Object other) =>
      other is VoiceSettings && other.volume == volume && other.speed == speed;

  @override
  int get hashCode => Object.hash(volume, speed);
}

/// Keeps the [VoiceSettings] of the device.
abstract class VoiceSettingsStore {
  /// Returns the stored JSON text, or null.
  Future<String?> load();

  Future<void> save(String text);
}

/// The [VoiceSettingsStore] in the shared preferences of the OS.
class SharedPreferencesVoiceSettingsStore implements VoiceSettingsStore {
  SharedPreferencesVoiceSettingsStore({SharedPreferencesAsync? prefs})
    : _given = prefs;

  SharedPreferencesAsync? _given;

  SharedPreferencesAsync get _prefs => _given ??= SharedPreferencesAsync();

  /// The key in the shared preferences.
  static const String key = 'voice_settings';

  @override
  Future<String?> load() => _prefs.getString(key);

  @override
  Future<void> save(String text) => _prefs.setString(key, text);
}

/// A [VoiceSettingsStore] in memory, for tests.
class MemoryVoiceSettingsStore implements VoiceSettingsStore {
  MemoryVoiceSettingsStore([this.text]);

  String? text;

  @override
  Future<String?> load() async => text;

  @override
  Future<void> save(String text) async => this.text = text;
}

void _log(String line) {
  // ignore: avoid_print
  print('[settings] $line');
}

/// Keeps the voice settings and gives them to the [TtsService].
class VoiceSettingsController extends ChangeNotifier {
  VoiceSettingsController({required this.tts, this.store});

  final TtsService tts;
  final VoiceSettingsStore? store;

  VoiceSettings _settings = VoiceSettings.defaults;

  VoiceSettings get settings => _settings;

  /// Reads the stored settings and gives them to the voice.
  Future<void> load() async {
    try {
      final text = await store?.load();
      if (text != null) {
        final json = jsonDecode(text);
        if (json is! Map<String, Object?>) {
          throw const FormatException('the voice settings are not a map');
        }
        _settings = VoiceSettings.fromJson(json);
        notifyListeners();
      }
    } catch (error) {
      _log('cannot read the voice settings: $error');
    }
    await _apply();
  }

  /// Changes the settings, gives them to the voice, and saves them.
  Future<void> set(VoiceSettings settings) async {
    if (settings == _settings) return;
    _settings = settings;
    notifyListeners();
    await _apply();
    try {
      await store?.save(jsonEncode(settings.toJson()));
    } catch (error) {
      _log('cannot save the voice settings: $error');
    }
  }

  Future<void> _apply() async {
    try {
      await tts.setVoiceStyle(
        volume: _settings.volume,
        rateFactor: _settings.speed.factor,
      );
    } catch (error) {
      _log('cannot set the voice: $error');
    }
  }
}

/// Gives the [VoiceSettingsController] of the app to the widgets below it.
class VoiceSettingsScope extends InheritedNotifier<VoiceSettingsController> {
  const VoiceSettingsScope({
    super.key,
    required VoiceSettingsController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Returns the controller, or null if there is no scope.
  static VoiceSettingsController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<VoiceSettingsScope>()
      ?.notifier;
}
