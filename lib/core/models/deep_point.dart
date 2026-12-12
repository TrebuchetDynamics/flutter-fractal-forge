import 'dart:math' as math;
import 'dart:typed_data';

/// An immutable complex coordinate on the binary grid `2^-bits`.
///
/// Supports 0 to 16384 fractional bits and component magnitudes up to `1e4096`.
final class DeepPoint {
  static const _maxBits = 16384;
  static const _maxDecimalExponent = 4096;

  /// The real numerator, in units of `2^-bits`.
  final BigInt mx;

  /// The imaginary numerator, in units of `2^-bits`.
  final BigInt my;

  /// The number of fractional binary bits, also part of the value's identity.
  final int bits;

  const DeepPoint._(this.mx, this.my, this.bits);

  /// Imports finite binary64 coordinates exactly, using at least [bits] bits.
  /// Widens the grid if either coordinate needs more fractional bits.
  factory DeepPoint.fromDouble(double x, double y, int bits) {
    RangeError.checkValueInInterval(bits, 0, _maxBits, 'bits');
    final (mx, bx) = _dyadic(x);
    final (my, by) = _dyadic(y);
    final scale = math.max(bits, math.max(bx, by));
    return DeepPoint._(mx << (scale - bx), my << (scale - by), scale);
  }

  /// Parses finite decimal text and rounds to [bits] fractional bits, ties to
  /// even. Throws [FormatException] for malformed or out-of-range coordinates
  /// or more than `max(400, ceil(bits × log10(2)) + 2 + max(0, e + 1))`
  /// significant digits after removing leading and trailing zeros. Here `e`
  /// is the power of ten of the leading nonzero digit.
  factory DeepPoint.parse(String x, String y, {required int bits}) {
    RangeError.checkValueInInterval(bits, 0, _maxBits, 'bits');
    return DeepPoint._(_parse(x, bits), _parse(y, bits), bits);
  }

  /// Formats the coordinates as `[-]<digits>e<exp>` (zero is `0e0`).
  /// Uses the shortest significands that round back to this grid, choosing the
  /// nearest decimal when several fit. With [preserveDouble], also require the
  /// decimals to round to the same binary64 values as [toDouble]. Use this for
  /// saved views read without the original binary grid size.
  (String, String) toDecimalStrings({bool preserveDouble = false}) => (
    _decimal(mx, preserveDouble: preserveDouble),
    _decimal(my, preserveDouble: preserveDouble),
  );

  /// Adds finite binary64 offsets exactly, widening the grid if necessary.
  /// Throws [RangeError] if the result is outside the coordinate range.
  DeepPoint translate(double dx, double dy) {
    final offset = DeepPoint.fromDouble(dx, dy, bits);
    final shift = offset.bits - bits;
    final x = (mx << shift) + offset.mx;
    final y = (my << shift) + offset.my;
    if (!_fits(x, offset.bits) || !_fits(y, offset.bits)) {
      throw RangeError('Coordinate magnitude exceeds 1e$_maxDecimalExponent');
    }
    return DeepPoint._(x, y, offset.bits);
  }

  /// Returns the nearest binary64 coordinates, rounding ties to even.
  (double, double) toDouble() => (_double(mx), _double(my));

  /// Rescales to [bits] fractional bits, exactly when widening and with
  /// half-to-even rounding when narrowing.
  DeepPoint withBits(int bits) {
    RangeError.checkValueInInterval(bits, 0, _maxBits, 'bits');
    if (bits == this.bits) return this;
    final shift = bits - this.bits;
    if (shift > 0) return DeepPoint._(mx << shift, my << shift, bits);
    final divisor = BigInt.one << -shift;
    return DeepPoint._(_round(mx, divisor), _round(my, divisor), bits);
  }

  /// Returns `max(64, ceil(log2(zoom)) + 64)` for finite positive [zoom].
  static int bitsForZoom(double zoom) {
    if (zoom <= 0) throw ArgumentError.value(zoom, 'zoom', 'Must be positive');
    final (m, scale) = _dyadic(zoom);
    // Compute the ceiling exactly, even just above a power of two.
    final isPowerOfTwo = (m & (m - BigInt.one)) == BigInt.zero;
    return math.max(64, m.bitLength - scale - (isPowerOfTwo ? 1 : 0) + 64);
  }

  static final _ten = BigInt.from(10);
  static final _coordinateLimit = _ten.pow(_maxDecimalExponent);

  static int _decimalPlaces(int bits) => (bits * math.ln2 / math.ln10).ceil();

  static bool _fits(BigInt m, int bits) {
    final magnitude = m.abs();
    return magnitude.bitLength < _coordinateLimit.bitLength + bits ||
        magnitude <= (_coordinateLimit << bits);
  }

  static final _number = RegExp(
    r'^([+-]?)([0-9]*)(?:\.([0-9]*))?(?:[eE]([+-]?[0-9]+))?$',
  );

  static BigInt _parse(String input, int bits) {
    final match = _number.firstMatch(input);
    if (match == null || match.end != input.length) {
      throw FormatException('Invalid decimal coordinate', input);
    }
    final fraction = match[3] ?? '';
    final digits = '${match[2]}$fraction';
    if (digits.isEmpty) {
      throw FormatException('Invalid decimal coordinate', input);
    }
    var first = 0;
    while (first < digits.length && digits.codeUnitAt(first) == 0x30) {
      first++;
    }
    if (first == digits.length) return BigInt.zero;
    var end = digits.length;
    while (digits.codeUnitAt(end - 1) == 0x30) {
      end--;
    }
    final length = end - first;

    final exponentText = match[4] ?? '0';
    final explicitExponent = int.tryParse(exponentText);
    final offset = digits.length - fraction.length - first - 1;
    if (explicitExponent == null
        ? !exponentText.startsWith('-')
        : explicitExponent > _maxDecimalExponent - offset) {
      throw FormatException('Decimal exponent is out of range', input);
    }
    // Clamp exponents too negative to reach half a grid step, without doing
    // unbounded exponent arithmetic. Still check the coefficient digit limit.
    final minExponent = -bits - 2;
    final minExplicit = minExponent - offset;
    final leadingExponent =
        math.max(explicitExponent ?? minExplicit, minExplicit) + offset;
    final digitLimit = math.max(
      400,
      _decimalPlaces(bits) + 2 + math.max(0, leadingExponent + 1),
    );
    if (length > digitLimit) {
      throw FormatException('More than $digitLimit significant digits', input);
    }
    if (leadingExponent == minExponent) return BigInt.zero;

    final exp = leadingExponent - length + 1;
    final numerator = BigInt.parse(digits.substring(first, end)) << bits;
    final magnitude = exp < 0
        ? _round(numerator, _ten.pow(-exp))
        : numerator * _ten.pow(exp);
    if (!_fits(magnitude, bits)) {
      throw FormatException('Rounded coordinate is out of range', input);
    }
    return match[1] == '-' ? -magnitude : magnitude;
  }

  static BigInt _round(BigInt numerator, BigInt divisor) {
    final magnitude = numerator.abs();
    final quotient = magnitude ~/ divisor;
    final twiceRemainder = (magnitude - quotient * divisor) << 1;
    final rounded =
        twiceRemainder > divisor ||
            (twiceRemainder == divisor && quotient.isOdd)
        ? quotient + BigInt.one
        : quotient;
    return numerator.isNegative ? -rounded : rounded;
  }

  static (BigInt, int) _dyadic(double value) {
    if (!value.isFinite) {
      throw ArgumentError.value(value, 'value', 'Must be finite');
    }
    if (value == 0) return (BigInt.zero, 0);
    final data = ByteData(8)..setFloat64(0, value);
    final high = data.getUint32(0);
    final exponent = (high >> 20) & 0x7ff;
    var m =
        (BigInt.from(high & 0xfffff) << 32) | BigInt.from(data.getUint32(4));
    if (exponent != 0) m |= BigInt.one << 52;
    final power = math.max(1, exponent) - 1075;
    final trailing = (m & -m).bitLength - 1;
    final scale = math.max(0, -power - trailing);
    final shift = power + scale;
    m = shift < 0 ? m >> -shift : m << shift;
    return (value.isNegative ? -m : m, scale);
  }

  double _double(BigInt m) {
    if (m == BigInt.zero) return 0.0;
    final magnitude = m.abs();
    final exponent = magnitude.bitLength - 1 - bits;
    if (exponent > 1023) {
      return m.isNegative ? double.negativeInfinity : double.infinity;
    }
    // Round once on the destination grid, before converting to double. In
    // particular, subnormals always have a spacing of 2^-1074.
    final power = math.max(-1074, exponent - 52);
    final shift = bits + power;
    final rounded = shift > 0
        ? _round(magnitude, BigInt.one << shift)
        : magnitude << -shift;
    final value = rounded.toDouble() * math.pow(2.0, power);
    return m.isNegative ? -value : value;
  }

  String _decimal(BigInt m, {required bool preserveDouble}) {
    if (m == BigInt.zero) return '0e0';
    final magnitude = m.abs();
    final divisor = BigInt.one << bits;
    BigInt nearest(int exp) => exp < 0
        ? _round(magnitude * _ten.pow(-exp), divisor)
        : _round(magnitude, divisor * _ten.pow(exp));
    bool fits(BigInt decimal, int exp) =>
        magnitude ==
        (exp < 0
            ? _round(decimal << bits, _ten.pow(-exp))
            : (decimal * _ten.pow(exp)) << bits);

    final target = preserveDouble ? _double(magnitude) : null;
    BigInt? candidate(int exp) {
      final decimal = nearest(exp);
      if (!fits(decimal, exp)) return null;
      if (target == null) return decimal;
      final parsed = double.parse('${decimal}e$exp');
      if (parsed == target) return decimal;
      // At a binary64 midpoint the closest decimal can be on the wrong side.
      // Only the adjacent decimal toward the target could fit both cells.
      final neighbor = parsed < target
          ? decimal + BigInt.one
          : decimal - BigInt.one;
      return fits(neighbor, exp) && double.parse('${neighbor}e$exp') == target
          ? neighbor
          : null;
    }

    // Find the coarsest decimal grid intersecting the rounding cell(s).
    // These grids are nested; start fine enough that a fitting decimal exists.
    var fine = -_decimalPlaces(bits);
    if (preserveDouble) {
      // Use a step less than half the smaller binary spacing. At normal
      // powers of two the smaller adjacent spacing is 2^(exponent - 53).
      final doubleBits = math.min(1074, bits + 54 - magnitude.bitLength);
      fine = math.min(fine, -_decimalPlaces(doubleBits)) - 1;
    }
    var coarse = magnitude.toString().length;
    while (coarse - fine > 1) {
      final exp = fine + (coarse - fine) ~/ 2;
      if (candidate(exp) != null) {
        fine = exp;
      } else {
        coarse = exp;
      }
    }
    return '${m.isNegative ? '-' : ''}${candidate(fine)!}e$fine';
  }

  @override
  bool operator ==(Object other) =>
      other is DeepPoint &&
      bits == other.bits &&
      mx == other.mx &&
      my == other.my;

  @override
  int get hashCode => Object.hash(mx, my, bits);

  @override
  String toString() {
    final (x, y) = toDecimalStrings();
    return 'DeepPoint($x, $y, bits: $bits)';
  }
}
