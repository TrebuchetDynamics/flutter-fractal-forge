import 'package:flutter_fractals/features/catalog/data/catalog_favorites_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads legacy favorites and persists each toggle with one notification',
      () async {
    const key = 'catalog_favorite_ids';
    SharedPreferences.setMockInitialValues({
      key: ['core.julia']
    });
    final prefs = await SharedPreferences.getInstance();
    final store = CatalogFavoritesStore();
    addTearDown(store.dispose);
    await store.loaded;
    expect(store.contains('core.julia'), isTrue);
    final initialIds = store.ids;
    var notifications = 0;
    store.addListener(() => notifications++);

    await store.toggle('core.mandelbrot');
    expect(notifications, 1);
    expect(store.ids, {'core.julia', 'core.mandelbrot'});
    expect(initialIds, {'core.julia'});
    expect(store.ids, isNot(same(initialIds)));
    expect(prefs.getStringList(key), ['core.julia', 'core.mandelbrot']);

    await store.toggle('core.mandelbrot');
    expect(notifications, 2);
    expect(store.contains('core.mandelbrot'), isFalse);
    expect(prefs.getStringList(key), ['core.julia']);
  });

  test('overlapping toggles persist both changes', () async {
    const key = 'catalog_favorite_ids';
    SharedPreferences.setMockInitialValues({});
    final store = CatalogFavoritesStore();
    addTearDown(store.dispose);
    final prefs = await SharedPreferences.getInstance();

    final first = store.toggle('core.julia');
    final second = store.toggle('core.mandelbrot');
    expect(await Future.wait([first, second]), [true, true]);
    expect(store.ids, {'core.julia', 'core.mandelbrot'});
    expect(prefs.getStringList(key), ['core.julia', 'core.mandelbrot']);
  });

  test('a toggle before loading still removes an existing favorite', () async {
    const key = 'catalog_favorite_ids';
    SharedPreferences.setMockInitialValues({
      key: ['core.julia']
    });
    final store = CatalogFavoritesStore();
    addTearDown(store.dispose);

    await store.toggle('core.julia');

    expect(store.ids, isEmpty);
    expect((await SharedPreferences.getInstance()).getStringList(key), isEmpty);
  });
}
