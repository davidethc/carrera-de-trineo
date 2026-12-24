import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

class Sprite {
  const Sprite(this.image, this.widthMeters, this.ground);
  final ui.Image image;
  final double widthMeters;

  /// Altura del suelo dentro de la imagen: 0 arriba, 1 abajo.
  final double ground;
}

/// Imágenes y medidas que genera art/build_art.py.
class Sprites {
  Sprites._(this._all);
  final Map<String, Sprite> _all;
  Sprite operator [](String name) => _all[name]!;

  static Future<Sprites>? _cached;
  static Future<Sprites> load() => _cached ??= _load();

  static Future<Sprites> _load() async {
    const dir = 'assets/sprites';
    final index = jsonDecode(await rootBundle.loadString('$dir/sprites.json')) as Map<String, dynamic>;
    final names = index.keys.where((n) => !n.endsWith('_retrato'));
    return Sprites._({
      for (final name in names)
        name: Sprite(
          await decodeImageFromList((await rootBundle.load('$dir/$name.png')).buffer.asUint8List()),
          (index[name]['width_m'] as num).toDouble(),
          (index[name]['ground'] as num).toDouble(),
        ),
    });
  }

  static Future<ui.Image> decodeImageFromList(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    return (await codec.getNextFrame()).image;
  }
}
