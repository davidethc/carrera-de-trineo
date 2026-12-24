import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/local_db.dart';
import '../domain/catalog.dart';
import 'sync_button.dart';
import 'theme.dart';

/// Lee siempre de SQLite. La red solo entra al pulsar "Sincronizar", y aun así
/// escribe en SQLite, nunca directamente en la pantalla.
class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({super.key, required this.state, required this.initialTrack});
  final AppState state;
  final Track initialTrack;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: tracks.length,
    initialIndex: tracks.indexOf(initialTrack),
    child: Scaffold(
      appBar: AppBar(
        backgroundColor: ink,
        title: Text('Clasificación', style: numerals(26)),
        bottom: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: ice,
          unselectedLabelColor: mist,
          tabs: [for (final t in tracks) Tab(text: t.name)],
        ),
      ),
      body: TabBarView(
        children: [for (final t in tracks) _Board(state: state, track: t)],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SyncButton(state: state),
        ),
      ),
    ),
  );
}

class _Board extends StatefulWidget {
  const _Board({required this.state, required this.track});
  final AppState state;
  final Track track;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  List<BoardRow>? _rows;

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.state.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final rows = await widget.state.db.board(widget.track.id);
    if (mounted) setState(() => _rows = rows);
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    if (rows == null) return const SizedBox.shrink();
    if (rows.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Nadie ha corrido aquí todavía. Corre una vuelta y estrena la tabla.',
            textAlign: TextAlign.center,
            style: TextStyle(color: mist, fontSize: 16),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        for (final (i, row) in rows.indexed) _tile(i + 1, row),
        if (rows.any((r) => r.points == null))
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Text(
              'Orden provisional: hay vueltas sin enviar. Los puntos se confirman al sincronizar.',
              style: TextStyle(color: mist, fontSize: 14),
            ),
          ),
      ],
    );
  }

  Widget _tile(int place, BoardRow row) {
    final pilot = pilotById(row.pilotId);
    final known = pilots.contains(pilot);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            child: Text('$place', style: numerals(30, color: place == 1 ? flare : ice)),
          ),
          SizedBox.square(
            dimension: 62,
            child: known ? Image.asset('assets/sprites/${pilot.id}_retrato.png') : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pilot.name,
                  style: TextStyle(color: pilot.color, fontSize: 18, fontWeight: FontWeight.w800),
                ),
                Text(formatLap(row.bestLapMs), style: numerals(18)),
              ],
            ),
          ),
          Text(
            row.points == null ? 'por confirmar' : '${row.points} pts',
            style: row.points == null ? const TextStyle(color: mist, fontSize: 13) : numerals(20),
          ),
        ],
      ),
    );
  }
}
