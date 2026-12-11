import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../../../l10n/app_localizations.dart';

/// The large number pad: 0–9, delete, and "OK" (brief, section 5.4).
///
/// The pad has the layout of a phone pad, from left to right, also in the
/// RTL app.
class NumberPad extends StatelessWidget {
  const NumberPad({
    super.key,
    required this.keySize,
    required this.enabled,
    required this.onDigit,
    required this.onDelete,
    required this.onOk,
  });

  /// The size of one key. The child UI needs at least 64 dp.
  final double keySize;
  final bool enabled;
  final ValueChanged<int> onDigit;
  final VoidCallback onDelete;
  final VoidCallback onOk;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    Widget key({
      required Key id,
      required Widget child,
      required VoidCallback onPressed,
      Color? color,
      String? tooltip,
    }) {
      final button = Padding(
        padding: EdgeInsets.all(keySize * 0.06),
        child: SizedBox.square(
          dimension: keySize,
          child: FilledButton.tonal(
            key: id,
            style: FilledButton.styleFrom(
              padding: EdgeInsets.zero,
              backgroundColor: color,
              // A light felt key: rose thread, not the cream thread of the
              // filled buttons.
              shape: StitchedBorder(
                borderRadius: BorderRadius.circular(keySize * 0.25),
                stitch: ThemePackTheme.of(context).stitches.onLight,
              ),
            ),
            onPressed: enabled ? onPressed : null,
            child: child,
          ),
        ),
      );
      return tooltip == null
          ? button
          : Tooltip(message: tooltip, child: button);
    }

    Widget digit(int d) => key(
      id: Key('pad_$d'),
      onPressed: () => onDigit(d),
      child: Text(
        '$d',
        style: TextStyle(fontSize: keySize * 0.45, fontWeight: FontWeight.w600),
      ),
    );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final row in const [
            [1, 2, 3],
            [4, 5, 6],
            [7, 8, 9],
          ])
            Row(
              mainAxisSize: MainAxisSize.min,
              children: row.map(digit).toList(),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              key(
                id: const Key('pad_delete'),
                tooltip: l10n.deleteTooltip,
                onPressed: onDelete,
                child: Icon(Icons.backspace_outlined, size: keySize * 0.4),
              ),
              digit(0),
              key(
                id: const Key('pad_ok'),
                tooltip: l10n.okTooltip,
                color: scheme.primaryContainer,
                onPressed: onOk,
                child: Icon(Icons.check_rounded, size: keySize * 0.5),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
