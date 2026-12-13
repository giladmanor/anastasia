import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../../../core/tts/tts_scope.dart';
import '../../../core/ui/child_text.dart';
import '../logic/instrument_library.dart';

/// Opens the instrument picker. Returns the chosen instrument, or null if
/// the child closes the picker.
Future<Instrument?> pickInstrument(
  BuildContext context,
  InstrumentLibrary library,
) => Navigator.of(context).push<Instrument>(
  MaterialPageRoute(builder: (_) => InstrumentPicker(library: library)),
);

/// The instrument picker in two steps (brief, section 13.2.6).
///
/// Step 1 shows one felt card for each family. Step 2 shows the 3 or 4
/// instruments of the family. A tap on a card speaks its name. The drum kits
/// have no pitch, so this picker does not show them.
///
/// Each card shows the picture of the family or of the instrument on felt
/// in the color of the family (`assets/instruments/`).
class InstrumentPicker extends StatefulWidget {
  const InstrumentPicker({super.key, required this.library});

  final InstrumentLibrary library;

  @override
  State<InstrumentPicker> createState() => _InstrumentPickerState();
}

class _InstrumentPickerState extends State<InstrumentPicker> {
  InstrumentFamily? _family;
  bool _spoken = false;

  void _speak(GenderedString line) =>
      TtsScope.of(context).speak(ChildText.resolve(context, line));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_spoken) return;
    _spoken = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _speak((l10n, g) => l10n.instrumentPickFamily(g));
    });
  }

  void _openFamily(InstrumentFamily family) {
    TtsScope.of(context).speak(family.name);
    setState(() => _family = family);
  }

  void _choose(Instrument instrument) {
    _speak((l10n, g) => l10n.instrumentChosen(g, instrument.name));
    Navigator.of(context).pop(instrument);
  }

  @override
  Widget build(BuildContext context) {
    final family = _family;
    final theme = Theme.of(context);
    return PopScope(
      canPop: family == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _family = null);
      },
      child: Scaffold(
        appBar: AppBar(
          title: ChildText(
            family == null
                ? (l10n, g) => l10n.instrumentPickFamily(g)
                : (l10n, g) => l10n.instrumentPickInstrument(g),
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 24,
              runSpacing: 24,
              children: family == null
                  ? [
                      for (final f in widget.library.families)
                        _PickerCard(
                          key: Key('instrumentFamily_${f.id}'),
                          name: f.name,
                          image: f.image,
                          color: Color(f.color),
                          onTap: () => _openFamily(f),
                        ),
                    ]
                  : [
                      for (final i in family.instruments)
                        _PickerCard(
                          key: Key('instrument_${i.id}'),
                          name: i.name,
                          image: i.image,
                          color: Color.lerp(
                            Color(family.color),
                            theme.colorScheme.surface,
                            0.35,
                          )!,
                          onTap: () => _choose(i),
                        ),
                    ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A felt card with the picture and the name.
class _PickerCard extends StatelessWidget {
  const _PickerCard({
    super.key,
    required this.name,
    required this.image,
    required this.color,
    required this.onTap,
  });

  final String name;
  final String image;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const ink = Color(0xFF3B2232);
    return Semantics(
      button: true,
      label: name,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 220,
          height: 200,
          child: Stitched(
            color: color,
            elevation: 2,
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: Image.asset(
                    image,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox.expand(),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
