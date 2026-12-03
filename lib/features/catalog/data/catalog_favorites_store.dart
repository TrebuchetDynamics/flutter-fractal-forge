import 'package:flutter/foundation.dart';
import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The shared catalog favorites, keyed by catalog ID rather than saved view.
class CatalogFavoritesStore extends ChangeNotifier {
  static const _prefKey = 'catalog_favorite_ids';

  CatalogFavoritesStore() {
    _preferences = _load();
  }

  late Future<SharedPreferences?> _preferences;
  Future<void> _pendingWrite = Future<void>.value();
  Set<String> _ids = const <String>{};
  bool _disposed = false;

  Future<void> get loaded => _preferences;

  // Replace the snapshot on change so catalog filter caching can use identity.
  Set<String> get ids => _ids;

  bool contains(String id) => _ids.contains(id);

  Future<SharedPreferences?> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(_prefKey);
      if (stored != null && stored.isNotEmpty) {
        _ids = Set.unmodifiable(stored);
        if (!_disposed) notifyListeners();
      }
      return prefs;
    } catch (error) {
      AppLogger.instance.warn('catalog', 'Could not load favorites',
          data: {'error': error.toString()});
      return null;
    }
  }

  /// Toggles [id] and returns whether it was added, or null on storage failure.
  Future<bool?> toggle(String id) {
    // Each full-list write must start from the last successfully saved set.
    final result = _pendingWrite.then((_) => _saveToggle(id));
    _pendingWrite = result.then<void>((_) {});
    return result;
  }

  Future<bool?> _saveToggle(String id) async {
    final prefs = await _preferences ?? await (_preferences = _load());
    if (prefs == null) return null;
    final next = {..._ids};
    final added = next.add(id);
    if (!added) next.remove(id);
    final previous = prefs.getStringList(_prefKey);
    var saved = false;
    try {
      saved = await prefs.setStringList(_prefKey, next.toList(growable: false));
      if (!saved) {
        AppLogger.instance.warn('catalog', 'Favorites write was rejected');
      }
    } catch (error) {
      AppLogger.instance.warn('catalog', 'Could not save favorites',
          data: {'error': error.toString()});
    }
    if (!saved) {
      // The legacy API changes its cache before the platform write completes.
      // Restore just this key; reloading would discard other pending changes.
      try {
        final restored = previous == null
            ? await prefs.remove(_prefKey)
            : await prefs.setStringList(_prefKey, previous);
        if (!restored) {
          AppLogger.instance.warn('catalog', 'Favorites restore was rejected');
        }
      } catch (error) {
        AppLogger.instance.warn('catalog', 'Could not restore favorites',
            data: {'error': error.toString()});
      }
      return null;
    }
    _ids = Set.unmodifiable(next);
    if (!_disposed) notifyListeners();
    return added;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
