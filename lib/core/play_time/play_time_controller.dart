import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../events/game_events.dart';
import '../profiles/profile.dart';
import 'play_time_log.dart';
import 'play_time_store.dart';
import 'time_limit_config.dart';

/// The types of the events of the soft time limit (brief, section 8.4).
abstract final class PlayTimeEventType {
  static const String timeLimitReached = 'time_limit_reached';
  static const String breakSuggested = 'break_suggested';
  static const String breakTaken = 'break_taken';
  static const String sessionRestart = 'session_restart';
}

void _log(String line) {
  // ignore: avoid_print
  print('[play_time] $line');
}

/// Counts the play time in all the games and tells when a break is due
/// (brief, section 7.4).
///
/// The count runs while a game screen is open ([enterGame] and
/// [leaveGame]), while the app is in view ([setForeground]), and while no
/// break screen shows ([setBreakOpen]). The logic is in [PlayTimeLog] (pure
/// Dart). The controller adds the clock, the store, the events, and a timer
/// that sends `time_limit_reached` at the limit.
class PlayTimeController extends ChangeNotifier {
  PlayTimeController({
    this.store,
    TimeLimitConfig? config,
    DateTime Function()? clock,
    this.bus,
  }) : _clock = clock ?? DateTime.now {
    if (config != null) this.config = config;
  }

  /// Keeps the play time when the app stops. Null: in memory only.
  final PlayTimeStore? store;
  final DateTime Function() _clock;

  /// The bus of the game events. Null in some tests.
  GameEventBus? bus;

  final PlayTimeLog _times = PlayTimeLog();
  TimeLimitConfig? _config;

  ChildProfile? _profile;
  String? _gameId;
  int _games = 0;
  bool _foreground = true;
  bool _breakOpen = false;
  Timer? _limitTimer;

  /// The profiles that got `time_limit_reached` in the current session.
  final Set<String> _reachedSent = {};

  /// The data of the time limit. Null until the data loads. With no data,
  /// no break is due.
  TimeLimitConfig? get config => _config;

  set config(TimeLimitConfig? value) {
    _config = value;
    _times.newSessionAfter = value?.newSessionAfter;
    _update();
    notifyListeners();
  }

  DateTime get now => _clock();

  /// True while the controller counts the play time.
  bool get counting => _times.runningId != null;

  /// Reads the stored play time. The records of the profiles that the
  /// controller already counts stay.
  Future<void> load() async {
    final store = this.store;
    if (store == null) return;
    try {
      final text = await store.load();
      if (text == null) return;
      final json = jsonDecode(text);
      if (json is! Map<String, Object?>) {
        throw const FormatException('the play time is not a map');
      }
      for (final entry in PlayTimeLog.recordsFromJson(json).entries) {
        _times.records.putIfAbsent(entry.key, () => entry.value);
      }
      _update();
      notifyListeners();
    } catch (error) {
      _log('cannot read the play time: $error');
    }
  }

  Future<void> _save() async {
    final store = this.store;
    if (store == null) return;
    try {
      await store.save(jsonEncode(_times.toJson(now)));
    } catch (error) {
      _log('cannot save the play time: $error');
    }
  }

  /// A game screen of [gameId] opens for [profile].
  void enterGame(ChildProfile profile, String gameId) {
    _profile = profile;
    _gameId = gameId;
    _games++;
    _update();
  }

  /// A game screen closes.
  void leaveGame() {
    if (_games > 0) _games--;
    _update();
    if (_games == 0) _save();
  }

  /// The app comes into view (true) or goes to the background (false).
  void setForeground(bool value) {
    if (_foreground == value) return;
    _foreground = value;
    _update();
    if (!value) _save();
  }

  /// A break screen opens (true) or closes (false). No time counts while the
  /// break screen shows.
  void setBreakOpen(bool value) {
    if (_breakOpen == value) return;
    _breakOpen = value;
    _update();
  }

  /// The session length of [profile] in minutes. Null until the data loads.
  /// [TimeLimitConfig.noLimit] is "no limit".
  int? limitOf(ChildProfile profile) =>
      _config?.minutesFor(profile.sessionMinutes);

  /// The play time of [profile] in the current session.
  Duration playedOf(ChildProfile profile) => _times.played(profile.id, now);

  /// True if the play time of [profile] is at the limit. The app then
  /// suggests a break before a new grid or a new activity.
  bool breakDue(ChildProfile profile) {
    final limit = limitOf(profile);
    if (limit == null) return false;
    return TimeLimitConfig.reached(playedOf(profile), limit);
  }

  /// Starts a new session for [profile]: the play time is 0 again. A parent
  /// allows more play.
  void newSession(ChildProfile profile) {
    _emit(PlayTimeEventType.sessionRestart, profile, {
      'session_minutes': playedOf(profile).inMinutes,
      'source': 'parent',
    });
    _times.newSession(profile.id, now);
    _reachedSent.remove(profile.id);
    _update();
    _save();
    notifyListeners();
  }

  /// The break screen shows for [profile].
  void breakSuggested(ChildProfile profile) =>
      _emit(PlayTimeEventType.breakSuggested, profile, {'source': 'rules'});

  /// The child takes the break (goes back to the home screen).
  void breakTaken(ChildProfile profile) =>
      _emit(PlayTimeEventType.breakTaken, profile, {'source': 'rules'});

  void _emit(String type, ChildProfile profile, Map<String, Object?> data) {
    bus?.emit(
      GameEvent(
        type: type,
        gameId: _gameId ?? 'app',
        profileId: profile.id,
        data: data,
        time: now,
      ),
    );
  }

  /// Starts or stops the count, and sets the timer of the limit.
  void _update() {
    final profile = _profile;
    final run = _games > 0 && _foreground && !_breakOpen && profile != null;
    final time = now;
    _limitTimer?.cancel();
    _limitTimer = null;
    if (!run) {
      _times.stop(time);
      return;
    }
    _times.start(profile.id, time);
    final limit = limitOf(profile);
    if (limit == null) return;
    final left = TimeLimitConfig.remaining(
      _times.played(profile.id, time),
      limit,
    );
    if (left == null) return;
    if (left > Duration.zero) _reachedSent.remove(profile.id);
    _limitTimer = Timer(left, () => _onLimit(profile));
  }

  void _onLimit(ChildProfile profile) {
    _limitTimer = null;
    if (!breakDue(profile) || !_reachedSent.add(profile.id)) return;
    _emit(PlayTimeEventType.timeLimitReached, profile, {
      'session_minutes': playedOf(profile).inMinutes,
      'limit_minutes': limitOf(profile),
    });
    _save();
    notifyListeners();
  }

  @override
  void dispose() {
    _limitTimer?.cancel();
    _times.stop(now);
    super.dispose();
  }
}

/// Gives the [PlayTimeController] of the app to the widgets below it.
class PlayTimeScope extends InheritedNotifier<PlayTimeController> {
  const PlayTimeScope({
    super.key,
    required PlayTimeController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Returns the controller, or null if there is no scope (for example, a
  /// test of one game). With no scope, there is no time limit.
  static PlayTimeController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PlayTimeScope>()?.notifier;

  /// Returns the controller with no dependency: the widget does not build
  /// again when the play time changes.
  static PlayTimeController? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PlayTimeScope>()?.notifier;
}

/// Counts the play time while this game screen is open (brief, section
/// 7.4). The home screen puts each game in this widget.
class GamePlayTime extends StatefulWidget {
  const GamePlayTime({super.key, required this.gameId, required this.child});

  final String gameId;
  final Widget child;

  @override
  State<GamePlayTime> createState() => _GamePlayTimeState();
}

class _GamePlayTimeState extends State<GamePlayTime> {
  PlayTimeController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    _controller = PlayTimeScope.read(context)
      ?..enterGame(ProfileScope.of(context), widget.gameId);
  }

  @override
  void dispose() {
    _controller?.leaveGame();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
