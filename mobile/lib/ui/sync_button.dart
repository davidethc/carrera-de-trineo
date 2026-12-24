import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';

class SyncButton extends StatelessWidget {
  const SyncButton({super.key, required this.state});
  final AppState state;

  Future<void> _sync(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = await state.sync();
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => OutlinedButton.icon(
      onPressed: state.syncing ? null : () => _sync(context),
      icon: state.syncing
          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.sync),
      label: Text(
        state.syncing
            ? 'Sincronizando…'
            : state.pending == 0
            ? 'Sincronizar'
            : 'Sincronizar (${state.pending})',
      ),
    ),
  );
}
