import 'package:anastasia/core/debug/debug_labels.dart';
import 'package:anastasia/core/debug/debug_labels_overlay.dart';
import 'package:anastasia/core/debug/debug_labels_store.dart';
import 'package:anastasia/core/store/store_screen.dart';
import 'package:anastasia/games/music_lab/pitch/pitch_hear_it_screen.dart';
import 'package:anastasia/games/music_lab/pitch/pitch_module_screen.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/label_map_files.dart';
import '../support/music_test_app.dart';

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

  testWidgets('The tags of a music task do not lie on its controls', (
    tester,
  ) async {
    await openHearIt(tester, true);
    await hover(tester, find.byType(BackButton));
    final state = overlay(tester);
    final controls = state.snapshot.controls;
    for (final key in ['hearElevator', 'hearAnimals', 'musicStarChip']) {
      final rect = tester.getRect(find.byKey(Key(key)));
      expect(controls.any((c) => c.overlaps(rect)), isTrue, reason: key);
    }
    for (final tag in state.snapshot.tags) {
      final chip = state.chipRect(tag.id)!;
      expect(
        controls.where(chip.overlaps),
        isEmpty,
        reason: '${tag.id} at $chip',
      );
    }
  });

  testWidgets('A tag that must lie on a control passes a click to it; '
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
    // A grid of small buttons with no free space: each place of the tag is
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
    final chip = state.chipRect(tag.id)!;
    expect(state.snapshot.controls.any(chip.overlaps), isTrue);

    // A plain click on the tag goes to the button below it.
    await tester.tapAt(chip.center);
    await tester.pump();
    expect(taps, hasLength(1));
    expect(copied, isEmpty);

    // Option+click (Alt+click) copies the ID and does not reach the button.
    await simulateKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.tapAt(chip.center);
    await tester.pump();
    await simulateKeyUpEvent(LogicalKeyboardKey.altLeft);
    expect(copied, [tag.id]);
    expect(taps, hasLength(1));
    await tester.pump(const Duration(seconds: 1));
  });
}
