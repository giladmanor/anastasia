import 'package:anastasia/core/debug/debug_labels.dart';
import 'package:anastasia/core/debug/debug_labels_overlay.dart';
import 'package:anastasia/core/debug/debug_labels_store.dart';
import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/store/store_screen.dart';
import 'package:anastasia/games/music_lab/pitch/pitch_hear_it_screen.dart';
import 'package:anastasia/games/music_lab/pitch/pitch_module_screen.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/debug_dots.dart';
import '../support/label_map_files.dart';
import '../support/music_test_app.dart';
import '../support/test_game.dart';

DebugLabelsOverlayState overlay(WidgetTester tester) =>
    tester.state<DebugLabelsOverlayState>(find.byType(DebugLabelsOverlay));

/// Records the texts that the app copies to the clipboard.
List<String> recordClipboard(WidgetTester tester) {
  final copied = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      copied.add((call.arguments as Map)['text'] as String);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return copied;
}

/// Opens "Hear it" of the pitch module.
Future<MusicTestApp> openHearIt(WidgetTester tester, bool labels) async {
  final app = MusicTestApp(progressWith(instrument: 'grand_piano'), 0, labels);
  await app.pump(tester);
  await app.openPitch(tester);
  await tester.tap(find.byKey(const Key('pitchHearIt')));
  await tester.pumpAndSettle();
  expect(find.byType(PitchHearItScreen), findsOneWidget);
  return app;
}

/// Moves a mouse over [finder] until its tooltip shows.
Future<void> hover(WidgetTester tester, Finder finder) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await mouse.moveTo(tester.getCenter(finder));
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
}

void main() {
  for (final labels in [false, true]) {
    final mode = labels ? 'on' : 'off';

    testWidgets('With the debug labels $mode, the back button of a music task '
        'responds also with its tooltip in view', (tester) async {
      final copied = recordClipboard(tester);
      await openHearIt(tester, labels);
      final back = find.byType(BackButton);
      await hover(tester, back);
      if (labels) {
        // The tooltip of the back button gets a tag.
        expect(
          overlay(tester).snapshot.tags.map((t) => t.id),
          contains('PitchHearItScreen/TaskScaffold/text'),
        );
      }
      // Each point of the button goes to the button, also its bottom edge
      // near the tooltip.
      final rect = tester.getRect(back);
      await tester.tapAt(Offset(rect.center.dx, rect.bottom - 3));
      await tester.pumpAndSettle();
      expect(find.byType(PitchHearItScreen), findsNothing);
      expect(find.byType(PitchModuleScreen), findsOneWidget);
      expect(copied, isEmpty);
    });

    testWidgets('With the debug labels $mode, the star chip of a music task '
        'opens the star store', (tester) async {
      final copied = recordClipboard(tester);
      await openHearIt(tester, labels);
      final chip = find.byKey(const Key('musicStarChip'));
      final rect = tester.getRect(chip);
      // The top edge of the chip, where the tag of the count was before.
      await tester.tapAt(Offset(rect.center.dx, rect.top + 3));
      await tester.pumpAndSettle();
      expect(find.byType(StoreScreen), findsOneWidget);
      expect(copied, isEmpty);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(PitchHearItScreen), findsOneWidget);
    });
  }

  testWidgets('The dots of a music task are on the corners of their '
      'outlines and lie on a control only with no free corner', (tester) async {
    await openHearIt(tester, true);
    await hover(tester, find.byType(BackButton));
    final state = overlay(tester);
    final controls = state.snapshot.controls;
    for (final key in ['hearElevator', 'hearAnimals', 'musicStarChip']) {
      final rect = tester.getRect(find.byKey(Key(key)));
      expect(controls.any((c) => c.overlaps(rect)), isTrue, reason: key);
    }
    expectDotsOnOutlineCorners(state);
    // A dot lies on a control only if each corner of its outline is on a
    // control or on a different dot.
    for (final tag in state.snapshot.tags) {
      final dot = state.dotRect(tag.id)!;
      if (!controls.any(dot.overlaps)) continue;
      final others = [
        for (final t in state.snapshot.tags)
          if (t.id != tag.id) state.dotRect(t.id)!,
      ];
      for (final corner in cornersOf(state.outlineRect(tag.id)!)) {
        final area = Rect.fromCenter(
          center: corner,
          width: dot.width,
          height: dot.height,
        );
        expect(
          controls.any(area.overlaps) || others.any(area.overlaps),
          isTrue,
          reason: '${tag.id}: the corner $corner is free',
        );
      }
    }
  });

  testWidgets('The dots of the cross math number pad are on the corners of '
      'their outlines, and the pad still gets the taps', (tester) async {
    final copied = recordClipboard(tester);
    final controller = DebugLabelsController(
      store: MemoryDebugLabelsStore(enabled: true),
      loadMap: () async => repositoryLabelMap(),
    );
    addTearDown(controller.dispose);
    await controller.load();
    final game = TestGame('level_00', 1, debugLabels: controller);
    await game.start(tester);
    final state = overlay(tester);
    expect(state.active, isTrue);
    final padIds = [
      for (final tag in state.snapshot.tags)
        if (tag.id.contains('PadKey[pad_')) tag.id,
    ];
    expect(padIds.length, greaterThanOrEqualTo(10), reason: '$padIds');
    expectDotsOnOutlineCorners(state);

    // A click on each digit of the correct value goes to the pad, also on
    // the dot of the key.
    final cell = game.solveOrder.first;
    await tester.tap(find.byKey(Key('cell_${cell.id}')));
    await tester.pump();
    for (final digit in '${game.puzzle.solution[cell]!}'.split('')) {
      final id = padIds.firstWhere((id) => id.contains('PadKey[pad_$digit]'));
      await tester.tapAt(state.dotCenter(id)!);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(game.eventsOf(GameEventType.cellCorrect), hasLength(1));
    expect(copied, isEmpty);
  });

  testWidgets('A dot that must lie on a control passes a click to it; '
      'Option+click copies the ID', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final copied = recordClipboard(tester);
    final controller = DebugLabelsController(
      store: MemoryDebugLabelsStore(enabled: true),
      loadMap: () async => repositoryLabelMap(),
    );
    addTearDown(controller.dispose);
    await controller.load();
    final taps = <int>[];
    // A grid of small buttons with no free space: each place of the dot is
    // on a button.
    await tester.pumpWidget(
      DebugLabelsScope(
        controller: controller,
        child: MaterialApp(
          builder: (context, child) => DebugLabelsOverlay(child: child!),
          home: Column(
            children: [
              for (var row = 0; row < 10; row++)
                Expanded(
                  child: Row(
                    children: [
                      for (var col = 0; col < 4; col++)
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => taps.add(row * 4 + col),
                            child: Center(
                              child: Text(
                                row == 5 && col == 1 ? '42' : '',
                                textDirection: TextDirection.ltr,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final state = overlay(tester);
    final tag = state.snapshot.tags.single;
    final dot = state.dotCenter(tag.id)!;
    expect(state.snapshot.controls.any((c) => c.contains(dot)), isTrue);

    // A plain click on the dot goes to the button below it.
    await tester.tapAt(dot);
    await tester.pump();
    expect(taps, hasLength(1));
    expect(copied, isEmpty);

    // Option+click (Alt+click) copies the ID and does not reach the button.
    await simulateKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.tapAt(dot);
    await tester.pump();
    await simulateKeyUpEvent(LogicalKeyboardKey.altLeft);
    expect(copied, [tag.id]);
    expect(taps, hasLength(1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('With the hover tracking on, the app still gets its taps, '
      'drags, scrolls, and hovers', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final copied = recordClipboard(tester);
    final controller = DebugLabelsController(
      store: MemoryDebugLabelsStore(enabled: true),
      loadMap: () async => repositoryLabelMap(),
    );
    addTearDown(controller.dispose);
    await controller.load();
    final taps = <int>[];
    var enters = 0;
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      DebugLabelsScope(
        controller: controller,
        child: MaterialApp(
          builder: (context, child) => DebugLabelsOverlay(child: child!),
          home: MouseRegion(
            onEnter: (_) => enters++,
            child: ListView.builder(
              controller: scroll,
              itemCount: 100,
              itemBuilder: (context, i) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps.add(i),
                child: SizedBox(
                  height: 50,
                  child: Center(child: Text('item $i')),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final state = overlay(tester);
    expect(state.active, isTrue);
    expect(state.snapshot.tags, isNotEmpty);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(400, 300));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(const Offset(400, 125));
    await tester.pump();
    // The overlay and the app see the same hover.
    expect(state.hoveredId, isNotNull);
    expect(enters, 1);

    // A click at the center of a row (on its text) goes to the row.
    await tester.tapAt(const Offset(400, 125));
    await tester.pump();
    expect(taps, [2]);

    // A drag scrolls the list.
    await tester.dragFrom(const Offset(400, 400), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(100));

    // A scroll wheel scrolls the list too.
    final before = scroll.offset;
    await tester.sendEventToBinding(
      const PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        position: Offset(400, 300),
        scrollDelta: Offset(0, 100),
      ),
    );
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(before));
    expect(copied, isEmpty);
  });
}
