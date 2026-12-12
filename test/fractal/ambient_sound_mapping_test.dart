import 'package:flutter_fractals/core/controllers/input/fractal_view_input_bounds.dart';
import 'package:flutter_fractals/core/services/platform/ambient_sound_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('root and cutoff fall with depth, spanning an octave from opening', () {
    const opening = 2.0;
    final shallow = ambientTone(zoom: opening, openingZoom: opening);
    final medium = ambientTone(zoom: 1000, openingZoom: opening);
    final deep = ambientTone(
      zoom: FractalViewInputBounds.maxZoom,
      openingZoom: opening,
    );
    expect(shallow.rootHz, closeTo(110, 0.01));
    expect(deep.rootHz, closeTo(shallow.rootHz / 2, 0.01));
    expect(medium.rootHz, inExclusiveRange(deep.rootHz, shallow.rootHz));
    expect(medium.cutoffHz, inExclusiveRange(deep.cutoffHz, shallow.cutoffHz));
    expect(ambientTone(zoom: 0.5, openingZoom: opening), shallow);
  });

  test('no zoom, invalid zoom and invalid opening use the same fixed tone', () {
    final fixed = ambientTone(zoom: null, openingZoom: 1);
    for (final zoom in [double.nan, double.infinity, -double.infinity, 0.0]) {
      expect(ambientTone(zoom: zoom, openingZoom: 1), fixed);
    }
    expect(ambientTone(zoom: 10, openingZoom: double.nan), fixed);
  });
}
