import 'dart:convert';

import 'colony.dart';
import 'encounter.dart';
import 'nest.dart';

typedef Json = Map<String, dynamic>;
List<double>? _xy(Spot? p) => p == null ? null : [p.x, p.y];
Spot _point(Object? raw) {
  final p = (raw as List<dynamic>).cast<num>();
  return Spot(p[0].toDouble(), p[1].toDouble());
}

String encodeColony(Colony c) => jsonEncode({
  'name': c.name,
  'species': c.species.name,
  'seed': c.seed,
  'tick': c.tick,
  'laid': c.laid,
  'ready': c.ready,
  'venom': c.venomReady,
  'wins': c.victories,
  'next': c.nextVisitor,
  'visits': c.visits,
  'capacity': c.capacity,
  'digging': c.digging,
  'food': c.food,
  'water': c.water,
  'ants': [
    for (final a in c.ants)
      {
        'id': a.id,
        'room': a.room,
        'at': _xy(a.at),
        'path': a.path,
        'right': a.right,
        'stun': a.stunnedUntil,
        'choice': a.nextChoice,
        if (a.job case final job?)
          'work': {
            'duty': job.duty.name,
            'room': job.room,
            'egg': job.egg?.id,
            'target': _xy(job.target),
            'loaded': job.loaded,
            'until': job.until,
            'manual': job.manual,
          },
      },
  ],
  'eggs': [
    for (final e in c.eggs) [e.id, e.room, e.due, e.moved],
  ],
  if (c.bug case final b?)
    'visitor': {
      'kind': b.kind.name,
      'right': b.fromRight,
      'age': b.age,
      'hp': b.hp,
    },
  'shots': [
    for (final s in c.shots) [_xy(s.start), _xy(s.target), s.age],
  ],
});

Colony decodeColony(String data) {
  final d = jsonDecode(data) as Json;
  // Earlier saves used three fictional colour choices.
  final species = switch (d['species']) {
    final String name => Species.values.byName(name),
    _ => Species.weaver,
  };
  final c = Colony(d['name'] as String, species, d['seed'] as int)
    ..tick = d['tick'] as int
    ..laid = d['laid'] as int
    ..ready = d['ready'] as int
    ..venomReady = d['venom'] as int
    ..victories = d['wins'] as int
    ..nextVisitor = d['next'] as int
    ..visits = d['visits'] as int
    ..food = d['food'] as int? ?? 3
    ..water = d['water'] as int? ?? 3;
  c.capacity.setAll(0, (d['capacity'] as List<dynamic>).cast<int>());
  if (d['digging'] case final List<dynamic> progress) {
    c.digging.setAll(0, progress.cast<int>());
  }
  for (final row in (d['eggs'] as List<dynamic>).cast<List<dynamic>>()) {
    c.eggs.add(
      Egg(row[0] as int, row[1] as int, row[2] as int)
        ..moved = row.length > 3 && row[3] == true,
    );
  }
  c.ants.clear();
  for (final a in (d['ants'] as List<dynamic>).cast<Json>()) {
    final ant = Ant(a['id'] as int, a['room'] as int)
      ..at = _point(a['at'] ?? [a['x'], a['y']])
      ..right = a['right'] as bool
      ..stunnedUntil = a['stun'] as int? ?? 0
      ..nextChoice = a['choice'] as int? ?? 0;
    ant.path.addAll((a['path'] as List<dynamic>).cast<int>());
    if (a['work'] case final Json job) {
      ant.job =
          Job(
              Duty.values.byName(job['duty'] as String),
              job['room'] as int,
              egg: c.eggs.where((e) => e.id == job['egg']).firstOrNull,
              target: job['target'] == null ? null : _point(job['target']),
              manual: job['manual'] as bool,
            )
            ..loaded = job['loaded'] as bool
            ..until = job['until'] as int;
    }
    c.ants.add(ant);
  }
  if (d['visitor'] case final Json v) {
    c.bug =
        Visitor(Insect.values.byName(v['kind'] as String), v['right'] as bool)
          ..age = v['age'] as int
          ..hp = v['hp'] as int;
  }
  if (d['shots'] case final List<dynamic> shots) {
    for (final s in shots.cast<List<dynamic>>()) {
      c.shots.add(Shot(_point(s[0]), _point(s[1]))..age = s[2] as int);
    }
  }
  if (d['species'] == null) {
    // Retire old colony-wide orders, keeping every completed chamber and egg.
    for (final a in c.ants) {
      a.go(a.room);
    }
    if (d['job'] case final Json j) {
      final ant = c.ants[j['ant'] as int];
      if (j['egg'] == null) {
        c.dig(ant, j['site'] as int);
      } else {
        c.carry(ant, j['site'] as int);
      }
    }
  }
  return c;
}
