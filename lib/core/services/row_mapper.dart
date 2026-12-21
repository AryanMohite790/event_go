/// Translates between the app's models (camelCase maps with local ISO
/// timestamps) and Postgres rows (snake_case, UTC timestamps).
///
/// Keeping this in one place means the model classes do not change.
class RowMapper {
  RowMapper._();

  /// Map keys that hold timestamps.
  static const Set<String> timestampKeys = {
    'startDate',
    'endDate',
    'createdAt',
    'registeredAt',
    'issuedAt',
    'joinedAt',
  };

  static String toSnake(String key) => key.replaceAllMapped(
        RegExp(r'[A-Z]'),
        (m) => '_${m[0]!.toLowerCase()}',
      );

  static String toCamel(String key) => key.replaceAllMapped(
        RegExp(r'_([a-z])'),
        (m) => m[1]!.toUpperCase(),
      );

  /// Model map -> database row. Timestamps are sent as UTC so Postgres does
  /// not misread a zone-less local time.
  static Map<String, dynamic> toRow(Map<String, dynamic> map) {
    return {
      for (final entry in map.entries)
        toSnake(entry.key): _encode(entry.key, entry.value),
    };
  }

  /// Database row -> model map. Timestamps come back as local-time ISO
  /// strings, which is what the models' `DateTime.parse` expects.
  static Map<String, dynamic> fromRow(Map<String, dynamic> row) {
    return {
      for (final entry in row.entries)
        toCamel(entry.key): _decode(toCamel(entry.key), entry.value),
    };
  }

  static dynamic _encode(String key, dynamic value) {
    if (value is String && timestampKeys.contains(key)) {
      return DateTime.parse(value).toUtc().toIso8601String();
    }
    return value;
  }

  static dynamic _decode(String key, dynamic value) {
    if (value is String && timestampKeys.contains(key)) {
      return DateTime.parse(value).toLocal().toIso8601String();
    }
    return value;
  }
}
