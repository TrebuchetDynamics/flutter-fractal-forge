/// Comparisons for the nominal width of each zoom decade, starting at one metre.
enum ZoomScaleComparison {
  metre(1),
  tenCentimetres(10),
  centimetre(100),
  millimetre(1000),
  hair(1e4),
  redBloodCell(1e5),
  bacterium(1e6),
  influenzaVirus(1e7),
  antibody(1e8),
  glucoseMolecule(1e9),
  hydrogenAtom(1e10),
  tenthOfAtom(1e11),
  hundredthOfAtom(1e12);

  const ZoomScaleComparison(this._minimumZoom);

  final double _minimumZoom;

  /// The nominal width represented by this decade, not an exact object size.
  double get widthInMetres => 1 / _minimumZoom;
}

/// Describes [zoom] relative to the opening 2D view (1×).
///
/// Compares against exact powers of ten so rounding around `log10` boundaries
/// cannot give the wrong decade. Only zoom decades with comparisons are shown.
({int exponent, ZoomScaleComparison comparison})? zoomScaleReadout(
    double zoom) {
  if (!zoom.isFinite || zoom < 1 || zoom >= 1e13) return null;
  for (final comparison in ZoomScaleComparison.values.reversed) {
    if (zoom >= comparison._minimumZoom) {
      return (exponent: comparison.index, comparison: comparison);
    }
  }
  return null;
}
