import 'dart:io';
import 'dart:typed_data';

/// Reads the (bank, program) of each preset in an SF2 file.
Set<(int, int)> soundFontPresets(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  String id(int at) => String.fromCharCodes(bytes.sublist(at, at + 4));
  // Find the "phdr" chunk inside the "pdta" list.
  for (var at = 12; at + 8 <= bytes.length;) {
    final size = data.getUint32(at + 4, Endian.little);
    if (id(at) == 'LIST' && id(at + 8) == 'pdta') {
      var sub = at + 12;
      while (sub < at + 8 + size) {
        final subSize = data.getUint32(sub + 4, Endian.little);
        if (id(sub) == 'phdr') {
          final presets = <(int, int)>{};
          // 38 bytes for each record. The last record is "EOP".
          for (var r = sub + 8; r + 38 <= sub + 8 + subSize - 38; r += 38) {
            final program = data.getUint16(r + 20, Endian.little);
            final bank = data.getUint16(r + 22, Endian.little);
            presets.add((bank, program));
          }
          return presets;
        }
        sub += 8 + subSize + (subSize & 1);
      }
    }
    at += 8 + size + (size & 1);
  }
  throw StateError('no phdr chunk in $path');
}
