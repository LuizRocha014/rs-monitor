import 'package:flutter/material.dart';

/// Cores do design "RS Monitor" (fundo quase preto, azul de destaque, âmbar e vermelho só para alerta).
abstract final class RsColors {
  static const black = Color(0xFF000000);
  static const bg = Color(0xFF05070A);
  static const surface = Color(0xFF0C1117);
  static const surfaceDeep = Color(0xFF0A0F15);
  static const nav = Color(0xFF080B0F);
  static const border = Color(0xFF18222E);
  static const divider = Color(0xFF141C26);
  static const chipBorder = Color(0xFF1E2A38);
  static const track = Color(0xFF111821);
  static const ledOff = Color(0xFF10161E);
  static const text = Color(0xFFE8EEF5);
  static const textStrong = Color(0xFFF4F8FC);
  static const text2 = Color(0xFFC9D3DF);
  static const muted = Color(0xFF8A97A8);
  static const muted2 = Color(0xFF6B7888);
  static const ok = Color(0xFF3DDC97);
  static const warn = Color(0xFFFFB020);
  static const warnText = Color(0xFFFFC85C);
  static const warnBorder = Color(0xFF3A2E10);
  static const warnBg = Color(0xFF1A1405);
  static const danger = Color(0xFFFF4D3D);
  static const dangerText = Color(0xFFFF8A7D);
  static const dangerBg = Color(0xFF1A0A08);
  static const dangerBorder = Color(0xFF5A1D18);
  static const redZone = Color(0xFF3A1512);
}

abstract final class RsText {
  /// Rótulos em caixa alta (Chakra Petch).
  static TextStyle label(double size, {Color color = RsColors.muted, double spacing = 1.5, FontWeight weight = FontWeight.w500}) =>
      TextStyle(fontFamily: 'ChakraPetch', fontSize: size, letterSpacing: spacing, color: color, fontWeight: weight, height: 1.2);

  /// Números grandes (Barlow Semi Condensed, algarismos de largura fixa).
  static TextStyle number(double size, {Color color = RsColors.text, bool italic = false, FontWeight weight = FontWeight.w700}) => TextStyle(
        fontFamily: 'BarlowSemiCondensed',
        fontSize: size,
        fontWeight: weight,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: color,
        height: 1,
      );

  static TextStyle body(double size, {Color color = RsColors.text, FontWeight weight = FontWeight.w400}) =>
      TextStyle(fontFamily: 'Barlow', fontSize: size, color: color, fontWeight: weight);
}

ThemeData buildTheme(Color accent) {
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: Brightness.dark,
  ).copyWith(primary: accent, onPrimary: const Color(0xFF02060C), surface: RsColors.bg, onSurface: RsColors.text);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: RsColors.bg,
    fontFamily: 'Barlow',
    dividerColor: RsColors.divider,
    appBarTheme: AppBarTheme(
      backgroundColor: RsColors.bg,
      foregroundColor: RsColors.text,
      elevation: 0,
      titleTextStyle: RsText.label(18, color: RsColors.text, spacing: 2, weight: FontWeight.w600),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    switchTheme: SwitchThemeData(
      // Bolinha clara sobre o trilho na cor de destaque (antes sumia: azul sobre azul).
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? RsColors.textStrong : RsColors.muted),
    ),
  );
}
