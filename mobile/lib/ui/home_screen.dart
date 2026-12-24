import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../domain/catalog.dart';
import '../game/race_screen.dart';
import 'leaderboard_screen.dart';
import 'privacy_policy_screen.dart';
import 'sync_button.dart';
import 'theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.state});
  final AppState state;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _pilot = 0, _track = 0;
  int? _best;

  Pilot get pilot => pilots[_pilot];
  Track get track => tracks[_track];

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_loadBest);
    widget.state.refresh();
  }

  @override
  void dispose() {
    widget.state.removeListener(_loadBest);
    super.dispose();
  }

  Future<void> _loadBest() async {
    final p = pilot, t = track;
    final best = await widget.state.db.bestLap(p.id, t.id);
    if (mounted && p == pilot && t == track) setState(() => _best = best);
  }

  void _select({int? pilot, int? track}) {
    setState(() {
      _pilot = pilot ?? _pilot;
      _track = track ?? _track;
    });
    _loadBest();
  }

  /// Vuelta sin conducir, para probar el guardado y la sincronización.
  Future<void> _simulate() async {
    final messenger = ScaffoldMessenger.of(context);
    final ms = 52000 + Random().nextInt(18000);
    String message;
    try {
      await widget.state.saveLap(pilot.id, track.id, ms);
      message = '${pilot.name}: ${formatLap(ms)} guardada en el teléfono';
    } catch (_) {
      message = 'No se pudo guardar la vuelta';
    }
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final best = _best;
    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [track.sky[0], Color.lerp(track.sky[1], ink, .35)!, ink],
            stops: const [0, .45, .72],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Carrera\nde Trineo', style: numerals(44)),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Image.asset(
                      'assets/sprites/${pilot.id}_retrato.png',
                      key: ValueKey(pilot.id),
                      fit: BoxFit.contain,
                      semanticLabel: '${pilot.name}, ${pilot.animal}, en su trineo',
                    ),
                  ),
                ),
                Text(pilot.name, style: numerals(30, color: pilot.color)),
                Text('${pilot.animal}. ${pilot.motto}.', style: const TextStyle(color: mist, fontSize: 15)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final (i, p) in pilots.indexed)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: i == pilots.length - 1 ? 0 : 8),
                          child: _Choice(
                            selected: i == _pilot,
                            color: p.color,
                            label: p.name,
                            onTap: () => _select(pilot: i),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final (i, t) in tracks.indexed)
                  _TrackTile(
                    track: t,
                    selected: i == _track,
                    onTap: () => _select(track: i),
                  ),
                const SizedBox(height: 6),
                Text(
                  best == null
                      ? '${pilot.name} aún no corrió aquí'
                      : 'Mejor vuelta de ${pilot.name} aquí: ${formatLap(best)}',
                  style: const TextStyle(color: mist, fontSize: 14),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => RaceScreen(state: widget.state, pilot: pilot, track: track),
                    ),
                  ),
                  child: const Text('Iniciar carrera'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => LeaderboardScreen(state: widget.state, initialTrack: track),
                          ),
                        ),
                        child: const Text('Clasificación'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: SyncButton(state: widget.state)),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    // Herramienta de pruebas: las tiendas rechazan que llegue al público.
                    if (kDebugMode)
                      TextButton(onPressed: _simulate, child: const Text('Registrar vuelta simulada')),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen()),
                      ),
                      child: const Text('Privacidad'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.selected, required this.color, required this.label, required this.onTap});
  final bool selected;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected ? color : deep,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Center(
            child: Text(
              label,
              style: TextStyle(color: selected ? ink : ice, fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
        ),
      ),
    ),
  );
}

class _TrackTile extends StatelessWidget {
  const _TrackTile({required this.track, required this.selected, required this.onTap});
  final Track track;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected ? ice.withValues(alpha: .14) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: track.sky,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.name,
                      style: const TextStyle(color: ice, fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                    Text(track.blurb, style: const TextStyle(color: mist, fontSize: 13)),
                  ],
                ),
              ),
              if (selected) const Icon(Icons.check, color: ice),
            ],
          ),
        ),
      ),
    ),
  );
}
