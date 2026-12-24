import 'dart:convert';

import 'package:carrera_de_trineo/data/local_db.dart';
import 'package:carrera_de_trineo/data/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const track = 'bahia-aurora';

void main() {
  sqfliteFfiInit();
  late LocalDb db;
  setUp(
    () async => db = await LocalDb.open(
      // Sin instancia única: cada prueba estrena base de datos.
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    ),
  );
  tearDown(() => db.close());

  SyncService service(MockClientHandler handler) =>
      SyncService(db, MockClient(handler), Uri.parse('http://test'));

  http.Response json(Object body) => http.Response(jsonEncode(body), 200);

  test('sin red la vuelta queda pendiente y ya aparece en la tabla', () async {
    await db.saveLap('nilo', track, 50000);
    await expectLater(
      service((_) => throw http.ClientException('modo avión')).sync([track]),
      throwsA(isA<SyncException>()),
    );
    expect(await db.countByStatus('pending'), 1);
    final row = (await db.board(track)).single;
    expect((row.bestLapMs, row.points), (50000, null));
  });

  test('sube, marca, descarga y usa el cursor la siguiente vez', () async {
    final good = await db.saveLap('nilo', track, 50000);
    await db.saveLap('brasa', track, 100);
    final cursors = <String?>[];
    final sync = service((request) async {
      if (request.url.path == '/sync/batch') {
        final laps = jsonDecode(request.body)['laps'] as List;
        return json({
          'results': [
            for (final l in laps)
              l['id'] == good
                  ? {'id': l['id'], 'status': 'created'}
                  : {'id': l['id'], 'status': 'rejected', 'reason': 'corta'},
          ],
        });
      }
      cursors.add(request.url.queryParameters['updated_after']);
      return json({
        'track_id': track,
        'next_cursor': '2026-12-23T20:00:00.123456Z',
        'entries': cursors.length > 1
            ? <Object>[]
            : [
                {'position': 1, 'pilot_id': 'nilo', 'best_lap_ms': 50000, 'points': 25},
              ],
      });
    });
    final report = await sync.sync([track]);
    expect((report.synced, report.rejected), (1, 1));
    expect(await db.countByStatus('pending'), 0);
    await sync.sync([track]);
    expect(cursors, [null, '2026-12-23T20:00:00.123456Z']);
    expect((await db.board(track)).single.points, 25);
  });

  test('una vuelta pendiente reordena la tabla sin inventar puntos', () async {
    await db.applyLeaderboard(track, [
      {'position': 1, 'pilot_id': 'bruma', 'best_lap_ms': 48000, 'points': 25},
      {'position': 2, 'pilot_id': 'nilo', 'best_lap_ms': 50000, 'points': 18},
      {'position': 3, 'pilot_id': 'brasa', 'best_lap_ms': 52000, 'points': 15},
    ], null);
    await db.saveLap('brasa', track, 49000);
    final rows = await db.board(track);
    expect(rows.map((r) => r.pilotId), ['bruma', 'brasa', 'nilo']);
    expect(rows.map((r) => r.points), [25, null, null]);
  });
}
