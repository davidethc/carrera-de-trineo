import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

/// Fila de la clasificación que se pinta en pantalla.
class BoardRow {
  const BoardRow(this.pilotId, this.bestLapMs, {this.position, this.points});
  final String pilotId;
  final int bestLapMs;

  /// Nulos mientras el servidor no los confirme. La app no calcula puntos: esa
  /// regla vive solo en la capa de negocio del backend.
  final int? position, points;
}

/// SQLite es la fuente de verdad de la app. La interfaz nunca espera a la red.
class LocalDb {
  LocalDb(this._db);
  final Database _db;

  static Future<LocalDb> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final db = await f.openDatabase(
      path ?? p.join(await f.getDatabasesPath(), 'trineo.db'),
      options: OpenDatabaseOptions(version: 1, onCreate: _create),
    );
    return LocalDb(db);
  }

  static Future<void> _create(Database db, int _) async {
    await db.execute('''
      CREATE TABLE laps (
        id TEXT PRIMARY KEY,
        pilot_id TEXT NOT NULL,
        track_id TEXT NOT NULL,
        lap_ms INTEGER NOT NULL,
        recorded_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
          CHECK (sync_status IN ('pending', 'synced', 'rejected')),
        reject_reason TEXT
      )''');
    await db.execute('CREATE INDEX laps_status ON laps (sync_status, track_id)');
    // Copia local de la clasificación oficial.
    await db.execute('''
      CREATE TABLE leaderboard (
        track_id TEXT NOT NULL,
        pilot_id TEXT NOT NULL,
        position INTEGER NOT NULL,
        best_lap_ms INTEGER NOT NULL,
        points INTEGER NOT NULL,
        PRIMARY KEY (track_id, pilot_id)
      )''');
    await db.execute('CREATE TABLE sync_cursor (track_id TEXT PRIMARY KEY, cursor TEXT NOT NULL)');
  }

  /// El UUID nace aquí, antes de cualquier envío: por eso reintentar es seguro.
  Future<String> saveLap(String pilotId, String trackId, int lapMs) async {
    final id = const Uuid().v4();
    await _db.insert('laps', {
      'id': id,
      'pilot_id': pilotId,
      'track_id': trackId,
      'lap_ms': lapMs,
      'recorded_at': DateTime.now().toUtc().toIso8601String(),
      'sync_status': 'pending',
    });
    return id;
  }

  Future<List<Map<String, Object?>>> pendingLaps(int limit) => _db.query(
    'laps',
    columns: ['id', 'pilot_id', 'track_id', 'lap_ms', 'recorded_at'],
    where: "sync_status = 'pending'",
    orderBy: 'recorded_at, id',
    limit: limit,
  );

  Future<int> countByStatus(String status) async =>
      Sqflite.firstIntValue(await _db.rawQuery('SELECT COUNT(*) FROM laps WHERE sync_status = ?', [status]))!;

  /// Devuelve cuántas quedaron aceptadas y cuántas rechazadas.
  Future<(int, int)> applyBatchResults(List<dynamic> results) => _db.transaction((tx) async {
    var synced = 0, rejected = 0;
    for (final r in results.cast<Map<String, dynamic>>()) {
      final ok = r['status'] == 'created' || r['status'] == 'duplicate';
      if (!ok && r['status'] != 'rejected') continue; // desconocido: se reintenta
      final changed = await tx.update(
        'laps',
        {'sync_status': ok ? 'synced' : 'rejected', 'reject_reason': r['reason']},
        where: "id = ? AND sync_status = 'pending'",
        whereArgs: [r['id']],
      );
      ok ? synced += changed : rejected += changed;
    }
    return (synced, rejected);
  });

  Future<String?> cursor(String trackId) async {
    final rows = await _db.query('sync_cursor', where: 'track_id = ?', whereArgs: [trackId]);
    return rows.isEmpty ? null : rows.first['cursor'] as String;
  }

  /// Filas y cursor en una sola transacción: si la app muere a la mitad, el
  /// cursor no avanza y los cambios se vuelven a pedir.
  Future<void> applyLeaderboard(String trackId, List<dynamic> entries, String? cursor) =>
      _db.transaction((tx) async {
        for (final e in entries.cast<Map<String, dynamic>>()) {
          await tx.insert('leaderboard', {
            'track_id': trackId,
            'pilot_id': e['pilot_id'],
            'position': e['position'],
            'best_lap_ms': e['best_lap_ms'],
            'points': e['points'],
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        if (cursor != null) {
          await tx.insert('sync_cursor', {
            'track_id': trackId,
            'cursor': cursor,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });

  /// Clasificación oficial guardada más las vueltas aún sin enviar. Donde una
  /// vuelta pendiente altera el orden, puesto y puntos quedan por confirmar.
  Future<List<BoardRow>> board(String trackId) async {
    final official = await _db.query('leaderboard', where: 'track_id = ?', whereArgs: [trackId]);
    final pending = await _db.rawQuery(
      "SELECT pilot_id, MIN(lap_ms) AS ms FROM laps "
      "WHERE track_id = ? AND sync_status = 'pending' GROUP BY pilot_id",
      [trackId],
    );
    final rows = {
      for (final r in official)
        r['pilot_id'] as String: BoardRow(
          r['pilot_id'] as String,
          r['best_lap_ms'] as int,
          position: r['position'] as int,
          points: r['points'] as int,
        ),
    };
    for (final r in pending) {
      final id = r['pilot_id'] as String, ms = r['ms'] as int;
      if (rows[id] == null || ms < rows[id]!.bestLapMs) rows[id] = BoardRow(id, ms);
    }
    final sorted = rows.values.toList()
      ..sort((a, b) {
        final byTime = a.bestLapMs.compareTo(b.bestLapMs);
        return byTime != 0 ? byTime : (a.position ?? 1 << 30).compareTo(b.position ?? 1 << 30);
      });
    return [for (final (i, r) in sorted.indexed) r.position == i + 1 ? r : BoardRow(r.pilotId, r.bestLapMs)];
  }

  Future<int?> bestLap(String pilotId, String trackId) async => Sqflite.firstIntValue(
    await _db.rawQuery(
      "SELECT MIN(lap_ms) FROM laps WHERE pilot_id = ? AND track_id = ? AND sync_status != 'rejected'",
      [pilotId, trackId],
    ),
  );

  Future<void> close() => _db.close();
}
