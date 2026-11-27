import 'package:flutter/material.dart';

abstract final class Palette {
  static const teal = Color(0xFF006766);
  static const background = Color(0xFFD9E6E5);
  static const card = Color(0xFFF1F6F8);
  static const muted = Color(0xFF678483);
  static const hint = Color(0xFFA7B2B1);
  static const error = Color(0xFFC6151D);
  static const errorBackground = Color(0xFFECE4E3);
}

final appTheme = ThemeData(
  useMaterial3: true,
  scaffoldBackgroundColor: Palette.background,
  colorScheme: ColorScheme.fromSeed(
    seedColor: Palette.teal,
    primary: Palette.teal,
  ),
);
