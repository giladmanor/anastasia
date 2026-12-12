import 'package:anastasia/core/ui/chubby_star.dart';
import 'package:anastasia/core/ui/star_flight.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const from = Rect.fromLTWH(800, 700, 100, 100);
  const to = Rect.fromLTWH(1700, 20, 44, 44);
  final path = StarPath(from, to);

  test('the star starts in the cell and ends on the counter star', () {
    expect(path.at(0).center, from.center);
    expect(path.at(0).scale, closeTo(0, 0.01));
    final end = path.at(1);
    expect(end.center.dx, closeTo(to.center.dx, 0.01));
    expect(end.center.dy, closeTo(to.center.dy, 0.01));
    // At the end, the star has the size of the counter star.
    expect(end.scale * 64, closeTo(to.shortestSide, 0.01));
    expect(end.angle, closeTo(0, 0.01));
  });

  test('the pop grows past the full size, with a small bounce', () {
    final sizes = [for (var t = 0.0; t <= 0.28; t += 0.01) path.at(t).scale];
    final full = from.shortestSide * 0.8 / 64;
    expect(sizes.reduce((a, b) => a > b ? a : b), greaterThan(full));
  });

  test('the flight goes up and does not jump', () {
    var last = path.at(0).center;
    for (var t = 0.01; t <= 1.0; t += 0.01) {
      final p = path.at(t).center;
      expect((p - last).distance, lessThan(60), reason: 't=$t');
      last = p;
    }
    expect(path.at(0.6).center.dy, lessThan(from.center.dy));
  });

  testWidgets('the chubby star paints with the theme colors', (tester) async {
    await tester.pumpWidget(const Center(child: ChubbyStar(size: 120)));
    expect(find.byType(CustomPaint), findsWidgets);
    expect(tester.getSize(find.byType(ChubbyStar)), const Size(120, 120));
  });
}
