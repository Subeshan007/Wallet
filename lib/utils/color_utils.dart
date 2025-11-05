import 'package:flutter/material.dart';

/// Deterministic color utilities for avatars, accents, and tags
class ColorUtils {
  static const List<Color> _palette = [
    Color(0xFF1976D2), // Primary Blue
    Color(0xFF6C63FF), // Indigo
    Color(0xFF00BCD4), // Cyan
    Color(0xFFFF7043), // Deep Orange
    Color(0xFF43A047), // Green
    Color(0xFFEF5350), // Red
    Color(0xFFAB47BC), // Purple
    Color(0xFFFFB300), // Amber
  ];

  /// Maps a string to a stable color from the palette
  static Color colorFromString(String value) {
    int hash = 0;
    for (int i = 0; i < value.length; i++) {
      hash = value.codeUnitAt(i) + ((hash << 5) - hash);
    }
    final index = hash.abs() % _palette.length;
    return _palette[index];
  }

  /// Returns a soft background of the color
  static Color softBackground(Color c) => c.withValues(alpha: 0.10);
}
