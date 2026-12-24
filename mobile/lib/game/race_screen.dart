import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../domain/catalog.dart';
import '../ui/leaderboard_screen.dart';
import '../ui/theme.dart';
import 'race_engine.dart';
import 'race_painter.dart';
import 'sprites.dart';

class RaceScreen extends StatefulWidget {
  const RaceScreen({super.key, required this.state, required this.pilot, required this.track});
  final AppState state;
  final Pilot pilot;
  final Track track;

  @override
  State<RaceScreen> createState() => _RaceScreenState();
}

class _RaceScreenState extends State<RaceScreen> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onFrame);
  final _frame = ValueNotifier(0);
  final _touches = <int, double>{};
  final _keys = <LogicalKeyboardKey>{};
  late RaceEngine _engine = RaceEngine(widget.track, widget.pilot.id);
  Sprites? _sprites;
  Duration _last = Duration.zero;
  bool _saved = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Sprites.load().then((s) {
      if (!mounted) return;
      setState(() => _sprites = s);
      _ticker.start();
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _onFrame(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (_engine.finished) return;
    var input = _touches.isEmpty ? 0.0 : _touches.values.last;
    if (_keys.contains(LogicalKeyboardKey.arrowLeft)) input = -1;
    if (_keys.contains(LogicalKeyboardKey.arrowRight)) input = 1;
    _engine.input = input;
    _engine.advance(dt);
    _frame.value++;
    if (_engine.finished) {
      HapticFeedback.heavyImpact();
      _save();
    }
  }

  /// Se guarda en SQLite en cuanto cruza la meta, sin tocar la red.
  Future<void> _save() async {
    setState(() => _error = null);
    try {
      await widget.state.saveLap(widget.pilot.id, widget.track.id, _engine.lapMs!);
      if (mounted) setState(() => _saved = true);
    } catch (e) {
      debugPrint('Fallo al guardar la vuelta: $e');
      if (mounted) setState(() => _error = 'No se pudo guardar la vuelta');
    }
  }

  void _restart() => setState(() {
    _engine = RaceEngine(widget.track, widget.pilot.id);
    _saved = false;
  });

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.arrowLeft && key != LogicalKeyboardKey.arrowRight) {
      return KeyEventResult.ignored;
    }
    event is KeyUpEvent ? _keys.remove(key) : _keys.add(key);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final sprites = _sprites;
    if (sprites == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final width = MediaQuery.sizeOf(context).width;
    void touch(PointerEvent e) => _touches[e.pointer] = e.position.dx < width / 2 ? -1 : 1;
    return Scaffold(
      body: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: touch,
              onPointerMove: touch,
              onPointerUp: (e) => _touches.remove(e.pointer),
              onPointerCancel: (e) => _touches.remove(e.pointer),
              child: RepaintBoundary(
                child: CustomPaint(painter: RacePainter(_engine, sprites, widget.pilot.id, repaint: _frame)),
              ),
            ),
            SafeArea(
              child: AnimatedBuilder(animation: _frame, builder: (_, _) => _hud()),
            ),
            if (_engine.finished) _result(),
          ],
        ),
      ),
    );
  }

  Widget _hud() {
    final e = _engine;
    final seconds = e.clock < 0 ? 0 : (e.lapMs ?? (e.clock * 1000).floor());
    final cue = switch (e.clock) {
      < 0 => '${(-e.clock).ceil()}',
      < .8 => '¡Ya!',
      _ => null,
    };
    return IgnorePointer(
      ignoring: e.finished,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton.filled(
                  tooltip: 'Abandonar carrera',
                  style: IconButton.styleFrom(backgroundColor: ink, foregroundColor: ice),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(formatLap(seconds), style: numerals(34, shadow: true)),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: e.progress,
                          minHeight: 7,
                          color: widget.pilot.color,
                          backgroundColor: ink.withValues(alpha: .55),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Text('${e.position}.º', style: numerals(44, shadow: true)),
              ],
            ),
            if (cue != null)
              Expanded(
                child: Align(
                  alignment: const Alignment(0, -.45),
                  child: Text(cue, style: numerals(120, shadow: true)),
                ),
              )
            else
              const Spacer(),
            if (e.clock < 2)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: ink.withValues(alpha: .85),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Mantén pulsado un lado para girar. Los cristales te impulsan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: ice, fontSize: 15),
                ),
              )
            else
              Align(
                alignment: Alignment.bottomRight,
                child: Text(
                  '${(e.speed * 1.6).round()} km/h',
                  style: numerals(26, shadow: true, color: e.boost > 0 ? const Color(0xFF7CFFF2) : ice),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _result() => ColoredBox(
    color: ink.withValues(alpha: .72),
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: Image.asset('assets/sprites/${widget.pilot.id}_retrato.png')),
            Text(
              '${widget.pilot.name} llegó ${_engine.position}.º',
              style: const TextStyle(color: ice, fontSize: 20),
            ),
            Text(formatLap(_engine.lapMs!), style: numerals(60)),
            const SizedBox(height: 4),
            Text(
              _error ?? (_saved ? 'Guardada en el teléfono, pendiente de sincronizar' : 'Guardando…'),
              style: const TextStyle(color: mist, fontSize: 15),
            ),
            const SizedBox(height: 24),
            if (_error != null)
              FilledButton(onPressed: _save, child: const Text('Reintentar guardado'))
            else
              FilledButton(onPressed: _saved ? _restart : null, child: const Text('Correr otra vez')),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: _saved
                  ? () => Navigator.pushReplacement(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => LeaderboardScreen(state: widget.state, initialTrack: widget.track),
                      ),
                    )
                  : null,
              child: const Text('Ver clasificación'),
            ),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Volver al inicio')),
          ],
        ),
      ),
    ),
  );
}
