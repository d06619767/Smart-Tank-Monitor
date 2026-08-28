/// Represents a single reading parsed from the Arduino over Bluetooth.
///
/// Expected wire format from the Arduino (one line, newline-terminated):
///   LEVEL:<number>,STATUS:<text>
/// Example:
///   LEVEL:45,STATUS:OK
class TankData {
  final int level; // 0-100 (%)
  final String status; // OK | Filling | Full | Low | Unknown
  final DateTime timestamp;

  const TankData({
    required this.level,
    required this.status,
    required this.timestamp,
  });

  factory TankData.empty() => TankData(
        level: 0,
        status: 'Unknown',
        timestamp: DateTime.now(),
      );

  /// Parses a single already-trimmed line of the form:
  ///   LEVEL:45,STATUS:OK
  /// Returns null if the line is malformed / incomplete so the caller
  /// can simply drop it instead of crashing on bad data.
  static TankData? tryParse(String rawLine) {
    final line = rawLine.trim();
    if (line.isEmpty) return null;

    // Regex tolerates extra whitespace, different casing, and either
    // comma or semicolon between the two fields.
    final regex = RegExp(
      r'LEVEL\s*:\s*(-?\d+)\s*[,;]\s*STATUS\s*:\s*([A-Za-z]+)',
      caseSensitive: false,
    );

    final match = regex.firstMatch(line);
    if (match == null) return null;

    final levelStr = match.group(1);
    final statusStr = match.group(2);
    if (levelStr == null || statusStr == null) return null;

    final parsedLevel = int.tryParse(levelStr);
    if (parsedLevel == null) return null;

    final clampedLevel = parsedLevel.clamp(0, 100);

    return TankData(
      level: clampedLevel,
      status: _normalizeStatus(statusStr),
      timestamp: DateTime.now(),
    );
  }

  static String _normalizeStatus(String raw) {
    final s = raw.trim().toLowerCase();
    switch (s) {
      case 'ok':
        return 'OK';
      case 'filling':
        return 'Filling';
      case 'full':
        return 'Full';
      case 'low':
        return 'Low';
      default:
        return raw;
    }
  }

  @override
  String toString() =>
      'TankData(level: $level, status: $status, timestamp: $timestamp)';
}
