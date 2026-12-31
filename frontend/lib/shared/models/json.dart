/// Defensive readers. Anything missing or malformed becomes null or the given
/// fallback, never zero or a healthy-looking default.
typedef Json = Map<String, dynamic>;

double? readNumber(Object? value) => value is num && value.isFinite ? value.toDouble() : null;

int readInt(Object? value, [int fallback = 0]) => value is num && value.isFinite ? value.toInt() : fallback;

DateTime? readTime(Object? value) => value is String ? DateTime.tryParse(value)?.toUtc() : null;

List<T> readList<T>(Object? value, T Function(Json) convert) =>
    value is List ? value.whereType<Json>().map(convert).toList() : <T>[];

/// Matches "TERRACE_BOOSTER" to `terraceBooster`.
T readEnum<T extends Enum>(List<T> values, Object? raw, T fallback) {
  for (final value in values) {
    if (wireName(value) == raw) return value;
  }
  return fallback;
}

/// The API spelling of an enum value: `terraceBooster` is "TERRACE_BOOSTER".
String wireName(Enum value) =>
    value.name.replaceAllMapped(RegExp('[A-Z]'), (match) => '_${match[0]}').toUpperCase();
