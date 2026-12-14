import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/tts/tts_scope.dart';
import '../../../core/ui/child_text.dart';
import '../dynamics/dynamics_tasks.dart' show LoudnessBars;
import '../form/form_tasks.dart' show PhraseBadge;
import '../logic/capstone.dart';
import '../logic/form.dart' show PhraseShape;
import '../logic/instrument_library.dart';
import '../logic/music_graph.dart';
import '../logic/transpose.dart';
import '../logic/tune.dart';
import '../music_lab_data.dart';
import '../ui/melody_roll.dart';
import '../ui/module_hub_screen.dart';
import '../ui/task_kit.dart';
import '../ui/task_sound.dart';

/// Reads the capstone record of the active profile.
CapstoneRecord loadCapstoneRecord(MusicLabSession session) =>
    CapstoneRecord.fromJson(session.progress.musicModules['capstone']);

/// The capstone of the music lab, "compose a theme" (brief, section
/// 13.2.17).
///
/// The child selects the instrument, a first part and a second part of a
/// melody, a plan (AB, ABA, ...), the drums, the loudness, and the chords,
/// then plays the theme. "Save" keeps the theme, gives a star, and sends a
/// `music_theme` event. The first saved theme masters the capstone. This
/// is not the music-making screen of memento 5.
class CapstoneScreen extends StatefulWidget {
  const CapstoneScreen({
    super.key,
    required this.session,
    required this.module,
  });

  final MusicLabSession session;
  final MusicModule module;

  @override
  State<CapstoneScreen> createState() => _CapstoneScreenState();
}

class _CapstoneScreenState extends State<CapstoneScreen>
    with MusicTaskMixin
    implements TaskSound {
  @override
  MusicLabSession get session => widget.session;

  CapstoneConfig get _config => session.data.capstone;

  late MusicTheme _theme = _config.start(
    (selectedInstrument(session) ?? session.data.instruments.defaultInstrument)
        .id,
  );
  late final CapstoneRecord _record = loadCapstoneRecord(session);
  bool _playing = false;
  bool _played = false;
  int? _bar;
  int _run = 0;

  @override
  List<int> get channels => const [1, 2, 3, 4, 10];

  @override
  void light(int? index, {double? level}) {
    if (mounted) setState(() => _bar = index);
  }

  Instrument _instrumentOf(MusicTheme theme) =>
      session.data.instruments.instrument(theme.instrument) ??
      session.data.instruments.defaultInstrument;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      onStart: () {
        _setUp(_theme);
        say((l10n, g) => l10n.capstoneIntro(g));
      },
    );
  }

  /// Selects the instruments of [theme]. The future completes when the
  /// channels can play them.
  Future<void> _setUp(MusicTheme theme) {
    final library = session.data.instruments;
    final chord = library.instrument(_config.chordInstrument);
    final bass = library.instrument(_config.bassInstrument);
    return Future.wait([
      useInstrument(this, MidiChannels.child, _instrumentOf(theme)),
      if (chord != null) useInstrument(this, MidiChannels.harmony, chord),
      if (bass != null) useInstrument(this, MidiChannels.bass, bass),
    ]);
  }

  int _shift(MusicTheme theme) {
    final i = _instrumentOf(theme);
    return octaveShiftInto([59, 76], i.low, i.high) ??
        octaveShiftInto([60, 72], i.low, i.high) ??
        0;
  }

  /// Plays [theme] bar by bar, eighth by eighth: the melody, the chords
  /// and the bass (if on), and the drums. Returns false if it stopped.
  Future<bool> _playTheme(MusicTheme theme, {int? bars}) async {
    final eighth = eighthNote(_config.bpm);
    final parts = _config.partsOf(theme);
    final velocities = _config.velocitiesOf(theme);
    final groove = _config.groove(theme.groove);
    final shift = _shift(theme);
    var note = 0;
    for (var b = 0; b < (bars ?? parts.length); b++) {
      final part = parts[b];
      light(b);
      final barLength = eighth * 8;
      if (theme.harmony) {
        for (final key in part.chord) {
          player.play(MidiChannels.harmony, key, 70, barLength);
        }
        player.play(MidiChannels.bass, part.bass, 80, barLength);
      }
      final starts = <int, MusicNote>{};
      var at = 0;
      for (final n in part.notes) {
        starts[at] = n;
        at += n.eighths;
      }
      for (var step = 0; step < 8; step++) {
        if (!mounted) return false;
        final n = starts[step];
        if (n != null) {
          player.play(
            MidiChannels.child,
            n.key + shift,
            velocities[note++],
            eighth * n.eighths * 0.9,
          );
        }
        for (final (at, key) in groove.hits) {
          if (at == step) {
            player.play(
              MidiChannels.drums,
              key,
              _config.drumVelocity,
              const Duration(milliseconds: 120),
            );
          }
        }
        if (!await wait(eighth)) return false;
      }
    }
    light(null);
    return true;
  }

  Future<void> _play(MusicTheme theme, {bool example = false}) async {
    final run = ++_run;
    player.stop(channels);
    setState(() => _playing = true);
    if (example) {
      await say((l10n, g) => l10n.capstoneExampleLine(g));
      if (!mounted || run != _run) return;
    }
    // A new instrument loads first, so that the melody, the chords, and the
    // drums start together.
    await _setUp(theme);
    if (!mounted || run != _run) return;
    final done = await _playTheme(theme);
    if (!mounted || run != _run) return;
    if (example) _setUp(_theme);
    setState(() {
      _playing = false;
      if (done && !example) _played = true;
    });
  }

  void _stop() {
    ++_run;
    player.stop(channels);
    setState(() {
      _playing = false;
      _bar = null;
    });
  }

  Future<void> _save() async {
    if (_playing) return;
    if (!_played) {
      await _play(_theme);
      if (!mounted || !_played) return;
    }
    final first = _record.add(_theme, _config.maxThemes);
    session.progress.musicModules['capstone'] = _record.toJson();
    session.recordTheme({
      'instrument': _theme.instrument,
      'partA': _theme.partA,
      'partB': _theme.partB,
      'form': _theme.form,
      'groove': _theme.groove,
      'dynamic': _theme.dynamic,
      'harmony': _theme.harmony,
      'bars': _theme.bars,
    }, first: first);
    setState(() => _played = false);
    await say((l10n, g) => l10n.capstoneSaved(g));
  }

  void _change(MusicTheme theme) {
    setState(() {
      _theme = theme;
      _played = false;
    });
  }

  void _playPart(ThemePart part) {
    if (_playing) return;
    player.stop(channels);
    final config = _config;
    playTune(
      this,
      MidiChannels.child,
      shiftTune(part.notes, _shift(_theme)),
      bpm: config.bpm,
      velocity: 90,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final config = _config;
    final label = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w700,
    );

    Widget row(String key, GenderedString title, List<Widget> chips) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 170,
            child: GestureDetector(
              key: Key('capstoneLabel_$key'),
              behavior: HitTestBehavior.opaque,
              onTap: () => say(title),
              child: ChildText(title, style: label),
            ),
          ),
          Expanded(child: Wrap(spacing: 12, runSpacing: 8, children: chips)),
        ],
      ),
    );

    Widget chip(String key, bool selected, Widget child, VoidCallback onTap) =>
        GestureDetector(
          key: Key(key),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Stitched(
            color: selected
                ? const Color(0xFFFFE082)
                : theme.colorScheme.surface,
            elevation: selected ? 3.5 : 1.5,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: child,
          ),
        );

    Widget parts(
      String key,
      List<ThemePart> list,
      String selected,
      MusicTheme Function(String id) update,
    ) => row(
      key,
      key == 'a'
          ? (l10n, g) => l10n.capstonePartA(g)
          : (l10n, g) => l10n.capstonePartB(g),
      [
        for (final p in list)
          chip(
            'capstonePart_${p.id}',
            p.id == selected,
            MelodyRoll(
              tune: p.notes,
              width: 150,
              height: 56,
              low: 58,
              high: 76,
              eighths: 8,
              color: key == 'a'
                  ? const Color(0xFFF4A3A8)
                  : const Color(0xFF9CC5E8),
            ),
            () {
              _change(update(p.id));
              _playPart(p);
            },
          ),
      ],
    );

    final instrument = _instrumentOf(_theme);
    return TaskScaffold(
      title: (l10n, g) => widget.module.name,
      session: session,
      popIn: popIn,
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.fromSTEB(32, 12, 260, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row('instrument', (l10n, g) => l10n.capstoneInstrument(g), [
              InstrumentChip(
                instrument: instrument,
                onTap: () async {
                  final picked = await chooseInstrument(context, session);
                  if (picked == null || !mounted) return;
                  _change(_theme.copyWith(instrument: picked.id));
                  _setUp(_theme);
                },
              ),
            ]),
            parts(
              'a',
              config.partsA,
              _theme.partA,
              (id) => _theme.copyWith(partA: id),
            ),
            parts(
              'b',
              config.partsB,
              _theme.partB,
              (id) => _theme.copyWith(partB: id),
            ),
            row('plan', (l10n, g) => l10n.capstonePlan(g), [
              for (final form in config.forms)
                chip(
                  'capstoneForm_$form',
                  form == _theme.form,
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    textDirection: TextDirection.ltr,
                    children: [
                      for (var i = 0; i < form.length; i++)
                        PhraseBadge(
                          shape: form[i] == 'a'
                              ? PhraseShape.circle
                              : PhraseShape.square,
                          color: form[i] == 'a' ? 0xFFF4A3A8 : 0xFF9CC5E8,
                          size: 44,
                          lit: _theme.form == form && _bar == i,
                        ),
                    ],
                  ),
                  () => _change(_theme.copyWith(form: form)),
                ),
            ]),
            row('drums', (l10n, g) => l10n.capstoneDrums(g), [
              for (final g in config.grooves)
                chip(
                  'capstoneGroove_${g.id}',
                  g.id == _theme.groove,
                  Text(g.name, style: label),
                  () {
                    _change(_theme.copyWith(groove: g.id));
                    TtsScope.of(context).speak(g.name);
                  },
                ),
            ]),
            row('loudness', (l10n, g) => l10n.capstoneLoudness(g), [
              for (final d in config.dynamics)
                chip(
                  'capstoneDynamic_${d.id}',
                  d.id == _theme.dynamic,
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LoudnessBars(
                        levels: [
                          for (var i = 0; i < 4; i++)
                            (d.from + (d.to - d.from) * i / 3) / 127,
                        ],
                        width: 60,
                        height: 40,
                      ),
                      const SizedBox(width: 8),
                      Text(d.name, style: label),
                    ],
                  ),
                  () {
                    _change(_theme.copyWith(dynamic: d.id));
                    TtsScope.of(context).speak(d.name);
                  },
                ),
            ]),
            row('chords', (l10n, g) => l10n.capstoneChords(g), [
              chip(
                'capstoneHarmony',
                _theme.harmony,
                Icon(
                  _theme.harmony
                      ? Icons.check_box_rounded
                      : Icons.check_box_outline_blank_rounded,
                  size: 40,
                ),
                () => _change(_theme.copyWith(harmony: !_theme.harmony)),
              ),
            ]),
          ],
        ),
      ),
      buttons: [
        FeltButton(
          key: const Key('capstoneExample'),
          icon: Icons.hearing_rounded,
          label: (l10n, g) => l10n.capstoneExample(g),
          big: false,
          onTap: () =>
              _playing ? _stop() : _play(config.example, example: true),
        ),
        FeltButton(
          key: const Key('capstonePlay'),
          icon: _playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
          label: _playing
              ? (l10n, g) => l10n.sequenceStop(g)
              : (l10n, g) => l10n.capstonePlay(g),
          onTap: () => _playing ? _stop() : _play(_theme),
        ),
        FeltButton(
          key: const Key('capstoneSave'),
          icon: Icons.save_rounded,
          label: (l10n, g) => l10n.capstoneSave(g),
          enabled: !_playing,
          onTap: _save,
        ),
      ],
    );
  }
}
