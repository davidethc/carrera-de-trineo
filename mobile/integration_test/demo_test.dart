import 'package:carrera_de_trineo/game/race_engine.dart';
import 'package:carrera_de_trineo/game/race_painter.dart';
import 'package:carrera_de_trineo/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// Recorrido completo con la app real, SQLite real y un servidor que empieza
/// apagado. `video.sh` lo ejecuta, graba la pantalla y enciende el servidor al
/// leer "DEMO encender-servidor". Los toques son sintéticos pero entran por el
/// mismo camino que un dedo.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('correr sin servidor, sincronizar y recibir puntos', (tester) async {
    final clock = Stopwatch();
    void mark(String name) => debugPrint('DEMO $name ${clock.elapsedMilliseconds}');
    Future<void> hold(double seconds) async {
      final end = clock.elapsedMilliseconds + seconds * 1000;
      while (clock.elapsedMilliseconds < end) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> tap(String text) async {
      await tester.tap(find.text(text).last);
      await hold(1.6);
    }

    clock.start();
    await app.main();
    await hold(2);
    mark('grabar');
    await hold(8);
    mark('inicio');
    for (final name in ['Brasa', 'Bruma', 'Tundra']) {
      await tap(name);
    }
    await tap('Registrar vuelta simulada');
    await hold(1.5);
    await tap('Paso del Glaciar');
    await tap('Bahía Aurora');
    await tap('Nilo');

    mark('carrera');
    await tester.tap(find.text('Iniciar carrera'));
    await hold(1);
    final painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<RacePainter>()
        .single;
    final engine = painter.engine;
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    TestGesture? finger;
    var side = 0;
    while (!engine.finished) {
      final want = _steer(engine);
      if (want != side) {
        await finger?.up();
        finger = want == 0
            ? null
            : await tester.startGesture(Offset(size.width * (want < 0 ? .2 : .8), size.height * .78));
        side = want;
      }
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger?.up();
    mark('meta');
    await hold(3);
    expect(find.text('Guardada en el teléfono, pendiente de sincronizar'), findsOneWidget);

    mark('pendiente');
    await tap('Ver clasificación');
    await hold(2.5);
    expect(find.text('por confirmar'), findsNWidgets(2));

    mark('sin-servidor');
    await tap('Sincronizar (2)');
    await hold(2.5);
    expect(find.textContaining('Sin conexión con el servidor'), findsOneWidget);
    expect(find.text('Sincronizar (2)'), findsOneWidget);

    mark('encender-servidor');
    const api = String.fromEnvironment('API_URL');
    for (var up = false; !up;) {
      await hold(.5);
      try {
        up = (await http.get(Uri.parse('$api/health'))).statusCode == 200;
      } on Exception {
        // Todavía arrancando.
      }
    }
    mark('sincroniza');
    await tap('Sincronizar (2)');
    await hold(4);
    expect(find.text('25 pts'), findsOneWidget);
    expect(find.text('18 pts'), findsOneWidget);
    mark('fin');
    await hold(1);
  }, timeout: const Timeout(Duration(minutes: 5)));
}

/// Conductor automático: busca el cristal próximo y rodea las rocas.
int _steer(RaceEngine e) {
  if (e.clock < 0) return 0;
  var target = 0.0;
  Thing? next;
  for (final t in e.things) {
    final ahead = t.z - e.z;
    if (t.used || ahead < 0 || ahead > 75) continue;
    if (next == null || t.z < next.z) next = t;
  }
  if (next != null) {
    target = next.kind == ThingKind.crystal
        ? next.x
        : (next.x - e.x).abs() > 2.4
        ? e.x.clamp(-3.2, 3.2)
        : (next.x > 0 ? next.x - 2.8 : next.x + 2.8);
  }
  // Se adelanta a la inercia que empuja hacia fuera en las curvas.
  final drift = e.steer * 11 * .18 - e.curveAt(e.z + 12) * e.speed * .35;
  final error = target - (e.x + drift);
  return error > .45
      ? 1
      : error < -.45
      ? -1
      : 0;
}
