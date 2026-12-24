import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Política de privacidad dentro de la app, legible sin conexión.
/// El mismo texto está en PRIVACIDAD.md: si cambia uno, cambia el otro.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const privacyPolicy = [
    (
      'Qué guarda la app',
      'Por cada vuelta: el piloto del juego, el circuito, el tiempo, la fecha y un código '
          'aleatorio que evita duplicados. Todo queda en tu teléfono.',
    ),
    (
      'Qué se envía',
      'Solo al pulsar Sincronizar, esas mismas vueltas viajan al servidor del juego para calcular '
          'la clasificación. Si nunca sincronizas, no sale nada del teléfono.',
    ),
    (
      'Qué no se pide',
      'No hay cuentas, anuncios, compras ni analítica. La app no pide tu nombre, tu correo, tu '
          'ubicación, tus contactos ni tus fotos.',
    ),
    (
      'Cómo borrar tus datos',
      'Al desinstalar la app se borra lo guardado en el teléfono. Las vueltas enviadas no llevan '
          'ningún dato que las relacione contigo.',
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: ink,
      title: Text('Política de privacidad', style: numerals(24)),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        for (final (title, body) in privacyPolicy) ...[
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(color: ice, fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(body, style: const TextStyle(color: mist, fontSize: 16, height: 1.45)),
        ],
      ],
    ),
  );
}
