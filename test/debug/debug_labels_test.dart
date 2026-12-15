import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/debug/debug_labels_overlay.dart';
import 'package:anastasia/core/debug/debug_labels_store.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/store/store_scope.dart';
import 'package:anastasia/core/tts/voice_check_store.dart';
import 'package:anastasia/games/music_lab/music_lab_data.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/debug_dots.dart';
import '../support/fake_midi.dart';
import '../support/fake_tts.dart';
import '../support/label_map_files.dart';
import '../support/music_files.dart';
import '../support/store_files.dart';
import '../support/test_profiles.dart';

AnastasiaApp debugApp(MemoryDebugLabelsStore store) => AnastasiaApp(
  tts: FakeTtsService(),
  midi: RecordingMidiService(),
  storeData: StoreData.of(loadStoreCatalogFiles()),
  voiceCheckStore: MemoryVoiceCheckStore(),
  progressRepository: MemoryProgressRepository(),
  profileRepository: profilesOf(),
  debugLabelsStore: store,
  debugLabelMap: () async => repositoryLabelMap(),
);

DebugLabelsOverlayState overlay(WidgetTester tester) =>
    tester.state<DebugLabelsOverlayState>(find.byType(DebugLabelsOverlay));

List<String> idsOnScreen(WidgetTester tester) =>
    overlay(tester).snapshot.tags.map((tag) => tag.id).toList();

/// Checks that each tag ID on screen is unique.
void expectUniqueIds(WidgetTester tester) {
  final ids = idsOnScreen(tester);
  expect(ids, isNotEmpty);
  expect(ids.toSet().length, ids.length, reason: ids.join('\n'));
}

void main() {
  testWidgets('With the mode off, no tag shows', (tester) async {
    await tester.pumpWidget(debugApp(MemoryDebugLabelsStore()));
    await tester.pumpAndSettle();

    expect(overlay(tester).active, isFalse);
    expect(overlay(tester).snapshot.tags, isEmpty);
    expect(find.byKey(const Key('debugLabelsLayer')), findsNothing);
  });

  testWidgets('With the mode on, the home screen shows the tag IDs', (
    tester,
  ) async {
    await tester.pumpWidget(debugApp(MemoryDebugLabelsStore(enabled: true)));
    await tester.pumpAndSettle();

    expect(overlay(tester).active, isTrue);
    expect(find.byKey(const Key('debugLabelsLayer')), findsOneWidget);
    final ids = idsOnScreen(tester);
    expect(ids, contains('HomeScreen/[game_cross_math]/crossMathName'));
    expect(ids.any((id) => id.endsWith('/greetingName')), isTrue);
    // The star count is not from the ARB files. It gets a neutral tag.
    expect(ids.any((id) => id.endsWith('/text')), isTrue);
    expect(overlay(tester).snapshot.screen, 'HomeScreen');
    expectUniqueIds(tester);

    final tag = overlay(tester).snapshot.tags
        .firstWhere((t) => t.id.endsWith('/crossMathName'));
    // The tag is at the text on screen.
    expect(tester.getRect(find.text('תשבץ מספרים')).overlaps(tag.rect), isTrue);
  });

  testWidgets('The tags show only the texts of the top screen', (tester) async {
    await tester.pumpWidget(debugApp(MemoryDebugLabelsStore(enabled: true)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('settingsButton')));
    await tester.pumpAndSettle();

    final ids = idsOnScreen(tester);
    expect(ids.any((id) => id.startsWith('SettingsScreen/')), isTrue);
    expect(ids.any((id) => id.startsWith('HomeScreen/')), isFalse);
    expect(overlay(tester).snapshot.screen, 'SettingsScreen');
    expectUniqueIds(tester);
  });

  testWidgets('The IDs are unique on the music lab and the store screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1200);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MusicLabScope(
        data: Future.value(loadMusicLabFiles()),
        child: debugApp(MemoryDebugLabelsStore(enabled: true)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('game_music_lab')));
    await tester.pumpAndSettle();
    expect(overlay(tester).snapshot.screen, 'MusicLabScreen');
    expectUniqueIds(tester);
    // The module names come from the YAML data. Each tile has its key.
    expect(
      idsOnScreen(tester),
      contains(
        'MusicLabScreen/ModuleTile[musicModule_pitch]/modules.yaml:pitch.name',
      ),
    );
    // The same ARB text on several tiles: the key of each tile makes the
    // IDs unique.
    final locked = idsOnScreen(tester)
        .where((id) => id.endsWith('/musicLockedNeeds'))
        .toList();
    expect(locked.length, greaterThan(1));

    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('homeStarChip')));
    await tester.pumpAndSettle();
    expect(overlay(tester).snapshot.screen, 'StoreScreen');
    expectUniqueIds(tester);
    expect(
      idsOnScreen(tester)
          .any((id) => id.endsWith('characters.yaml:pinky.name')),
      isTrue,
    );
  });

  testWidgets('Each visible text gets a magenta dot with a white ring and '
      'a black ring on a corner of its outline', (tester) async {
    await tester.pumpWidget(debugApp(MemoryDebugLabelsStore(enabled: true)));
    await tester.pumpAndSettle();

    final state = overlay(tester);
    expect(state.snapshot.tags, isNotEmpty);
    for (final tag in state.snapshot.tags) {
      final center = state.dotCenter(tag.id);
      expect(center, isNotNull, reason: tag.id);
      expect(state.dotRadius(tag.id), 3);
      expect(state.dotColor(tag.id), magentaDot);
      // The tap area is larger than the dot with its two rings (radius 5).
      expect(state.dotRect(tag.id)!.width, greaterThanOrEqualTo(10));
      expectDotWithRings(center!, 3, magentaDot);
    }
    expectDotsOnOutlineCorners(state);
    // The outline is the area of the text, less half its stroke.
    final greeting = state.snapshot.tags.firstWhere(
      (t) => t.id.endsWith('/greetingName'),
    );
    expect(state.outlineRect(greeting.id), greeting.rect.deflate(0.5));
  });

  testWidgets('A tap on a dot copies its ID, turns the dot green, and does '
      'not reach the app; on a control, only Option+click copies', (
    tester,
  ) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(debugApp(MemoryDebugLabelsStore(enabled: true)));
    await tester.pumpAndSettle();

    final state = overlay(tester);
    final controls = state.snapshot.controls;
    // A dot that is not on a control takes a plain tap.
    final free = state.snapshot.tags
        .map((t) => t.id)
        .firstWhere((id) => !controls.any(state.dotRect(id)!.overlaps));
    // A point in the tap area, a little away from the center of the dot.
    await tester.tapAt(state.dotCenter(free)! + const Offset(2, 2));
    await tester.pump();

    expect(copied, [free]);
    expect(state.copiedId, free);
    expect(state.dotColor(free), greenDot);
    // The green dot has the two rings too.
    expectDotWithRings(state.dotCenter(free)!, 3, greenDot);
    expect(state.snapshot.screen, 'HomeScreen');

    await tester.pump(const Duration(seconds: 1));
    expect(state.copiedId, isNull);
    expect(state.dotColor(free), magentaDot);

    // The dot of the name of the game is on a corner of the name, on the
    // tile of the game. Option+click (Alt+click) copies its ID and does not
    // open the game.
    const id = 'HomeScreen/[game_cross_math]/crossMathName';
    final dot = state.dotCenter(id)!;
    expect(controls.any((c) => c.contains(dot)), isTrue);
    await simulateKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.tapAt(dot);
    await tester.pump();
    await simulateKeyUpEvent(LogicalKeyboardKey.altLeft);
    expect(copied, [free, id]);
    expect(state.dotColor(id), greenDot);
    expect(state.snapshot.screen, 'HomeScreen');
    await tester.pump(const Duration(seconds: 1));

    // A plain click on the same dot goes to the tile and opens the game.
    await tester.tapAt(dot);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(copied, [free, id]);
    expect(overlay(tester).snapshot.screen, 'CrossMathScreen');
  });

  testWidgets('A hover outlines the text and makes its dot larger', (
    tester,
  ) async {
    await tester.pumpWidget(debugApp(MemoryDebugLabelsStore(enabled: true)));
    await tester.pumpAndSettle();

    const id = 'HomeScreen/[game_cross_math]/crossMathName';
    final state = overlay(tester);
    final rect = state.snapshot.tags.firstWhere((t) => t.id == id).rect;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await tester.pump();

    final center = state.dotCenter(id)!;
    await mouse.moveTo(rect.center);
    await tester.pump();
    expect(state.hoveredId, id);
    expect(state.dotRadius(id), 6);
    // The tap area of the dot below the mouse is larger too, and larger
    // than the dot with its two rings (radius 8).
    expect(state.dotRect(id)!.width, greaterThan(14));
    expect(state.dotRect(id)!.width, greaterThanOrEqualTo(16));
    // The large dot stays on the same corner of the outline that it draws.
    expect(state.dotCenter(id), center);
    final outline = state.outlineRect(id)!;
    expect(cornersOf(outline), contains(center));
    expect(debugLabelsPaint, paints..rect(rect: outline));
    expectDotWithRings(center, 6, magentaDot);

    // The mouse on the dot keeps the hover.
    await mouse.moveTo(state.dotCenter(id)!);
    await tester.pump();
    expect(state.hoveredId, id);

    // Away from the text: no outline, and the small dot again.
    await mouse.moveTo(const Offset(1, 1));
    await tester.pump();
    expect(state.hoveredId, isNull);
    expect(state.dotRadius(id), 3);

    // The mouse goes back, then leaves the window.
    await mouse.moveTo(rect.center);
    await tester.pump();
    expect(state.hoveredId, id);
    await mouse.removePointer();
    await tester.pump();
    expect(state.hoveredId, isNull);
    await mouse.addPointer(location: Offset.zero);
  });

  testWidgets('The settings switch saves the value', (tester) async {
    final store = MemoryDebugLabelsStore();
    await tester.pumpWidget(debugApp(store));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('settingsButton')));
    await tester.pumpAndSettle();

    final toggle = find.byKey(const Key('debugLabelsSwitch'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(store.enabled, isTrue);
    expect(overlay(tester).active, isTrue);
    expect(
      idsOnScreen(tester).any((id) => id.endsWith('/settingsDebugLabels')),
      isTrue,
    );

    // The tap goes to the switch, not to a tag.
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(store.enabled, isFalse);
    expect(overlay(tester).active, isFalse);
  });

  testWidgets('Cmd+Shift+D toggles the mode', (tester) async {
    final store = MemoryDebugLabelsStore();
    await tester.pumpWidget(debugApp(store));
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();

    expect(store.enabled, isTrue);
    expect(overlay(tester).active, isTrue);
  });
}
