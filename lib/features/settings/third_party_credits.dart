import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

bool _registered = false;

/// Appends the bundled attribution notices to Flutter's package licences.
Future<void> registerThirdPartyCredits() async {
  if (_registered) return;

  const asset = 'THIRD_PARTY_NOTICES.md';
  // Do not cache a failed asset load, so the About action can be retried.
  final notices = await rootBundle.loadString(asset, cache: false);
  if (_registered) return; // Another tap may have completed the load first.

  const startMarker = '<!-- registry:start -->';
  const endMarker = '<!-- registry:end -->';
  final start = notices.indexOf(startMarker);
  final end = notices.indexOf(endMarker);
  if (start < 0 || end <= start) {
    throw const FormatException(
        'Missing or unordered notices registry markers');
  }

  final rows = notices
      .substring(start + startMarker.length, end)
      .split('\n')
      .where((line) => line.startsWith('|'))
      .skip(2); // Header and separator.
  final entries = <LicenseEntry>[];
  for (final row in rows) {
    final fields = row
        .substring(1, row.lastIndexOf('|'))
        .split(' | ')
        .map((cell) => cell.trim())
        .toList();
    if (fields
        case [
          _,
          _,
          final work,
          final author,
          final source,
          final licence,
          final use
        ]) {
      entries.add(LicenseEntryWithLineBreaks(
        [work],
        'Author: $author. Source: $source. Licence: $licence. Use: $use.',
      ));
    } else {
      throw FormatException('Invalid notices registry row', row);
    }
  }
  if (entries.isEmpty) throw const FormatException('Empty notices registry');

  LicenseRegistry.addLicense(() => Stream.fromIterable(entries));
  _registered = true;
}
