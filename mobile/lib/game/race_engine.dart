import 'dart:math';

import '../domain/catalog.dart';

const segmentLength = 6.0;
const segmentCount = 560;
const trackLength = segmentLength * segmentCount; // 3360 m
const roadHalf = 4.6;
const maxSpeed = 58.0;

/// 3360 m a 74 m/s son 45,4 s: ni con impulso constante se baja de los 40 s que
/// exige el servidor, así que una vuelta honesta nunca se rechaza.
const boostSpeed = 74.0;
const countdownSeconds = 3.0;

enum ThingKind { rock, crystal }

class Thing {
  Thing(this.kind, this.z, this.x);
  final ThingKind kind;
  final double z, x;
  bool used = false;
}

class Rival {
  Rival(this.pilotId, this.z, this.x, this.pace, this.phase);
  final String pilotId;
  final double pace, phase;
  double z, x, speed = 0;
}

/// Simulación pura, sin Flutter: se prueba sin pantalla y corre a paso fijo,
/// así el tiempo no depende de los fotogramas por segundo del teléfono.
class RaceEngine {
  RaceEngine(this.track, String pilotId) {
    final random = Random(track.seed);
    for (var i = 0; i < segmentCount; i++) {
      final t = i / segmentCount;
      var c = 0.0;
      for (final (start, length, strength) in track.bends) {
        final u = (t - start) / length;
        if (u > 0 && u < 1) c += strength * min(1, sin(pi * u) * 1.6);
      }
      curves.add(c);
    }
    for (var i = 0; i < track.rocks; i++) {
      final z = trackLength * (.07 + .88 * (i + random.nextDouble() * .5) / track.rocks);
      things.add(Thing(ThingKind.rock, z, (random.nextDouble() * 2 - 1) * (roadHalf - 1)));
    }
    for (var i = 0; i < 10; i++) {
      final z = trackLength * (.05 + .9 * (i + random.nextDouble() * .4) / 10);
      final x = (random.nextDouble() * 2 - 1) * (roadHalf - 1);
      // Un cristal pegado a una roca sería una trampa injusta.
      if (things.every((t) => (t.z - z).abs() > 18)) things.add(Thing(ThingKind.crystal, z, x));
    }
    final others = pilots.where((p) => p.id != pilotId).toList();
    for (final (i, p) in others.indexed) {
      rivals.add(Rival(p.id, 7.0 + i * 6, (i - 1) * 2.8, 50.5 + i * 2.2, i * 2.1));
    }
  }

  static const step = 1 / 120;

  final Track track;
  final List<double> curves = [];
  final List<Thing> things = [];
  final List<Rival> rivals = [];

  double z = 0, x = 0, speed = 0, steer = 0, boost = 0, stun = 0;
  double clock = -countdownSeconds;
  double _pendingTime = 0;

  /// -1 izquierda, 0 recto, 1 derecha.
  double input = 0;
  int? lapMs;

  bool get finished => lapMs != null;
  bool get offRoad => x.abs() > roadHalf;
  int get position => 1 + rivals.where((r) => r.z > z).length;
  double get progress => (z / trackLength).clamp(0, 1);

  double heightAt(double z) {
    final t = z / trackLength * 2 * pi;
    return track.hill * (sin(t * track.hillWaves) + .35 * sin(t * (track.hillWaves * 2 + 1)));
  }

  double curveAt(double z) => curves[(z / segmentLength).floor() % segmentCount];

  void advance(double dt) {
    // Tras un parón largo (app en segundo plano) el juego se detiene, no salta.
    _pendingTime += min(dt, .1);
    while (_pendingTime >= step && !finished) {
      _pendingTime -= step;
      _tick();
    }
  }

  void _tick() {
    clock += step;
    if (clock < 0) return;

    boost = max(0, boost - step);
    stun = max(0, stun - step);
    final limit = offRoad ? 24.0 : (boost > 0 ? boostSpeed : maxSpeed);
    final accel = speed > limit ? -45.0 : (boost > 0 ? 40.0 : 17.0);
    speed = accel > 0 ? min(limit, speed + accel * step) : max(limit, speed + accel * step);

    steer += (input - steer).clamp(-6 * step, 6 * step);
    final grip = min(1, speed / 20);
    // En curva, la inercia empuja hacia fuera.
    x += (steer * 11 * grip - curveAt(z) * speed) * step;
    x = x.clamp(-9.0, 9.0);

    final before = z;
    z += speed * step;

    for (final t in things) {
      if (t.used || (t.z - z).abs() > 1.6 || (t.x - x).abs() > 1.35) continue;
      t.used = true;
      if (t.kind == ThingKind.crystal) {
        boost = 1.6;
      } else {
        speed *= .3;
        boost = 0;
        stun = .6;
      }
    }
    for (final r in rivals) {
      r.speed = min(r.pace, r.speed + 15 * step);
      r.z += r.speed * step;
      final lane = sin(r.z / 95 + r.phase) * 2.9;
      r.x += (lane - r.x) * step * 1.2;
      if ((r.z - z).abs() < 2 && (r.x - x).abs() < 1.4) {
        final side = x >= r.x ? 1 : -1;
        x += side * 3 * step;
        r.x -= side * 3 * step;
        if (r.z > z) speed = min(speed, r.speed * .97);
      }
    }

    if (z >= trackLength) {
      // Se interpola el instante exacto en que cruzó la meta.
      final late = (z - trackLength) / (z - before) * step;
      lapMs = ((clock - late) * 1000).round();
    }
  }
}
