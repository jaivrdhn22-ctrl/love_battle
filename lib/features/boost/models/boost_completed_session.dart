import 'dart:convert';

/// Summary persisted when a boost window ends (real metrics from Firestore).
class BoostCompletedSession {
  const BoostCompletedSession({
    required this.impressions,
    required this.likes,
    required this.matches,
    required this.endedAt,
  });

  final int impressions;
  final int likes;
  final int matches;
  final DateTime endedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'impressions': impressions,
        'likes': likes,
        'matches': matches,
        'endedAtMs': endedAt.millisecondsSinceEpoch,
      };

  static BoostCompletedSession? fromJsonMap(Map<String, dynamic>? map) {
    if (map == null) return null;
    final ms = map['endedAtMs'];
    if (ms is! num) return null;
    final ended = DateTime.fromMillisecondsSinceEpoch(ms.toInt(), isUtc: true)
        .toLocal();
    return BoostCompletedSession(
      impressions: _readInt(map['impressions']),
      likes: _readInt(map['likes']),
      matches: _readInt(map['matches']),
      endedAt: ended,
    );
  }

  static BoostCompletedSession? fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return fromJsonMap(decoded);
    } catch (_) {
      return null;
    }
  }

  String toJsonString() => jsonEncode(toJson());

  static int _readInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return 0;
  }
}

/// Live counters for the active boost card (mirrors `currentBoostSession` in Firestore).
class BoostLiveSessionStats {
  const BoostLiveSessionStats({
    required this.impressions,
    required this.likes,
    required this.matches,
  });

  final int impressions;
  final int likes;
  final int matches;

  static const BoostLiveSessionStats zero = BoostLiveSessionStats(
    impressions: 0,
    likes: 0,
    matches: 0,
  );
}
