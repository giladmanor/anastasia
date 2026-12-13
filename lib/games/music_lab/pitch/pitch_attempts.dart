import '../logic/pitch_record.dart';
import '../music_lab_data.dart';

/// Reads the pitch record of the active profile.
PitchRecord loadPitchRecord(MusicLabSession session) =>
    PitchRecord.fromJson(session.progress.musicModules['pitch']);

/// Records one counted attempt of a pitch task: updates the mastery, puts
/// the record into the progress, logs the attempt, gives a star for a
/// correct answer, and saves. Returns true if the module became mastered
/// now.
bool recordPitchAttempt(
  MusicLabSession session,
  PitchRecord record, {
  required String taskType,
  required int level,
  required int difficulty,
  required bool correct,
  required int responseTimeMs,
}) {
  final masteredNow = record.updateMastery(session.data.pitch.mastery);
  session.progress.musicModules['pitch'] = record.toJson();
  session.recordAttempt(
    module: 'pitch',
    level: level,
    taskType: taskType,
    difficulty: difficulty,
    correct: correct,
    responseTimeMs: responseTimeMs,
  );
  return masteredNow;
}
