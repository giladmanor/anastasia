import 'dart:io';

import 'package:anastasia/games/music_lab/logic/instrument_library.dart';
import 'package:anastasia/games/music_lab/logic/music_graph.dart';
import 'package:anastasia/games/music_lab/logic/pitch_config.dart';
import 'package:anastasia/games/music_lab/logic/rhythm_config.dart';
import 'package:anastasia/games/music_lab/logic/timbre.dart';
import 'package:anastasia/games/music_lab/logic/capstone.dart';
import 'package:anastasia/games/music_lab/logic/form.dart';
import 'package:anastasia/games/music_lab/logic/harmony.dart';
import 'package:anastasia/games/music_lab/logic/melody.dart';
import 'package:anastasia/games/music_lab/logic/dynamics.dart';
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
  timbre: TimbreConfig.parse(
    File(timbreAsset).readAsStringSync(),
    name: timbreAsset,
  ),
  capstone: CapstoneConfig.parse(
    File(capstoneAsset).readAsStringSync(),
    name: capstoneAsset,
  ),
  form: FormConfig.parse(File(formAsset).readAsStringSync(), name: formAsset),
  harmony: HarmonyConfig.parse(
    File(harmonyAsset).readAsStringSync(),
    name: harmonyAsset,
  ),
  melody: MelodyConfig.parse(
    File(melodyAsset).readAsStringSync(),
    name: melodyAsset,
  ),
  dynamics: DynamicsConfig.parse(
    File(dynamicsAsset).readAsStringSync(),
    name: dynamicsAsset,
  ),
);
