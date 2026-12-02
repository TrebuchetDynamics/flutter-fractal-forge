import 'dart:convert';
import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_fractals/core/models/history/history_entry.dart';

/// Persists exploration history and favorites to local storage.
///
/// History entries are stored in SharedPreferences as JSON.
/// Maintains separate storage for:
/// - Navigation history (limited size, auto-trimmed)
/// - Favorites (unlimited, user-managed)
///
/// {@category Services}
class HistoryStore {
  final SharedPreferences _prefs;
  Future<void>? _writeQueue;

  static const String _historyKey = 'exploration_history';
  static const String historyKey = _historyKey;
  static const String _favoritesKey = 'exploration_favorites';
  static const int maxHistoryEntries = 100;
  static const int maxFavoriteEntries = 500;

  HistoryStore(this._prefs);

  /// Creates a new [HistoryStore] instance.
  static Future<HistoryStore> create() async {
    final prefs = await SharedPreferences.getInstance();
    return HistoryStore(prefs);
  }

  /// Loads the navigation history.
  ///
  /// Returns entries in chronological order (oldest first).
  List<HistoryEntry> loadHistory() => _loadEntries(_historySlot);

  /// Saves the navigation history.
  ///
  /// Automatically trims to [maxHistoryEntries].
  Future<void> saveHistory(List<HistoryEntry> entries) async {
    await _enqueueWrite(() => _saveEntries(_historySlot, entries));
  }

  /// Loads the user's favorite locations.
  List<HistoryEntry> loadFavorites() => _loadEntries(_favoritesSlot);

  /// Saves the user's favorite locations.
  ///
  /// Capped at [maxFavoriteEntries] to prevent unbounded storage growth.
  Future<void> saveFavorites(List<HistoryEntry> favorites) async {
    await _enqueueWrite(() => _saveEntries(_favoritesSlot, favorites));
  }

  /// Clears all navigation history.
  Future<void> clearHistory() async {
    await _enqueueWrite(() async {
      await _prefs.remove(_historyKey);
    });
  }

  /// Clears all favorites.
  Future<void> clearFavorites() async {
    await _enqueueWrite(() async {
      await _prefs.remove(_favoritesKey);
    });
  }

  List<HistoryEntry> _loadEntries(_HistoryStoreSlot slot) {
    final payload = _prefs.get(slot.key);
    return _HistoryEntryCodec.parse(payload is String ? payload : null,
        slotLabel: slot.label);
  }

  Future<void> _saveEntries(
    _HistoryStoreSlot slot,
    List<HistoryEntry> entries,
  ) async {
    final bounded = slot.mostRecent(entries);
    final previous = _prefs.get(slot.key);
    await _prefs.setString(
      slot.key,
      _HistoryEntryCodec.serialize(
        bounded,
        unreadable:
            _HistoryEntryCodec.unreadable(previous is String ? previous : null),
      ),
    );
  }

  Future<void> _enqueueWrite(Future<void> Function() write) {
    final previous = _writeQueue;
    final result = previous == null
        ? Future<void>.sync(write)
        : previous.then((_) => write());
    late final Future<void> tracked;
    tracked = result.catchError((Object _, StackTrace __) {}).whenComplete(() {
      if (identical(_writeQueue, tracked)) _writeQueue = null;
    });
    _writeQueue = tracked;
    return result;
  }
}

const _historySlot = _HistoryStoreSlot(
  key: HistoryStore._historyKey,
  label: 'history',
  maxEntries: HistoryStore.maxHistoryEntries,
);

const _favoritesSlot = _HistoryStoreSlot(
  key: HistoryStore._favoritesKey,
  label: 'favorites',
  maxEntries: HistoryStore.maxFavoriteEntries,
);

/// Storage contract for one SharedPreferences-backed history collection.
///
/// Entries are expected oldest-first. When a slot exceeds its cap, the oldest
/// entries are dropped and the most recent tail is retained.
class _HistoryStoreSlot {
  final String key;
  final String label;
  final int maxEntries;

  const _HistoryStoreSlot({
    required this.key,
    required this.label,
    required this.maxEntries,
  }) : assert(maxEntries > 0);

  List<HistoryEntry> mostRecent(List<HistoryEntry> entries) {
    if (entries.length <= maxEntries) return entries;
    return entries.sublist(entries.length - maxEntries);
  }
}

class _HistoryEntryCodec {
  const _HistoryEntryCodec._();

  static List<HistoryEntry> parse(String? payload,
      {required String slotLabel}) {
    if (payload == null || payload.isEmpty) return [];
    try {
      final decoded = jsonDecode(payload) as List;
      final entries = <HistoryEntry>[];
      for (final item in decoded) {
        try {
          final entry =
              HistoryEntry.fromJson((item as Map).cast<String, Object?>());
          entries.add(entry);
        } catch (e) {
          // Skip corrupted entry, continue with others.
          AppLogger.instance.warn('storage', 'Skipping invalid history entry',
              data: {'slot': slotLabel, 'error': '$e'});
        }
      }
      return entries;
    } catch (e) {
      // Corrupted JSON, return empty list.
      AppLogger.instance.warn('storage', 'Failed to parse history JSON',
          data: {'slot': slotLabel, 'error': '$e'});
      return [];
    }
  }

  /// The decoded entries of [payload] that [parse] skips. A save writes them
  /// back, so an entry from another app version is not deleted.
  static List<Object?> unreadable(String? payload) {
    if (payload == null || payload.isEmpty) return const [];
    try {
      return [
        for (final item in jsonDecode(payload) as List)
          if (!_parses(item)) item,
      ];
    } catch (_) {
      return const [];
    }
  }

  static bool _parses(Object? item) {
    try {
      HistoryEntry.fromJson((item as Map).cast<String, Object?>());
      return true;
    } catch (_) {
      return false;
    }
  }

  static String serialize(
    List<HistoryEntry> entries, {
    List<Object?> unreadable = const [],
  }) {
    return jsonEncode([...entries.map((e) => e.toJson()), ...unreadable]);
  }
}
