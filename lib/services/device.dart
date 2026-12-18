import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/colony.dart';
import '../game/nest.dart';
import '../game/save.dart';
import '../game/weaver.dart';

class Device {
  Device([this.storage]);
  final SharedPreferencesAsync? storage;
  final _players = <String, AudioPlayer>{};
  bool sound = true;
  bool particles = true;
  bool canSave = true;
  Colony? saved;
  WeaverNest? weaver;
  static const weaverKey = 'antLife.weaver.v1';
  static const key = 'antLife.colony.v1';
  static const historyKey = 'antLife.plays.v1';
  final _plays = <Species, int>{};
  bool _last2D = false;

  bool get resume2D => weaver != null && (_last2D || saved == null);
  Species? get lastSpecies => resume2D ? Species.weaver : saved?.species;

  Species? get favourite {
    var best = lastSpecies;
    for (final type in _plays.keys) {
      if (_plays[type]! > (_plays[best] ?? 0)) best = type;
    }
    return best;
  }

  // Record starts and resumes here so autosaves never count as extra plays.
  Future<void> enterColony(Colony colony) async {
    await Future.wait([save(colony), _recordPlay(colony.species, in2D: false)]);
  }

  Future<void> enterWeaver(WeaverNest nest) async {
    await Future.wait([
      saveWeaver(nest),
      _recordPlay(Species.weaver, in2D: true),
    ]);
  }

  Future<void> _recordPlay(Species type, {required bool in2D}) async {
    _last2D = in2D;
    _plays[type] = (_plays[type] ?? 0) + 1;
    try {
      await storage?.setString(
        historyKey,
        jsonEncode({
          'last2D': in2D,
          for (final entry in _plays.entries) entry.key.name: entry.value,
        }),
      );
    } catch (error) {
      debugPrint('Play counts are temporary: $error');
    }
  }

  Future<void> load() async {
    try {
      sound = await storage?.getBool('sound') ?? true;
      particles = await storage?.getBool('particles') ?? true;
      final data = await storage?.getString(key);
      if (data != null) saved = decodeColony(data);
    } catch (error) {
      debugPrint('Could not load colony: $error');
      canSave = false;
    }
    try {
      final data = await storage?.getString(weaverKey);
      if (data != null) weaver = WeaverNest.decode(data);
    } catch (error) {
      debugPrint('Could not load 2D nest: $error');
    }
    try {
      final history = jsonDecode(await storage?.getString(historyKey) ?? '{}');
      _last2D = history['last2D'] == true;
      for (final type in Species.values) {
        final count = history[type.name];
        if (count is int && count > 0) _plays[type] = count;
      }
    } catch (error) {
      debugPrint('Could not load play counts: $error');
    }
    // A colony saved before play counts existed has been played at least once.
    if (_plays.isEmpty && lastSpecies != null) _plays[lastSpecies!] = 1;
  }

  Future<void> saveWeaver(WeaverNest nest) async {
    weaver = nest;
    if (storage == null) return;
    try {
      await storage!.setString(weaverKey, nest.encode());
    } catch (error) {
      debugPrint('Could not save 2D nest: $error');
    }
  }

  Future<void> save(Colony colony) async {
    saved = colony;
    try {
      await storage?.setString(key, encodeColony(colony));
      canSave = true;
    } catch (error) {
      canSave = false;
    }
  }

  Future<void> settings() async {
    try {
      await storage?.setBool('sound', sound);
      await storage?.setBool('particles', particles);
    } catch (error) {
      debugPrint('Settings are temporary: $error');
    }
  }

  Future<void> play([String effect = 'tap']) async {
    if (!sound || storage == null) return;
    try {
      final player = _players.putIfAbsent(effect, AudioPlayer.new);
      await player.stop();
      await player.play(AssetSource('sounds/$effect.wav'));
    } catch (error) {
      debugPrint('Sound unavailable: $error');
    }
  }

  void dispose() {
    for (final player in _players.values) {
      unawaited(player.dispose());
    }
  }
}
