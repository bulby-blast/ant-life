import 'dart:convert';
import 'dart:math';

import 'colony.dart';
import 'encounter.dart';
import 'health.dart';
import 'nest.dart';
import 'pose.dart';

typedef Json = Map<String, dynamic>;
List<double>? _xyz(Spot? p) => p == null ? null : [p.x, p.y, p.z];
Spot _point(Object? raw) {
  final p = (raw as List<dynamic>).cast<num>();
  return Spot(
    p[0].toDouble(),
    p[1].toDouble(),
    p.length > 2 ? p[2].toDouble() : 0,
  );
}

Json _health(Health target) => {
  if (target.hp != target.maximum) 'hp': target.hp,
  if (target.acidHits.isNotEmpty) 'acid': target.acidHits,
  if (target is Ant && target.biteTick >= 0) 'biteTick': target.biteTick,
};

void _restoreHealth(Health target, Json state) {
  target.hp = state['hp'] as int? ?? target.maximum;
  if (state['acid'] case final List<dynamic> hits) {
    target.acidHits.addAll(hits.cast<int>());
  }
  if (target is Ant) target.biteTick = state['biteTick'] as int? ?? -100;
}

String encodeColony(Colony c) => jsonEncode({
  'name': c.name,
  'species': c.species.name,
  'seed': c.seed,
  'tick': c.tick,
  'laid': c.laid,
  'autoLay': c.autoLay,
  'nextQueen': c.nextQueen,
  'extensions': [
    for (final site in c.sites.skip(starterSites.length))
      [_xyz(site.at), site.parent],
  ],
  if (c.meetingRoom != null) 'meetingRoom': c.meetingRoom,
  'walls': c.walls.toList(),
  'rivals': [
    for (final nest in c.rivals) [nest.hp, nest.room, nest.diggingUntil],
  ],
  'defenses': [
    for (final nest in c.rivals)
      if (nest.captured)
        null
      else
        {
          'dug': (nest.tunnels.length - 2) * Rival.digTime + nest.progress,
          'bite': nest.biteReady,
          'alert': nest.alert,
          if (nest.acidHits.isNotEmpty) 'acid': nest.acidHits,
          'guards': [
            for (final guard in nest.defenders)
              [
                _xyz(guard.at),
                guard.heading,
                guard.stride,
                guard.stunnedUntil,
                _health(guard),
              ],
          ],
        },
  ],
  'broods': [
    for (final nest in c.rivals) [nest.reserve, nest.eggDeadlines, nest.layAt],
  ],
  'nextInvasion': c.nextInvasion,
  'nextAttacker': c.nextAttacker,
  'nextRecruit': c.nextRecruit,
  if (c.invasion case final wave?)
    'invasion': {
      'source': wave.source,
      'entry': wave.entry,
      'start': wave.start,
      'squad': [
        for (final a in wave.squad)
          [a.id, a.room, _xyz(a.at), a.heading, a.stride, a.path, _health(a)],
      ],
    },
  'venom': c.venomReady,
  'wins': c.victories,
  'next': c.nextVisitor,
  'visits': c.visits,
  'capacity': c.capacity,
  'grains': c.digging,
  'soil': [
    for (final g in c.soil) [_xyz(g.start), _xyz(g.end), g.thrown, g.size],
  ],
  'food': c.food,
  'water': c.water,
  'openedPods': [
    for (final (x, z) in c.openedPods) [x, z],
  ],
  'ants': [
    for (final a in c.ants)
      {
        'id': a.id,
        ..._health(a),
        if (a.royal) 'royal': true,
        if (a.eggReadyAt > c.tick) 'eggReadyAt': a.eggReadyAt,
        if (a.idleEggTicks > 0) 'idleEggTicks': a.idleEggTicks,
        'room': a.room,
        'at': _xyz(a.at),
        'path': a.path,
        'heading': a.heading,
        'stride': a.stride,
        'stun': a.stunnedUntil,
        if (c.tick - a.sprayTick < Spray.duration) 'spray': a.sprayTick,
        'choice': a.nextChoice,
        if (a.job case final job?)
          'work': {
            'duty': job.duty.name,
            'room': job.room,
            'egg': job.egg?.id,
            'target': _xyz(job.target),
            if (job.foeId != null) 'foe': job.foeId,
            'loaded': job.loaded,
            'until': job.until,
            if (job.digging) 'scoop': job.scoopTick,
            if (job.scoopsLeft != null) 'scoopsLeft': job.scoopsLeft,
            if (job.scoopTarget != null) 'scoopTarget': _xyz(job.scoopTarget),
            if (job.grains > 0) 'grains': job.grains,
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
      'origin': b.origin,
      'z': b.z,
      'right': b.fromRight,
      'age': b.age,
      ..._health(b),
    },
  'shots': [
    for (final s in c.shots) [_xyz(s.start), _xyz(s.target), s.age],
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
    ..autoLay = d['autoLay'] as bool? ?? true
    ..venomReady = d['venom'] as int
    ..victories = d['wins'] as int
    ..nextVisitor = d['next'] as int
    ..visits = d['visits'] as int
    ..food = d['food'] as int? ?? 3
    ..water = d['water'] as int? ?? 3;
  if (d['extensions'] case final List<dynamic> sites) {
    for (final site in sites.cast<List<dynamic>>()) {
      c.addRoom(_point(site[0]), site[1] as int);
    }
  }
  if (d['meetingRoom'] case final int id
      when id >= starterSites.length && id < c.sites.length) {
    c.meetingRoom = id;
  }
  if (d['walls'] case final List<dynamic> walls) {
    c.walls.addAll(walls.cast<int>());
  }
  if (d['rivals'] case final List<dynamic> nests) {
    for (final (i, nest) in nests.cast<List<dynamic>>().indexed) {
      c.rivals[i]
        ..hp = nest[0] as int
        ..room = nest[1] as int?
        ..diggingUntil = nest.length > 2 ? nest[2] as int? : null;
    }
  }
  final defenses = d['defenses'] as List<dynamic>?;
  for (final (i, nest) in c.rivals.indexed) {
    if (nest.captured) {
      nest.defenders.clear();
    } else if (defenses != null && i < defenses.length && defenses[i] is Json) {
      final defense = defenses[i] as Json;
      nest.excavate(defense['dug'] as int);
      nest.biteReady = defense['bite'] as int;
      nest.alert = defense['alert'] as bool;
      if (defense['acid'] case final List<dynamic> hits) {
        nest.acidHits.addAll(hits.cast<int>());
      }
      final guards = (defense['guards'] as List<dynamic>).cast<List<dynamic>>();
      for (final (j, state) in guards.indexed) {
        nest.defenders[j]
          ..at = _point(state[0])
          ..heading = (state[1] as num).toDouble()
          ..stride = (state[2] as num).toDouble()
          ..stunnedUntil = state[3] as int;
        if (state.length > 4) {
          _restoreHealth(nest.defenders[j], state[4] as Json);
        }
      }
    }
  }
  if (d['broods'] case final List<dynamic> broods) {
    for (final (i, b) in broods.cast<List<dynamic>>().indexed) {
      final nest = c.rivals[i];
      nest.reserve = b.first as int;
      nest.layAt = b.last as int;
      if (b[1] case final List<dynamic> deadlines) {
        nest.eggDeadlines.addAll(deadlines.cast<int>());
      } else {
        // Old nurseries stored a single batch as a count and a due tick.
        nest.eggDeadlines.addAll(List.filled(b[1] as int, b[2] as int));
      }
    }
  }
  c.nextInvasion = d['nextInvasion'] as int? ?? c.tick + 30 * Colony.hz;
  c.nextAttacker = d['nextAttacker'] as int? ?? 0;
  c.nextRecruit = d['nextRecruit'] as int? ?? -10000;
  if (d['invasion'] case final Json data) {
    final wave = Invasion(
      data['source'] as int,
      data['entry'] as int,
      data['start'] as int,
    );
    for (final a in (data['squad'] as List<dynamic>).cast<List<dynamic>>()) {
      final raider = Invader(a[0] as int, c.sites)
        ..room = a[1] as int
        ..at = _point(a[2])
        ..heading = (a[3] as num).toDouble()
        ..stride = (a[4] as num).toDouble()
        ..path.addAll((a[5] as List<dynamic>).cast<int>());
      if (a[6] case final Json health) {
        _restoreHealth(raider, health);
      } else if (a[6] == true) {
        // Older raids recorded just whether the raider had been bitten.
        raider.takeDamage(Colony.biteDamage);
      }
      wave.squad.add(raider);
    }
    c.invasion = wave;
  }
  c.capacity.setAll(0, (d['capacity'] as List<dynamic>).cast<int>());
  if (d['openedPods'] case final List<dynamic> pods) {
    for (final pod in pods) {
      if (pod is int) c.openedPods.add((pod, 0));
      if (pod case [final int x, final int z]) c.openedPods.add((x, z));
    }
  }
  if (d['grains'] case final List<dynamic> progress) {
    c.digging.setAll(0, progress.cast<int>());
  } else if (d['digging'] case final List<dynamic> old) {
    // The previous two-second dig counted 60 ticks per room.
    c.digging.setAll(
      0,
      old.cast<int>().map((n) => n * Colony.chamberGrains ~/ 60),
    );
  }
  if (d['soil'] case final List<dynamic> soil) {
    for (final g in soil.cast<List<dynamic>>()) {
      c.soil.add(
        SoilGrain(
          _point(g[0]),
          _point(g[1]),
          g[2] as int,
          (g[3] as num).toDouble(),
        ),
      );
    }
  }
  for (final row in (d['eggs'] as List<dynamic>).cast<List<dynamic>>()) {
    // Keep the original deadline for eggs laid before the timing change.
    final due = min(row[2] as int, c.tick + Colony.hatchDelay);
    c.eggs.add(
      Egg(row[0] as int, row[1] as int, due)
        ..moved = row.length > 3 && row[3] == true,
    );
  }
  c.nextQueen = d['nextQueen'] as int? ?? c.queenAfter(c.hatched);
  c.ants.clear();
  for (final a in (d['ants'] as List<dynamic>).cast<Json>()) {
    final ant =
        Ant(
            a['id'] as int,
            a['room'] as int,
            network: c.sites,
            royal: a['royal'] == true,
          )
          ..at = _point(a['at'] ?? [a['x'], a['y']])
          ..heading =
              (a['heading'] as num?)?.toDouble() ??
              (a['right'] == false ? pi : 0)
          ..stride = (a['stride'] as num?)?.toDouble() ?? 0
          ..eggReadyAt = a['eggReadyAt'] as int? ?? 0
          ..idleEggTicks = a['idleEggTicks'] as int? ?? 0
          ..sprayTick = a['spray'] as int? ?? -100
          ..stunnedUntil = a['stun'] as int? ?? 0
          ..nextChoice = a['choice'] as int? ?? 0;
    _restoreHealth(ant, a);
    ant.path.addAll((a['path'] as List<dynamic>).cast<int>());
    if (!a.containsKey('heading')) {
      ant.at = ant.room < 0 ? ground(ant.at.x) : c.center(ant.room);
    }
    if (a['work'] case final Json job) {
      final room = job['room'] as int;
      var target = job['target'] == null ? null : _point(job['target']);
      if (target != null && !a.containsKey('heading')) {
        target = room < 0 ? ground(target.x) : c.center(room);
      }
      // Old saves may contain a retired instant dig. Keep any soil already
      // cleared, but stop the order before it can move the ant again.
      if (job['blasting'] == true) {
        if (room >= 0 && c.digging[room] >= Colony.chamberGrains) {
          c.capacity[room] = 1;
          c.digging[room] = 0;
        }
        ant.job = Job(Duty.roam, ant.room);
        c.ants.add(ant);
        continue;
      }
      ant.job =
          Job(
              Duty.values.byName(job['duty'] as String),
              room,
              egg: c.eggs.where((e) => e.id == job['egg']).firstOrNull,
              target: target,
              foeId: job['foe'] as int?,
              manual: job['manual'] as bool,
            )
            ..loaded = job['loaded'] as bool
            ..until = job['until'] as int
            ..scoopTick = job['scoop'] as int? ?? 0
            ..scoopsLeft = job['scoopsLeft'] as int?
            ..scoopTarget = job['scoopTarget'] == null
                ? null
                : _point(job['scoopTarget'])
            ..grains = job['grains'] as int? ?? 0;
    }
    c.ants.add(ant);
  }
  if (d['visitor'] case final Json v) {
    c.bug = Visitor(
      Insect.values.byName(v['kind'] as String),
      v['right'] as bool,
      origin: (v['origin'] as num?)?.toDouble() ?? surface.x,
      z: (v['z'] as num?)?.toDouble() ?? 0,
    )..age = v['age'] as int;
    _restoreHealth(c.bug!, v);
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
