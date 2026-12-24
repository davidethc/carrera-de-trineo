import 'package:flutter/foundation.dart';

import '../domain/catalog.dart';
import 'local_db.dart';
import 'sync_service.dart';

/// Une base local y sincronización, y avisa a las pantallas cuando algo cambia.
class AppState extends ChangeNotifier {
  AppState(this.db, this._sync);
  final LocalDb db;
  final SyncService _sync;

  int pending = 0;
  bool syncing = false;

  Future<void> refresh() async {
    pending = await db.countByStatus('pending');
    notifyListeners();
  }

  Future<void> saveLap(String pilotId, String trackId, int lapMs) async {
    await db.saveLap(pilotId, trackId, lapMs);
    await refresh();
  }

  /// Devuelve el mensaje para la persona.
  Future<String> sync() async {
    if (syncing) return 'Ya se está sincronizando';
    syncing = true;
    notifyListeners();
    try {
      final r = await _sync.sync(tracks.map((t) => t.id));
      final sent = switch (r.synced) {
        0 => 'Clasificación al día',
        1 => '1 vuelta enviada',
        final n => '$n vueltas enviadas',
      };
      return r.rejected == 0 ? sent : '$sent. Rechazadas por el servidor: ${r.rejected}';
    } on SyncException catch (e) {
      return e.message;
    } catch (e) {
      debugPrint('Fallo al sincronizar: $e');
      return 'No se pudo sincronizar. Tus vueltas siguen guardadas.';
    } finally {
      syncing = false;
      await refresh();
    }
  }
}
