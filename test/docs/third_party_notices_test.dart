import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards THIRD_PARTY_NOTICES.md. The rule is in
/// docs/engineering/third-party-content.md.
const _uses = {'verbatim', 'adapted', 'technique', 'inspiration', 'reference'};

/// Marks that mean "this file holds material from someone else".
final _marks = [
  RegExp(r'Third-party:'),
  RegExp(r'shadertoy\.com/view/'),
  RegExp(r'SPDX-License-Identifier'),
  // A copyright line of another holder.
  RegExp(r'Copyright (?!.*Trebuchet Dynamics)'),
];

const _scanRoots = ['shaders', 'lib', 'web', 'assets'];
const _textExtensions = {
  '.frag', '.glsl', '.dart', '.html', '.js', '.css', '.json', '.md', '.txt', //
};

List<List<String>> _rows() {
  final text = File('THIRD_PARTY_NOTICES.md').readAsStringSync();
  final start = text.indexOf('<!-- registry:start -->');
  final end = text.indexOf('<!-- registry:end -->');
  expect(start, greaterThanOrEqualTo(0), reason: 'registry:start marker');
  expect(end, greaterThan(start), reason: 'registry:end marker');
  final lines = text
      .substring(start, end)
      .split('\n')
      .where((line) => line.startsWith('|'))
      .skip(2); // header and separator
  return [
    for (final line in lines)
      line
          .substring(1, line.lastIndexOf('|'))
          .split(' | ')
          .map((cell) => cell.trim())
          .toList(),
  ];
}

void main() {
  test('every registry row is complete and its files exist', () {
    final rows = _rows();
    expect(rows, isNotEmpty);
    final ids = <String>{};
    for (final row in rows) {
      expect(row, hasLength(7), reason: 'seven fields: $row');
      final [id, files, work, author, source, licence, use] = row;
      expect(RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$').hasMatch(id), isTrue,
          reason: 'id "$id" is lower case with hyphens');
      expect(ids.add(id), isTrue, reason: 'id "$id" is used one time');
      for (final field in [work, author, source, licence]) {
        expect(field, isNotEmpty, reason: 'row $id has no empty field');
      }
      expect(_uses, contains(use), reason: 'row $id: use "$use"');
      for (final path in files.split('<br>')) {
        expect(File(path.trim()).existsSync(), isTrue,
            reason: 'row $id lists $path, which does not exist');
      }
    }
  });

  test('every marked file is listed in the registry', () {
    final listed = {
      for (final row in _rows())
        for (final path in row[1].split('<br>')) path.trim(),
    };
    final unlisted = <String>[];
    for (final root in _scanRoots) {
      final directory = Directory(root);
      if (!directory.existsSync()) continue;
      for (final entity in directory.listSync(recursive: true)) {
        if (entity is! File) continue;
        final path = entity.path;
        // Generated localization sources carry no third-party material.
        if (path.startsWith('lib/l10n/')) continue;
        final dot = path.lastIndexOf('.');
        if (dot < 0 || !_textExtensions.contains(path.substring(dot))) {
          continue;
        }
        final String text;
        try {
          text = entity.readAsStringSync();
        } on FileSystemException {
          continue; // not UTF-8 text
        }
        if (_marks.any((mark) => mark.hasMatch(text)) &&
            !listed.contains(path)) {
          unlisted.add(path);
        }
      }
    }
    expect(unlisted, isEmpty,
        reason: 'These files carry a third-party mark. Add a row to '
            'THIRD_PARTY_NOTICES.md, as docs/engineering/'
            'third-party-content.md says.');
  });
}
