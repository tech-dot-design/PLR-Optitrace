// ─────────────────────────────────────────────────────────────────
//  utils/helpers.dart
//  Pure utility / math helpers shared across the app.
// ─────────────────────────────────────────────────────────────────
import 'dart:math';

/// Logistic sigmoid: maps any real → (0, 1).
double sigmoid(double x) => 1.0 / (1.0 + exp(-x));

/// Format a DateTime as  DD/MM/YYYY  HH:MM
String formatTimestamp(DateTime dt) {
  String p(int n) => n.toString().padLeft(2, '0');
  return '${p(dt.day)}/${p(dt.month)}/${dt.year}  ${p(dt.hour)}:${p(dt.minute)}';
}

/// Clamp + round a double to [decimals] decimal places.
double roundTo(double v, int decimals) {
  final factor = pow(10, decimals).toDouble();
  return (v * factor).roundToDouble() / factor;
}