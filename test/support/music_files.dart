import 'dart:io';

import 'package:anastasia/games/music_lab/logic/instrument_library.dart';
import 'package:anastasia/games/music_lab/logic/music_graph.dart';
import 'package:anastasia/games/music_lab/logic/pitch_config.dart';
import 'package:anastasia/games/music_lab/logic/rhythm_config.dart';
import 'package:anastasia/games/music_lab/music_lab_data.dart';

/// Loads the music lab data of the repository from the files (not the
/// assets).
MusicLabData loadMusicLabFiles() => MusicLabData(
  instruments: InstrumentLibrary.parse(
    File(instrumentsAsset).readAsStringSync(),
    name: instrumentsAsset,
  ),
  graph: MusicGraph.parse(
    File(modulesAsset).readAsStringSync(),
    name: modulesAsset,
  ),
  pitch: PitchConfig.parse(
    File(pitchAsset).readAsStringSync(),
    name: pitchAsset,
  ),
  rhythm: RhythmConfig.parse(
    File(rhythmAsset).readAsStringSync(),
    name: rhythmAsset,
  ),
);
