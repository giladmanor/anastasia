import 'dart:io';
import 'dart:typed_data';

import 'package:anastasia/core/midi/midi_service.dart';
import 'package:anastasia/core/midi/soundfont_midi_service.dart';
import 'package:anastasia/games/music_lab/logic/instrument_library.dart';
import 'package:anastasia/games/music_lab/logic/music_data_errors.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/music_files.dart';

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

const String _valid = '''
families:
  - id: piano
    name: פסנתרים
    gm_family: 1
    color: "#E8A0BF"
    image: grand_piano.png
    instruments:
      - id: grand_piano
        name: פסנתר
        program: 1
        range: [33, 96]
drums:
  id: drums
  name: תופים
  color: "#B39DDB"
  image: drum_kit.png
  kits:
    - id: standard_kit
      name: מערכת תופים
      program: 1
''';

List<String> errorsOf(String text) {
  try {
    InstrumentLibrary.parse(text);
  } on MusicDataException catch (e) {
    return e.errors;
  }
  fail('the data is valid');
}

void main() {
  group('The instrument data of the repository', () {
    final library = loadMusicLabFiles().instruments;

    test('has 6 to 8 families with 3 or 4 instruments each', () {
      expect(library.families.length, inInclusiveRange(6, 8));
      for (final family in library.families) {
        expect(
          family.instruments.length,
          inInclusiveRange(3, 4),
          reason: family.id,
        );
      }
      expect(library.drums, isNotNull);
    });

    test('has no excluded family and no Gunshot', () {
      for (final family in library.families) {
        expect(excludedGmFamilies, isNot(contains(family.gmFamily)));
      }
      for (final instrument in library.instruments) {
        expect(instrument.program, isNot(gunshotProgram));
        expect(instrument.midiProgram, instrument.program - 1);
      }
    });

    test('each instrument and drum kit is in the SoundFont', () {
      final presets = soundFontPresets(defaultSoundFontAsset);
      for (final instrument in library.instruments) {
        expect(
          presets,
          contains((0, instrument.midiProgram)),
          reason: instrument.id,
        );
      }
      for (final kit in library.drums!.kits) {
        expect(presets, contains((drumBank, kit.midiProgram)));
      }
    });

    test('the SoundFont file is smaller than 30 MB', () {
      expect(File(defaultSoundFontAsset).lengthSync(), lessThan(30000000));
    });
  });

  group('InstrumentLibrary.parse', () {
    test('reads valid data', () {
      final library = InstrumentLibrary.parse(_valid);
      final piano = library.instrument('grand_piano')!;
      expect(piano.low, 33);
      expect(piano.high, 96);
      expect(piano.familyId, 'piano');
      expect(library.families.single.color, 0xFFE8A0BF);
      expect(library.drums!.kits.single.midiProgram, 0);
      expect(library.defaultInstrument, same(piano));
      expect(library.instrument('nothing'), isNull);
    });

    test('gives all the errors in one exception', () {
      final errors = errorsOf('''
families:
  - id: sfx
    name: אפקטים
    gm_family: 16
    color: "#123456"
    instruments:
      - id: gun
        name: יריה
        program: 128
        range: [40, 80]
  - id: Piano
    name: ""
    gm_family: 1
    color: pink
    instruments:
      - id: tiny
        name: קטן
        program: 9
        range: [60, 65]
      - id: tiny
        name: קטן
        program: 2
        range: [60]
''');
      expect(errors, contains(contains('GM family 16 is not permitted')));
      expect(errors, contains(contains('Gunshot')));
      expect(errors, contains(contains('"id" must be a lower-case ID')));
      expect(errors, contains(contains('"name" must be a text')));
      expect(errors, contains(contains('"color" must be a color')));
      expect(errors, contains(contains('not in the GM family 1')));
      expect(errors, contains(contains('12 semitones or more')));
      expect(errors, contains(contains('the ID "tiny" is also in')));
      expect(errors, contains(contains('"range" must be [low, high]')));
    });

    test('refuses a file that is not valid YAML or has no families', () {
      expect(errorsOf('families: [').single, contains('not valid YAML'));
      expect(errorsOf('x: 1').single, contains('"families" list'));
    });
  });

  group('instrument pictures', () {
    final library = loadMusicLabFiles().instruments;

    test('each family, instrument, and the drums have a picture file', () {
      final paths = {
        for (final f in library.families) f.image,
        for (final i in library.instruments) i.image,
        library.drums!.image,
      };
      for (final path in paths) {
        expect(path, startsWith(instrumentPicturesDir));
        expect(File(path).existsSync(), isTrue, reason: path);
        final name = path.substring(instrumentPicturesDir.length);
        expect(
          File('${instrumentPicturesDir}2.0x/$name').existsSync(),
          isTrue,
          reason: '2.0x/$name',
        );
      }
    });

    test('an instrument without a picture shows the picture of its family', () {
      final harpsichord = library.instrument('harpsichord')!;
      expect(harpsichord.image, library.family('piano')!.image);
    });

    test('a bad picture name is an error', () {
      expect(
        () => InstrumentLibrary.parse(
          'families:\n'
          '  - id: piano\n'
          '    name: p\n'
          '    gm_family: 1\n'
          '    color: "#FFFFFF"\n'
          '    image: ../x.png\n'
          '    instruments:\n'
          '      - id: a\n'
          '        name: a\n'
          '        program: 1\n'
          '        range: [40, 80]\n',
        ),
        throwsA(isA<MusicDataException>()),
      );
    });
  });
}
