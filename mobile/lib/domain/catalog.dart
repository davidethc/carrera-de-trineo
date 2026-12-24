import 'dart:ui';

/// Pilotos originales. El id es el que viaja al servidor y el del sprite.
class Pilot {
  const Pilot(this.id, this.name, this.animal, this.motto, this.color);
  final String id, name, animal, motto;
  final Color color;
}

const pilots = [
  Pilot('nilo', 'Nilo', 'Zorro ártico', 'Frena tarde, sonríe pronto', Color(0xFFFF7A33)),
  Pilot('brasa', 'Brasa', 'Panda rojo', 'Le sobra calor para el hielo', Color(0xFFF7C531)),
  Pilot('bruma', 'Bruma', 'Búho nival', 'Ve la curva antes que nadie', Color(0xFF9B72F2)),
  Pilot('tundra', 'Tundra', 'Buey almizclero', 'No esquiva: aparta', Color(0xFF1FB5A3)),
];

Pilot pilotById(String id) => pilots.firstWhere(
  (p) => p.id == id,
  // El servidor puede conocer pilotos de una versión más nueva de la app.
  orElse: () => Pilot(id, id, '', '', const Color(0xFF8FA6BC)),
);

/// Curva: desde qué punto del circuito (0 a 1), cuánto dura y hacia dónde.
typedef Bend = (double start, double length, double strength);

class Track {
  const Track({
    required this.id,
    required this.name,
    required this.blurb,
    required this.seed,
    required this.bends,
    required this.hill,
    required this.hillWaves,
    required this.sky,
    required this.snow,
    required this.ice,
    required this.rocks,
  });
  final String id, name, blurb;
  final int seed, hillWaves, rocks;
  final List<Bend> bends;
  final double hill;
  final List<Color> sky, snow, ice;
}

const tracks = [
  Track(
    id: 'bahia-aurora',
    name: 'Bahía Aurora',
    blurb: 'Curvas anchas sobre el mar helado',
    seed: 11,
    rocks: 9,
    hill: 5,
    hillWaves: 4,
    bends: [(.08, .12, .06), (.26, .12, -.07), (.45, .16, .06), (.68, .1, -.09), (.84, .1, .06)],
    sky: [Color(0xFF0B1638), Color(0xFF1C6B75), Color(0xFF9BE3C1)],
    snow: [Color(0xFFCFE4EE), Color(0xFFC1DAE7)],
    ice: [Color(0xFF6FA9C4), Color(0xFF679FBB)],
  ),
  Track(
    id: 'paso-glaciar',
    name: 'Paso del Glaciar',
    blurb: 'Subidas ciegas y bajadas largas',
    seed: 23,
    rocks: 13,
    hill: 13,
    hillWaves: 6,
    bends: [
      (.06, .1, -.08),
      (.2, .08, .1),
      (.34, .14, -.07),
      (.54, .08, .11),
      (.66, .08, -.11),
      (.82, .1, .07),
    ],
    sky: [Color(0xFF27589A), Color(0xFF7FB6E0), Color(0xFFFFE3C2)],
    snow: [Color(0xFFEAF3FA), Color(0xFFDDEAF4)],
    ice: [Color(0xFF8CBBDA), Color(0xFF82B2D3)],
  ),
  Track(
    id: 'bosque-susurro',
    name: 'Bosque Susurro',
    blurb: 'Eses cerradas entre pinos al ocaso',
    seed: 37,
    rocks: 16,
    hill: 7,
    hillWaves: 5,
    bends: [
      (.05, .07, .1),
      (.13, .07, -.1),
      (.27, .1, .11),
      (.42, .07, -.12),
      (.5, .07, .12),
      (.64, .1, -.1),
      (.8, .06, .11),
      (.87, .06, -.11),
    ],
    sky: [Color(0xFF2B1B4F), Color(0xFFB4506B), Color(0xFFFFB36B)],
    snow: [Color(0xFFE3D5E3), Color(0xFFD7C7DA)],
    ice: [Color(0xFF9289B8), Color(0xFF887FAF)],
  ),
];

String formatLap(int ms) {
  final seconds = (ms ~/ 1000) % 60, minutes = ms ~/ 60000;
  return '$minutes:${'$seconds'.padLeft(2, '0')}.${'${ms % 1000}'.padLeft(3, '0')}';
}
