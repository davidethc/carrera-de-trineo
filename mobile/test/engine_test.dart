import 'package:carrera_de_trineo/domain/catalog.dart';
import 'package:carrera_de_trineo/game/race_engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Conductor sencillo: busca cristales y esquiva rocas.
RaceEngine drive(Track track, double frame) {
  final e = RaceEngine(track, 'nilo');
  for (var t = 0.0; !e.finished && t < 200; t += frame) {
    var target = 0.0;
    for (final o in e.things) {
      final ahead = o.z - e.z;
      if (o.used || ahead < 0 || ahead > 60) continue;
      if (o.kind == ThingKind.crystal) target = o.x;
      if (o.kind == ThingKind.rock) target = o.x > 0 ? o.x - 2.6 : o.x + 2.6;
    }
    e.input = (target - e.x).abs() < .25 ? 0 : (target > e.x ? 1 : -1);
    e.advance(frame);
  }
  return e;
}

void main() {
  test('ni con impulso constante se baja del mínimo del servidor', () {
    expect(trackLength / boostSpeed * 1000, greaterThan(40000));
  });

  for (final track in tracks) {
    test('${track.name} se puede completar en un tiempo razonable', () {
      final e = drive(track, 1 / 60);
      printOnFailure('tiempo ${e.lapMs}, puesto ${e.position}');
      expect(e.lapMs, inInclusiveRange(45000, 80000));
    });
    test('${track.name}: sin tocar nada también se llega a la meta', () {
      final e = RaceEngine(track, 'nilo');
      for (var i = 0; i < 60 * 240 && !e.finished; i++) {
        e.advance(1 / 60);
      }
      expect(e.finished, isTrue);
    });
  }

  test('el tiempo no depende de los fotogramas por segundo', () {
    // Sin girar, la única diferencia posible sería el reloj.
    int lap(double frame) {
      final e = RaceEngine(tracks.first, 'nilo');
      while (!e.finished) {
        e.advance(frame);
      }
      return e.lapMs!;
    }

    expect((lap(1 / 30) - lap(1 / 120)).abs(), lessThanOrEqualTo(1));
  });

  test('formatea los tiempos', () => expect(formatLap(65007), '1:05.007'));
}
