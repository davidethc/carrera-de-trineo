import 'package:material_ui/material_ui.dart';

const ink = Color(0xFF10203A);
const deep = Color(0xFF1A3153);
const ice = Color(0xFFF1F7FB);
const mist = Color(0xFFABC2D8);
const flare = Color(0xFFFF7A33);

/// Cifras de ancho fijo: el cronómetro no baila al cambiar de número.
TextStyle numerals(double size, {bool shadow = false, Color color = ice}) => TextStyle(
  fontSize: size,
  height: 1.05,
  color: color,
  fontWeight: FontWeight.w900,
  fontStyle: FontStyle.italic,
  fontFeatures: const [FontFeature.tabularFigures()],
  shadows: shadow ? const [Shadow(color: Color(0xCC10203A), blurRadius: 6, offset: Offset(0, 2))] : null,
);

ThemeData buildTheme() {
  const shape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)));
  const label = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: flare,
      brightness: Brightness.dark,
    ).copyWith(primary: flare, onPrimary: ink, surface: ink, onSurface: ice),
    scaffoldBackgroundColor: ink,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 56), shape: shape, textStyle: label),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: shape,
        foregroundColor: ice,
        side: const BorderSide(color: Color(0xFF4A6688)),
        textStyle: label.copyWith(fontSize: 15),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: mist),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ice,
      contentTextStyle: TextStyle(color: ink, fontSize: 15),
    ),
  );
}
