/// Pure-Dart helpers for working with untrusted / loosely-typed JSON data.
///
/// Every helper here follows the "safe fallback" rule: never throw on odd
/// input, always return a usable default instead.
library;

import 'dart:convert';
import 'dart:math' as math;

/// Deep-copies JSON-like structures (maps, lists, scalars).
dynamic deepCopyJson(dynamic value) {
  if (value is Map) {
    return value.map<dynamic, dynamic>(
      (k, v) => MapEntry<String, dynamic>(k.toString(), deepCopyJson(v)),
    );
  }
  if (value is List) {
    return value.map<dynamic>(deepCopyJson).toList();
  }
  return value;
}

/// Coerces any map into `Map<String, dynamic>`; returns an empty map otherwise.
Map<String, dynamic> asStringKeyedMap(dynamic raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    return raw.map<String, dynamic>((k, v) => MapEntry<String, dynamic>(k.toString(), v));
  }
  return <String, dynamic>{};
}

/// Returns the value as a list, or an empty list.
List<dynamic> asList(dynamic raw) {
  if (raw is List) return raw;
  return <dynamic>[];
}

String? safeString(dynamic raw) => raw is String ? raw : null;

num? safeNum(dynamic raw) {
  if (raw is num) return raw;
  if (raw is String) return num.tryParse(raw);
  return null;
}

/// Treats only a literal `true` as true - anything else is false.
bool boolOr(dynamic raw, [bool fallback = false]) => raw is bool ? raw : fallback;

/// Coerces to a num with a fallback (used for counters).
num toNum(dynamic raw, [num fallback = 0]) => safeNum(raw) ?? fallback;

/// String value, or '' for null. Numbers are stringified.
String textOf(dynamic raw) =>
    raw is String ? raw : (raw == null ? '' : raw.toString());

/// Non-blank string or [fallback].
String nonBlank(String? raw, String fallback) {
  final s = raw?.trim() ?? '';
  return s.isEmpty ? fallback : s;
}

/// Normalizes '#RGB' / '#RRGGBB' / '#AARRGGBB' into '#RRGGBB' (uppercase).
String normalizeHexColor(String hex, String fallback) {
  var s = hex.trim().toUpperCase();
  if (s.startsWith('#')) s = s.substring(1);
  final six = RegExp(r'^[0-9A-F]{6}$');
  final eight = RegExp(r'^[0-9A-F]{8}$');
  final three = RegExp(r'^[0-9A-F]{3}$');
  if (six.hasMatch(s)) return '#$s';
  if (eight.hasMatch(s)) return '#${s.substring(2)}';
  if (three.hasMatch(s)) {
    return '#${s[0]}${s[0]}${s[1]}${s[1]}${s[2]}${s[2]}';
  }
  return fallback;
}

/// Generates a reasonably unique id for app instances / list rows.
String newAppId() {
  final rand = math.Random();
  final suffix =
      List<String>.generate(4, (_) => rand.nextInt(36).toRadixString(36)).join();
  return 'app_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}_$suffix';
}

/// Decodes a JSON string into a map; returns null when invalid.
Map<String, dynamic>? decodeJsonMap(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map) return asStringKeyedMap(decoded);
    return null;
  } catch (_) {
    return null;
  }
}

/// File-name-safe slug for exported packages.
String safeFileName(String raw) {
  final s = raw.toLowerCase().trim();
  final buffer = StringBuffer();
  for (final code in s.codeUnits) {
    final ch = String.fromCharCode(code);
    if (RegExp(r'[a-z0-9]').hasMatch(ch)) {
      buffer.write(ch);
    } else {
      buffer.write('_');
    }
  }
  var out = buffer.toString();
  while (out.contains('__')) {
    out = out.replaceAll('__', '_');
  }
  return nonBlank(out, 'miniapp');
}
