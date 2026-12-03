import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The shared catalog favorites, keyed by catalog ID rather than saved view.
class CatalogFavoritesStore extends ChangeNotifier {
  static const _prefKey = 'catalog_favorite_ids';

  CatalogFavoritesStore() {
    _preferences = _load();
  }

  late final Future<SharedPreferences> _preferences;
  Set<String> _ids = const <String>{};
  bool _disposed = false;

  Future<void> get loaded => _preferences;

  // Replace the snapshot on change so catalog filter caching can use identity.
  Set<String> get ids => _ids;

  bool contains(String id) => _ids.contains(id);

  Future<SharedPreferences> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList(_prefKey);
    if (stored != null && stored.isNotEmpty) {
      _ids = Set.unmodifiable(stored);
      if (!_disposed) notifyListeners();
    }
    return prefs;
  }

  /// Toggles [id] and returns whether it was added.
  Future<bool> toggle(String id) async {
    final prefs = await _preferences;
    final next = {..._ids};
    final added = next.add(id);
    if (!added) next.remove(id);
    _ids = Set.unmodifiable(next);
    final write = prefs.setStringList(_prefKey, next.toList(growable: false));
    if (!_disposed) notifyListeners();
    await write;
    return added;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
