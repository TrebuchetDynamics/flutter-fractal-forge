import 'dart:convert';
import 'dart:io';

// Existing locked hashing dependency.
// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

const _color = 'shaders/shared/color.glsl';
const _complex = 'shaders/shared/complex.glsl';

typedef _Variant = (String name, int count, String hash);

// Counts exclude the two canonical files. Variant hashes cover only the body,
// with comments and whitespace removed.
const _helpers = <String,
    ({String canonicalFile, int canonicalCount, List<_Variant> variants})>{
  'linearToSRGB': (
    canonicalFile: _color,
    canonicalCount: 467,
    variants: [
      // Same transfer function using value/high/low variable names.
      (
        'renamed-locals',
        12,
        'd91650796dc8cc70dd1d63c43a8daaea125100240be8f9e54e8c3e181900a5ff',
      ),
      // Inlines both branches and keeps the cutoff in a local named c.
      (
        'inline-branches',
        10,
        'a73a4a32e07778cc0ee2de37d8707a98f6f3f2de502e6f53fa044335ea4f4a00',
      ),
      // Inlines only the low branch and keeps the cutoff in cut.
      (
        'inline-low',
        4,
        'c78c48e502e45bfd857d625c6928017b74e8cda85967d834c11192b8824d481c',
      ),
      // Inlines both branches and the cutoff in the mix call.
      (
        'inline-mix',
        1,
        '7c77c3eeee60991e08ba7c3a7f07e9c95f289214075b9e69ac09ff03da2f5815',
      ),
    ],
  ),
  'iqPalette': (
    canonicalFile: _color,
    canonicalCount: 174,
    variants: [
      // Uses more digits of tau in the cosine phase.
      (
        'precise-tau',
        6,
        'b28484b3d74663a423e5cc42ef93e0b9d0742c42ac15e966e4657b32f28a5dd3',
      ),
    ],
  ),
  'cmul': (canonicalFile: _complex, canonicalCount: 212, variants: []),
  'getPaletteColor': (
    canonicalFile: _color,
    canonicalCount: 129,
    variants: [
      // Keeps the alternate procedural coefficients and scheme 1 phases.
      (
        'alternate-procedural',
        15,
        '2bd58b79008993af978df633d4399fb962cc79c2a50584b4faa2d374da803b04',
      ),
      // Uses s/fs for the scheme and inlines the grayscale cosine.
      (
        'inline-grayscale',
        7,
        'd04a99e99a44163eccad1aace093b02e772d1fec333f3bc2f6b6a109b8c183f1',
      ),
      // Uses a dark-to-light ramp and fixed procedural coefficients.
      (
        'cellular-ramp',
        5,
        '71e1e5c2ae69949647f812f6e9225019a6fd4b288100e2bec974e4a1aa9d790a',
      ),
      // Keeps Arnoux–Rauzy’s tuned presets and linear grayscale ramp.
      (
        'arnoux-rauzy',
        1,
        '4f4df211594e4f5a7087560e4aa23aec280da68b9d401984eea14b146d56ada0',
      ),
      // Uses alternate procedural coefficients without clamping the result.
      (
        'lyapunov-unclamped',
        1,
        'df29798496cc87f8d64c6bfc405426ed0538a70e1c1e57d9837d21fee17b6fc9',
      ),
    ],
  ),
};

void main() {
  group('shader helper copy counts', () {
    late Map<String, String> sources;
    setUpAll(() {
      final files = Directory('shaders')
          .listSync(recursive: true, followLinks: false)
          .whereType<File>()
          .where((file) =>
              file.path.endsWith('.frag') || file.path.endsWith('.glsl'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      sources = {
        for (final file in files)
          file.path.replaceAll(r'\', '/'): file.readAsStringSync(),
      };
    });

    for (final MapEntry(key: helper, value: spec) in _helpers.entries) {
      test(helper, () {
        final canonical = _canonicalBody(spec.canonicalFile, helper);
        final expected = {
          'canonical': spec.canonicalCount,
          for (final (name, count, _) in spec.variants) name: count,
        };
        final actual = {for (final name in expected.keys) name: 0};
        for (final MapEntry(key: path, value: source) in sources.entries) {
          if (path == _color || path == _complex) continue;
          for (final name in _checkedCopies(
              path, source, helper, canonical, spec.variants)) {
            actual.update(name, (count) => count + 1);
          }
        }
        expect(
          actual.values.reduce((a, b) => a + b),
          expected.values.reduce((a, b) => a + b),
          reason: '$helper total definitions by body: $actual; '
              'expected $expected. Check the shader copies before updating counts.',
        );
        expect(actual, expected, reason: '$helper copy counts by body');
      });
    }
  });

  test('helper extraction ignores prototypes, comments and spacing', () {
    const source = '''
vec2 cmul(vec2 a, vec2 b);
// vec2 cmul(vec2 a, vec2 b) { return vec2(0.0); }
vec2 cmul(vec2 a,vec2 b) {
  if (true) { return a; } // }
  /* } */ return b;
}
vec2 cmul(vec2 a, vec2 b) { return a; }
''';
    expect(_bodies('example.glsl', source, 'cmul').map((body) => body.text), [
      'if(true){returna;}returnb;',
      'returna;',
    ]);
  });

  test('a one-character cmul edit reports the shader path', () {
    const path =
        'shaders/3d_and_hypercomplex/hypercomplex_escape_time/bicomplex_gpu.frag';
    final source = File(path).readAsStringSync();
    final canonical = _canonicalBody(_complex, 'cmul');
    final body = _bodies(path, source, 'cmul').single;
    expect(body.text, canonical, reason: path);
    expect(body.text, isNotEmpty, reason: path);
    final offset = body.firstCodeOffset;
    final changed = source.replaceRange(
        offset, offset + 1, source[offset] == 'X' ? 'Y' : 'X');

    expect(
      () => _checkedCopies(path, changed, 'cmul', canonical, []).toList(),
      throwsA(isA<TestFailure>().having(
        (error) => error.message,
        'message',
        startsWith('$path: cmul body mismatch'),
      )),
    );
  });
}

String _canonicalBody(String path, String helper) {
  final bodies = _bodies(path, File(path).readAsStringSync(), helper).toList();
  expect(bodies, hasLength(1),
      reason: '$path must define $helper exactly once');
  return bodies.single.text;
}

Iterable<String> _checkedCopies(String path, String source, String helper,
    String canonical, List<_Variant> variants) sync* {
  for (final body in _bodies(path, source, helper).map((body) => body.text)) {
    if (body == canonical) {
      yield 'canonical';
      continue;
    }
    final hash = sha256.convert(utf8.encode(body)).toString();
    final variant = variants.where((variant) => variant.$3 == hash).firstOrNull;
    if (variant == null) {
      fail('$path: $helper body mismatch (SHA-256: $hash). '
          'Use the canonical body or document an intentional variant in the table.');
    }
    yield variant.$1;
  }
}

final _comments = RegExp(r'//[^\r\n]*|/\*[\s\S]*?\*/');
final _braces = RegExp(r'[{}]');
final _whitespace = RegExp(r'\s+');

Iterable<({String text, int firstCodeOffset})> _bodies(
    String path, String source, String helper) sync* {
  // Keep offsets into the original source for the one-character drift test.
  final code = source.replaceAllMapped(
      _comments, (match) => ' ' * (match.end - match.start));
  // Require an opening brace after the signature, not a prototype's semicolon.
  final definition = RegExp(r'\b\w+\s+' '$helper' r'\s*\([^(){};]*\)\s*\{');
  for (final match in definition.allMatches(code)) {
    var depth = 1;
    for (final brace in _braces.allMatches(code, match.end)) {
      depth += code[brace.start] == '{' ? 1 : -1;
      if (depth == 0) {
        final body = code.substring(match.end, brace.start).trimLeft();
        yield (
          text: body.replaceAll(_whitespace, ''),
          firstCodeOffset: brace.start - body.length,
        );
        break;
      }
    }
    if (depth != 0) fail('$path: unclosed $helper body');
  }
}
