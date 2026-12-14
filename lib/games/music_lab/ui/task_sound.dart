import '../../../core/midi/midi_service.dart';
import '../../../core/ui/child_text.dart';
import '../logic/instrument_library.dart';
import '../logic/module_rules.dart';
import '../logic/tune.dart';
import '../music_lab_data.dart';
import 'instrument_pop_in.dart';
import 'note_player.dart';

/// The sound tools that a generic task screen gives to its task: the
/// session, the MIDI service, the note player, the pictures of the
/// instruments, and a mark on the picture of the task.
abstract interface class TaskSound {
  MusicLabSession get session;
  MidiService get midi;
  NotePlayer get player;

  /// True while the screen is open.
  bool get mounted;

  /// Sets the picture that pops in when a note plays on [channel]. Null
  /// shows no picture (for example when the picture gives the answer).
  void setLook(int channel, InstrumentLook? look);

  /// The look of [instrument].
  InstrumentLook lookOf(Instrument instrument);

  /// Waits for [duration]. Returns false if the screen closed or the sound
  /// stopped.
  Future<bool> wait(Duration duration);

  /// Marks a part of the picture of the task, for example the note that
  /// sounds ([index]) or a loudness from 0 to 1 ([level]). Null removes
  /// the mark.
  void light(int? index, {double? level});
}

/// The shared parts of the tasks of one module: the module ID, the rules,
/// and the voice line when the child masters the module.
class ModuleKit {
  const ModuleKit({
    required this.module,
    required this.adaptive,
    required this.mastery,
    required this.masteredLine,
  });

  final String module;
  final AdaptiveRule adaptive;
  final MasteryRule mastery;
  final GenderedString masteredLine;
}

/// Reads the record of [module] of the active profile.
ModuleRecord loadModuleRecord(MusicLabSession session, String module) =>
    ModuleRecord.fromJson(session.progress.musicModules[module]);

/// Records one counted attempt of a task: updates the record and the
/// mastery, puts the record into the progress, sends the `music_attempt`
/// event, gives a star for a correct answer, and saves. Returns true if
/// the module became mastered now.
bool recordModuleAttempt(
  MusicLabSession session,
  ModuleRecord record,
  ModuleKit kit, {
  required String taskType,
  required int level,
  required int difficulty,
  required bool correct,
  required int responseTimeMs,
}) {
  record.record(kit.mastery, taskType, difficulty, correct);
  final masteredNow = record.updateMastery(kit.mastery);
  session.progress.musicModules[kit.module] = record.toJson();
  session.recordAttempt(
    module: kit.module,
    level: level,
    taskType: taskType,
    difficulty: difficulty,
    correct: correct,
    responseTimeMs: responseTimeMs,
  );
  return masteredNow;
}

/// Selects [instrument] on [channel]. Its picture pops in with the notes
/// if [show] is true.
///
/// The future completes when the channel can play the instrument. Wait for
/// it before a tune, so that the tune keeps its time.
Future<void> useInstrument(
  TaskSound s,
  int channel,
  Instrument instrument, {
  bool show = true,
}) {
  s.setLook(channel, show ? s.lookOf(instrument) : null);
  return s.midi.programChange(channel, instrument.midiProgram);
}

/// Plays [tune] on [channel] at [bpm]. Each note sounds for most of its
/// length. [velocities] gives the velocity of each note, else [velocity].
/// [onNote] gets the index of each note, and null at the end. Returns
/// false if the sound stopped.
Future<bool> playTune(
  TaskSound s,
  int channel,
  Tune tune, {
  required num bpm,
  int velocity = 90,
  List<int>? velocities,
  void Function(int? index)? onNote,
}) async {
  final eighth = eighthNote(bpm);
  for (var i = 0; i < tune.length; i++) {
    if (!s.mounted) return false;
    final length = eighth * tune[i].eighths;
    final v = velocities != null && i < velocities.length
        ? velocities[i]
        : velocity;
    s.player.play(channel, tune[i].key, v.clamp(1, 127), length * 0.9);
    onNote?.call(i);
    if (!await s.wait(length)) return false;
  }
  if (s.mounted) onNote?.call(null);
  return true;
}

/// Plays the notes of [keys] together on [channel] for [length]. Returns
/// false if the sound stopped.
Future<bool> playChord(
  TaskSound s,
  int channel,
  List<int> keys, {
  required Duration length,
  int velocity = 85,
}) async {
  for (final key in keys) {
    s.player.play(channel, key, velocity, length);
  }
  return s.wait(length);
}
