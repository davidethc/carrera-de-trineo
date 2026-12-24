import 'dart:convert';

import 'package:http/http.dart' as http;

import 'local_db.dart';

class SyncReport {
  const SyncReport(this.synced, this.rejected);
  final int synced, rejected;
}

class SyncException implements Exception {
  const SyncException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Primero sube, después baja: así la clasificación que llega ya incluye las
/// vueltas propias.
class SyncService {
  SyncService(this._db, this._client, this._baseUrl);
  final LocalDb _db;
  final http.Client _client;
  final Uri _baseUrl;

  static const _batchSize = 200; // el servidor admite 500
  static const _timeout = Duration(seconds: 10);

  Future<SyncReport> sync(Iterable<String> trackIds) async {
    var synced = 0, rejected = 0;
    while (true) {
      final laps = await _db.pendingLaps(_batchSize);
      if (laps.isEmpty) break;
      final reply = await _send(
        () => _client.post(
          _baseUrl.resolve('/sync/batch'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode({'laps': laps}),
        ),
      );
      final (ok, bad) = await _db.applyBatchResults(reply['results'] as List);
      // Sin avance, repetir el mismo lote sería un bucle infinito.
      if (ok + bad == 0) throw const SyncException('El servidor no confirmó las vueltas');
      synced += ok;
      rejected += bad;
    }
    for (final track in trackIds) {
      final cursor = await _db.cursor(track);
      final uri = _baseUrl
          .resolve('/leaderboard')
          .replace(queryParameters: {'track_id': track, 'updated_after': ?cursor});
      final reply = await _send(() => _client.get(uri));
      await _db.applyLeaderboard(track, reply['entries'] as List, reply['next_cursor'] as String?);
    }
    return SyncReport(synced, rejected);
  }

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() request) async {
    final http.Response response;
    try {
      response = await request().timeout(_timeout);
    } on Exception {
      // Las vueltas siguen en 'pending'; no se pierde nada.
      throw const SyncException('Sin conexión con el servidor. Tus vueltas siguen guardadas.');
    }
    if (response.statusCode != 200) {
      throw SyncException('El servidor respondió ${response.statusCode}. Inténtalo más tarde.');
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }
}
