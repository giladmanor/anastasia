/// The play time of each profile in the current session (brief, section
/// 7.4). Pure Dart.
///
/// The log counts the time while a game is open, in all the games. A pause
/// with no play of [PlayTimeLog.newSessionAfter] or more starts a new
/// session: the play time starts again from 0. Each function gets the time
/// (`now`) from the caller, so a test can give a fake clock.
library;

/// The play time of one profile.
class PlayTimeRecord {
  PlayTimeRecord({this.played = Duration.zero, this.lastPlay});

  /// The play time of the session, without the part that runs now.
  Duration played;

  /// The last time when the child played. Null if the child did not play.
  DateTime? lastPlay;
}

/// The play time of each profile.
class PlayTimeLog {
  PlayTimeLog({this.newSessionAfter, Map<String, PlayTimeRecord>? records})
    : records = records ?? {};

  /// The version of the stored format.
  static const int formatVersion = 1;

  /// A pause with no play of this length or more starts a new session. If
  /// null, a pause never starts a new session.
  Duration? newSessionAfter;

  /// The record of each profile ID.
  final Map<String, PlayTimeRecord> records;

  String? _runningId;
  DateTime? _since;

  /// The profile whose time the log counts now. Null if no game is open.
  String? get runningId => _runningId;

  /// True if a pause of [newSessionAfter] or more came after [record].
  bool _paused(PlayTimeRecord record, DateTime now) {
    final last = record.lastPlay;
    final limit = newSessionAfter;
    if (last == null || limit == null) return false;
    return now.difference(last) >= limit;
  }

  /// Starts to count the time of [profileId]. If the log counts a different
  /// profile, it stops that count first. After a long pause, the session
  /// starts again from 0.
  void start(String profileId, DateTime now) {
    if (_runningId == profileId) return;
    stop(now);
    final record = records.putIfAbsent(profileId, PlayTimeRecord.new);
    if (_paused(record, now)) record.played = Duration.zero;
    _runningId = profileId;
    _since = now;
    record.lastPlay = now;
  }

  /// Stops the count. The time since [start] goes into the record.
  void stop(DateTime now) {
    final id = _runningId;
    final since = _since;
    _runningId = null;
    _since = null;
    if (id == null || since == null) return;
    final record = records[id]!;
    final delta = now.difference(since);
    // A clock that went back adds no time.
    if (!delta.isNegative) record.played += delta;
    record.lastPlay = now;
  }

  /// The play time of [profileId] in the current session at [now].
  ///
  /// The time of a running count is included. After a long pause, the
  /// session is new and the time is 0.
  Duration played(String profileId, DateTime now) {
    final record = records[profileId];
    if (record == null) return Duration.zero;
    if (_runningId == profileId) {
      final delta = now.difference(_since!);
      return record.played + (delta.isNegative ? Duration.zero : delta);
    }
    if (_paused(record, now)) return Duration.zero;
    return record.played;
  }

  /// Starts a new session for [profileId]: the play time is 0 again. A
  /// parent does this when the parent allows more play.
  void newSession(String profileId, DateTime now) {
    final record = records.putIfAbsent(profileId, PlayTimeRecord.new);
    record.played = Duration.zero;
    record.lastPlay = now;
    if (_runningId == profileId) _since = now;
  }

  /// Removes the record of [profileId].
  void forget(String profileId) {
    if (_runningId == profileId) {
      _runningId = null;
      _since = null;
    }
    records.remove(profileId);
  }

  /// The stored format at [now]. A running count is included.
  Map<String, Object?> toJson(DateTime now) => {
    'format': formatVersion,
    'profiles': {
      for (final entry in records.entries)
        entry.key: {
          'played_seconds': played(entry.key, now).inSeconds,
          'last_play': (entry.key == _runningId ? now : entry.value.lastPlay)
              ?.toUtc()
              .toIso8601String(),
        },
    },
  };

  /// Reads the records of the stored format.
  ///
  /// Throws a [FormatException] if the data is not valid or has a format
  /// version that this app does not know.
  static Map<String, PlayTimeRecord> recordsFromJson(
    Map<String, Object?> json,
  ) {
    if (json['format'] != formatVersion) {
      throw FormatException('unknown play time format "${json['format']}"');
    }
    final profiles = json['profiles'];
    if (profiles is! Map) {
      throw const FormatException('there is no profile map');
    }
    final records = <String, PlayTimeRecord>{};
    for (final entry in profiles.entries) {
      final value = entry.value;
      if (entry.key is! String || value is! Map) {
        throw const FormatException('a record must be a map');
      }
      final seconds = value['played_seconds'];
      final last = value['last_play'];
      if (seconds is! int || seconds < 0) {
        throw const FormatException('"played_seconds" is not valid');
      }
      if (last != null && last is! String) {
        throw const FormatException('"last_play" is not valid');
      }
      records[entry.key as String] = PlayTimeRecord(
        played: Duration(seconds: seconds),
        lastPlay: last == null ? null : DateTime.parse(last as String),
      );
    }
    return records;
  }
}
