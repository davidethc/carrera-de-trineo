import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'race_engine.dart';
import 'sprites.dart';

/// Proyecta el circuito en perspectiva y coloca encima los sprites que Blender
/// renderizó. Se pinta de lejos a cerca para que las colinas tapen lo de detrás.
class RacePainter extends CustomPainter {
  RacePainter(this.engine, this.sprites, this.pilotId, {required Listenable repaint})
    : super(repaint: repaint);

  final RaceEngine engine;
  final Sprites sprites;
  final String pilotId;

  static const _segments = 95;

  /// Lo cercano se pinta después de todo el suelo: si no, la franja siguiente
  /// tapa los patines del trineo.
  static const _nearSegments = 5;
  static const _cameraBack = 8.0, _cameraHeight = 5.6;
  static const _sledScale = 1.75;
  final _paint = Paint();
  final _image = Paint()..filterQuality = FilterQuality.medium;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final e = engine, track = e.track;
    final focal = size.width * .92;
    final horizon = size.height * .4;
    final center = size.width / 2 + (e.stun > 0 ? sin(e.stun * 60) * 5 : 0);
    final cameraZ = e.z - _cameraBack;
    final cameraX = e.x * .88;
    final cameraY = e.heightAt(e.z) + _cameraHeight;

    _sky(canvas, size, horizon + 30);

    final first = (cameraZ / segmentLength).floor();
    // Bordes proyectados de cada segmento.
    final xs = List.filled(_segments + 1, 0.0);
    final ys = List.filled(_segments + 1, 0.0);
    final scales = List.filled(_segments + 1, 0.0);
    final bends = List.filled(_segments + 1, 0.0);
    var bend = 0.0, slope = 0.0;
    for (var i = 0; i <= _segments; i++) {
      final worldZ = (first + i) * segmentLength;
      final depth = max(1.2, worldZ - cameraZ);
      final scale = focal / depth;
      bends[i] = bend;
      scales[i] = scale;
      xs[i] = center + (bend - cameraX) * scale;
      ys[i] = horizon + (cameraY - e.heightAt(worldZ)) * scale;
      slope += e.curveAt(worldZ);
      bend += slope;
    }

    // Todo lo que está sobre un segmento.
    void drawThings(int i) {
      final index = first + i, near = i, far = i + 1;
      final fog = pow(i / _segments, 2.2).toDouble();
      final start = index * segmentLength, end = start + segmentLength;
      void place(String name, double z, double x, {double scale = 1, bool flip = false, double lift = 0}) {
        final depth = z - cameraZ;
        if (depth < 2) return;
        final u = (z - start) / segmentLength;
        final s = focal / depth;
        final at = Offset(
          center + (ui.lerpDouble(bends[near], bends[far], u)! + x - cameraX) * s,
          horizon + (cameraY - e.heightAt(z)) * s,
        );
        _sprite(canvas, name, at, s * scale, flip, lift * s, fog);
      }

      if (index >= 0) {
        final r = Random(index * 31 + track.seed);
        for (final side in const [-1, 1]) {
          if (r.nextDouble() < .34) {
            place(
              'pino',
              start + r.nextDouble() * 5.9,
              side * (roadHalf + 3.2 + r.nextDouble() * 15),
              scale: .9 + r.nextDouble() * .9,
            );
          }
        }
      }
      bool here(double z) => z >= start && z < end;
      if (here(trackLength) || here(12)) place('meta', here(12) ? 12 : trackLength, 0);
      for (final t in e.things) {
        if (!here(t.z)) continue;
        if (t.kind == ThingKind.rock) place('roca', t.z, t.x, scale: 1.1);
        if (t.kind == ThingKind.crystal && !t.used) {
          place('cristal', t.z, t.x, lift: .25 + sin(e.clock * 4) * .12);
        }
      }
      for (final r in e.rivals) {
        if (here(r.z)) place('${r.pilotId}_0', r.z, r.x, scale: _sledScale);
      }
      if (here(e.z)) {
        final lean = e.steer;
        final frame = lean.abs() < .25 ? 0 : (lean.abs() < .75 ? 1 : 2);
        place('${pilotId}_$frame', e.z, e.x, scale: _sledScale, flip: lean < 0);
      }
    }

    for (var i = _segments - 1; i >= 0; i--) {
      final index = first + i;
      final dark = (index ~/ 3).isEven ? 0 : 1;
      final fog = pow(i / _segments, 2.2).toDouble();
      final haze = track.sky.last;
      Color tint(Color c) => Color.lerp(c, haze, fog)!;
      final near = i, far = i + 1;

      if (ys[near] > ys[far]) {
        _paint.color = tint(track.snow[dark]);
        // Un píxel de solape evita rendijas entre franjas.
        canvas.drawRect(Rect.fromLTRB(0, ys[far] - 1, size.width, ys[near] + 1), _paint);
        _strip(
          canvas,
          xs,
          ys,
          scales,
          near,
          far,
          -roadHalf - .5,
          roadHalf + .5,
          tint(dark == 0 ? const Color(0xFFF4FAFF) : const Color(0xFFE8562A)),
        );
        _strip(canvas, xs, ys, scales, near, far, -roadHalf, roadHalf, tint(track.ice[dark]));
        for (final lane in const [-1.6, 1.6]) {
          _strip(
            canvas,
            xs,
            ys,
            scales,
            near,
            far,
            lane - .06,
            lane + .06,
            tint(Color.lerp(track.ice[dark], const Color(0xFFFFFFFF), .4)!),
          );
        }
      }
      if (i >= _nearSegments) drawThings(i);
    }
    for (var i = _nearSegments - 1; i >= 0; i--) {
      drawThings(i);
    }
    _weather(canvas, size);
  }

  void _strip(
    Canvas canvas,
    List<double> xs,
    List<double> ys,
    List<double> scales,
    int near,
    int far,
    double left,
    double right,
    Color color,
  ) {
    _paint.color = color;
    canvas.drawPath(
      Path()
        ..moveTo(xs[near] + left * scales[near], ys[near] + 1.5)
        ..lineTo(xs[near] + right * scales[near], ys[near] + 1.5)
        ..lineTo(xs[far] + right * scales[far], ys[far] - 1.5)
        ..lineTo(xs[far] + left * scales[far], ys[far] - 1.5)
        ..close(),
      _paint,
    );
  }

  void _sprite(
    Canvas canvas,
    String name,
    Offset ground,
    double pixelsPerMeter,
    bool flip,
    double lift,
    double fog,
  ) {
    final s = sprites[name];
    final w = s.widthMeters * pixelsPerMeter, h = w * s.image.height / s.image.width;
    if (name != 'meta') {
      _paint.color = const Color(0xFF14304A).withValues(alpha: .28 * (1 - fog));
      canvas.drawOval(
        Rect.fromCenter(center: ground, width: w * (name == 'pino' ? .7 : .48), height: w * .15),
        _paint,
      );
    }
    canvas.save();
    canvas.translate(ground.dx, ground.dy - lift);
    if (flip) canvas.scale(-1, 1);
    _image.color = Color.fromRGBO(0, 0, 0, 1 - fog * .8);
    canvas.drawImageRect(
      s.image,
      Rect.fromLTWH(0, 0, s.image.width.toDouble(), s.image.height.toDouble()),
      Rect.fromLTWH(-w / 2, -h * s.ground, w, h),
      _image,
    );
    canvas.restore();
  }

  void _sky(Canvas canvas, Size size, double bottom) {
    final rect = Rect.fromLTWH(0, 0, size.width, bottom);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, engine.track.sky, const [0, .62, 1]),
    );
    // Dos cordilleras que se desplazan a distinta velocidad.
    for (final (layer, height, mix) in const [(1, .17, .45), (2, .1, .2)]) {
      final path = Path()..moveTo(0, size.height);
      final shift = engine.z * .006 * layer * (engine.track.seed.isEven ? 1 : -1) + engine.x * layer;
      for (var x = 0.0; x <= size.width + 12; x += 12) {
        final t = (x + shift * 6) / 95 * layer;
        final ridge = (sin(t) + sin(t * 2.3 + 1) * .5 + (sin(t * 5.1)).abs() * .4 + 1.6) / 3.5;
        path.lineTo(x, bottom - size.height * height * ridge);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = Color.lerp(engine.track.sky.last, engine.track.sky.first, mix)!);
    }
  }

  void _weather(Canvas canvas, Size size) {
    final e = engine, r = Random(5);
    final streak = e.boost > 0 ? 46.0 : 3 + e.speed * .12;
    final origin = Offset(size.width / 2, size.height * .4);
    for (var i = 0; i < 42; i++) {
      final angle = r.nextDouble() * 2 * pi;
      final t = (r.nextDouble() + e.clock * .25 + e.z * .012) % 1.0;
      final direction = Offset(cos(angle), sin(angle));
      final from = origin + direction * (60 + t * t * size.height * .7);
      _paint
        ..color = const Color(0xFFFFFFFF).withValues(alpha: .75 * t)
        ..strokeWidth = 1 + t * 2.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(from, from + direction * streak * t, _paint);
    }
  }

  @override
  bool shouldRepaint(RacePainter old) => old.engine != engine;
}
