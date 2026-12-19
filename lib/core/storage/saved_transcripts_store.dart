import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:transaudio/core/models/transaudio_models.dart';

/// Persists saved transcriptions locally via SharedPreferences JSON encoding.
class SavedTranscriptsStore {
  SavedTranscriptsStore(this._prefs);

  static const _kSavedList = 'transaudio_saved_transcripts_v1';

  final SharedPreferences _prefs;

  List<TranscriptSession> readAll() {
    final raw = _prefs.getString(_kSavedList);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final items = decoded
          .whereType<Map<String, dynamic>>()
          .map(TranscriptSession.fromJson)
          .toList();
      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return items;
    } catch (_) {
      return const [];
    }
  }

  Future<void> writeAll(List<TranscriptSession> sessions) async {
    final payload = jsonEncode(sessions.map((s) => s.toJson()).toList());
    await _prefs.setString(_kSavedList, payload);
  }
}
