import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vector_math/vector_math_64.dart';
import 'package:flutter_fractals/core/services/storage/history_store.dart';
import 'package:flutter_fractals/core/models/history/history_entry.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';

class _DelayedHistoryPreferences implements SharedPreferences {
  String? _value;
  final List<({String value, Completer<bool> completer})> _writes = [];

  void completeNewestPendingWrite() {
    final write = _writes.lastWhere((write) => !write.completer.isCompleted);
    _value = write.value;
    write.completer.complete(true);
  }

  @override
  Object? get(String key) => key == HistoryStore.historyKey ? _value : null;

  @override
  Future<bool> setString(String key, String value) {
    final completer = Completer<bool>();
    _writes.add((value: value, completer: completer));
    return completer.future;
  }

  @override
  Future<bool> remove(String key) async {
    if (key == HistoryStore.historyKey) _value = null;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

HistoryEntry _makeEntry(String id, {String moduleId = 'mandelbrot'}) {
  return HistoryEntry(
    id: id,
    moduleId: moduleId,
    view: FractalViewState(
      pan: Vector2(0.0, 0.0),
      zoom: 1.0,
      rotation: Vector3.zero(),
    ),
    params: {},
    visitedAt: DateTime.utc(2024, 1, 1),
  );
}

void main() {
  group('HistoryStore', () {
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
    });

    test('create() factory returns a valid store', () async {
      final store = await HistoryStore.create();
      expect(store, isNotNull);
    });

    test('loadHistory returns empty list when no data stored', () async {
      final store = await HistoryStore.create();
      expect(store.loadHistory(), isEmpty);
    });

    test('saveHistory and loadHistory round-trip entries', () async {
      final store = await HistoryStore.create();
      final entries = [
        _makeEntry('1', moduleId: 'mandelbrot'),
        _makeEntry('2', moduleId: 'julia'),
      ];

      await store.saveHistory(entries);
      final loaded = store.loadHistory();

      expect(loaded, hasLength(2));
      expect(loaded[0].id, equals('1'));
      expect(loaded[0].moduleId, equals('mandelbrot'));
      expect(loaded[1].id, equals('2'));
      expect(loaded[1].moduleId, equals('julia'));
    });

    test('history entries maintain insertion order', () async {
      final store = await HistoryStore.create();
      final entries = [
        _makeEntry('first', moduleId: 'mandelbrot'),
        _makeEntry('second', moduleId: 'julia'),
        _makeEntry('third', moduleId: 'burning_ship'),
      ];

      await store.saveHistory(entries);
      final loaded = store.loadHistory();

      expect(loaded, hasLength(3));
      expect(loaded[0].id, equals('first'));
      expect(loaded[1].id, equals('second'));
      expect(loaded[2].id, equals('third'));
    });

    test('saveHistory caps oldest-first history to most recent entries',
        () async {
      final store = await HistoryStore.create();
      final entries = [
        for (var i = 0; i < HistoryStore.maxHistoryEntries + 2; i++)
          _makeEntry('history_$i'),
      ];

      await store.saveHistory(entries);
      final loaded = store.loadHistory();

      expect(loaded, hasLength(HistoryStore.maxHistoryEntries));
      expect(loaded.first.id, 'history_2');
      expect(loaded.last.id, 'history_${HistoryStore.maxHistoryEntries + 1}');
    });

    test('loadFavorites returns empty list when no data stored', () async {
      final store = await HistoryStore.create();
      expect(store.loadFavorites(), isEmpty);
    });

    test('saveFavorites caps oldest-first favorites to most recent entries',
        () async {
      final store = await HistoryStore.create();
      final entries = [
        for (var i = 0; i < HistoryStore.maxFavoriteEntries + 2; i++)
          _makeEntry('favorite_$i'),
      ];

      await store.saveFavorites(entries);
      final loaded = store.loadFavorites();

      expect(loaded, hasLength(HistoryStore.maxFavoriteEntries));
      expect(loaded.first.id, 'favorite_2');
      expect(loaded.last.id, 'favorite_${HistoryStore.maxFavoriteEntries + 1}');
    });

    test('clearHistory removes all history', () async {
      final store = await HistoryStore.create();
      await store.saveHistory([_makeEntry('1'), _makeEntry('2')]);

      await store.clearHistory();
      expect(store.loadHistory(), isEmpty);
    });

    test('clearHistory stays durable after an earlier save completes',
        () async {
      final preferences = _DelayedHistoryPreferences();
      final store = HistoryStore(preferences);

      final save = store.saveHistory([_makeEntry('stale')]);
      final clear = store.clearHistory();
      await Future<void>.delayed(Duration.zero);

      preferences.completeNewestPendingWrite();
      await Future.wait([save, clear]);

      expect(store.loadHistory(), isEmpty);
    });

    test('loadHistory handles corrupted JSON gracefully', () async {
      SharedPreferences.setMockInitialValues({
        'exploration_history': 'not valid json {{{',
      });
      final store = await HistoryStore.create();
      expect(store.loadHistory(), isEmpty);
    });

    test('mistyped slots load empty without changing either payload', () async {
      final healthyPayload = jsonEncode([_makeEntry('healthy').toJson()]);
      for (final value in <Object>[
        42,
        true,
        1.5,
        <String>['not JSON']
      ]) {
        for (final mistypedKeys in const [
          ['exploration_history'],
          ['exploration_favorites'],
          ['exploration_history', 'exploration_favorites'],
        ]) {
          final initialValues = <String, Object>{
            for (final key in ['exploration_history', 'exploration_favorites'])
              key: mistypedKeys.contains(key) ? value : healthyPayload,
          };
          SharedPreferences.setMockInitialValues(initialValues);
          final preferences = await SharedPreferences.getInstance();
          final store = await HistoryStore.create();

          for (var read = 0; read < 2; read++) {
            expect(
                store.loadHistory().map((entry) => entry.id),
                mistypedKeys.contains('exploration_history')
                    ? []
                    : ['healthy']);
            expect(
                store.loadFavorites().map((entry) => entry.id),
                mistypedKeys.contains('exploration_favorites')
                    ? []
                    : ['healthy']);
            for (final entry in initialValues.entries) {
              expect(preferences.get(entry.key), entry.value);
            }
          }
        }
      }
    });

    test('loadHistory skips corrupted individual entries', () async {
      // Valid JSON array but one entry has missing required fields.
      SharedPreferences.setMockInitialValues({
        'exploration_history':
            '[{"id":"1","moduleId":"mandelbrot","view":{"panX":0,"panY":0,"zoom":1,"rotX":0,"rotY":0,"rotZ":0},"params":{},"visitedAt":"2024-01-01T00:00:00.000Z"},{"bad":"entry"}]',
      });
      final store = await HistoryStore.create();
      final loaded = store.loadHistory();
      // The valid entry should be present; the corrupted one silently skipped.
      expect(loaded, hasLength(1));
      expect(loaded.first.id, equals('1'));
    });

    test('an entry that cannot be parsed survives later saves', () async {
      const unreadable = {
        'id': 'from-newer-build',
        'schema': 99,
        'nested': [1, 2.5, 'x'],
      };
      for (final key in ['exploration_history', 'exploration_favorites']) {
        SharedPreferences.setMockInitialValues({
          key: jsonEncode([unreadable, _makeEntry('valid').toJson()]),
        });
        final store = await HistoryStore.create();
        final favorites = key == 'exploration_favorites';
        final loaded = favorites ? store.loadFavorites() : store.loadHistory();
        final next = [...loaded, _makeEntry('new')];
        // Save two times: the kept entry must not be lost or repeated.
        for (var i = 0; i < 2; i++) {
          await (favorites
              ? store.saveFavorites(next)
              : store.saveHistory(next));
        }

        final prefs = await SharedPreferences.getInstance();
        final payload = jsonDecode(prefs.getString(key)!) as List;
        expect(payload, contains(equals(unreadable)), reason: key);
        expect(payload, hasLength(3), reason: key);
        final reloaded =
            favorites ? store.loadFavorites() : store.loadHistory();
        expect(reloaded.map((entry) => entry.id), ['valid', 'new'],
            reason: 'the unreadable entry stays hidden in $key');
      }
    });
  });
}
