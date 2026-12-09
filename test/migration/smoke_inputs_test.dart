import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/baseline_inventory.dart';
import 'support/reference_capture.dart';

const _asset = '$referenceRoot/smoke-inputs.json';
const _moduleIds = ['mandelbrot', 'mandelbulb'];
const _regenerate =
    'Run python3 tool/generate_smoke_inputs.py from the repo root.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled smoke inputs match the retained source bytes', () async {
    final text = await rootBundle.loadString(_asset);
    final subset = jsonDecode(text) as Map;
    final expected = <String, Object?>{};
    for (final kind in ['parameters', 'presets']) {
      final bytes = File('migration/baseline/$kind.json').readAsBytesSync();
      final sourceText = utf8.decode(bytes);
      final source = jsonDecode(sourceText) as Map;
      final records = {
        for (final id in _moduleIds)
          id: (source['payload']['records'] as List)
              .singleWhere((record) => record['module_id'] == id),
      };
      for (final record in records.entries) {
        // Both documents place record objects six spaces deep.
        final rawRecord = canonicalJson(record.value)
            .trimRight()
            .split('\n')
            .map((line) => '      $line')
            .join('\n');
        expect(sourceText.contains(rawRecord), isTrue,
            reason:
                '$kind/${record.key} is not a verbatim record. $_regenerate');
      }
      final hash = referenceHash(bytes);
      expect(subset[kind]['source_sha256'], hash,
          reason: '$kind source SHA-256 differs. $_regenerate');
      expect(subset[kind]['records'], records,
          reason: '$kind records differ. $_regenerate');
      expected[kind] = {'records': records, 'source_sha256': hash};
    }
    expect(text, canonicalJson(expected),
        reason: 'Bundled smoke input bytes differ. $_regenerate');
  });

  test('bundled presets produce the four frozen M0 inputs', () async {
    final subset = jsonDecode(await rootBundle.loadString(_asset)) as Map;
    final manifest =
        jsonDecode(await rootBundle.loadString('$referenceRoot/manifest.json'))
            as Map;
    final registry = ModuleRegistry();
    for (final id in _moduleIds) {
      final module = registry.byId(id);
      final defaultPreset = defaultPresetFromRecords(
        subset['presets']['records'][id] as Map,
        subset['parameters']['records'][id] as Map,
      );
      for (final stateId in [id, '$id-edited']) {
        final m0 = (manifest['records'] as List)
            .singleWhere((r) => r['state_id'] == stateId);
        final preset =
            referencePreset(module, stateId, defaultPreset: defaultPreset);
        final inputs = referenceInputs(module, preset);
        expect(objectHash(inputs), m0['input_sha256'], reason: stateId);
        expect(inputs, m0['inputs'], reason: stateId);
      }
    }
  });
}
