import 'package:flutter_fractals/core/models/deep_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const x = '-0.7436438870371587047265723402';
  const y = '0.1318259042053924938249253';

  test('prints the shortest round trip without losing the input decimals', () {
    final point = DeepPoint.parse(x, y, bits: 200);
    final (cx, cy) = point.toDecimalStrings();
    expect(cx, '-7436438870371587047265723402e-28');
    expect(cy, '1318259042053924938249253e-25');
    final parsed = DeepPoint.parse(cx, cy, bits: 200);
    expect(parsed, point);
    expect(parsed.hashCode, point.hashCode);
  });

  test('canonical decimal is shortest, not the full dyadic expansion', () {
    final point = DeepPoint.fromDouble(0.25, -1.25, 3);
    expect(point.toDecimalStrings(), ('2e-1', '-12e-1'));
    final (cx, cy) = point.toDecimalStrings();
    expect(DeepPoint.parse(cx, cy, bits: 3), point);
    expect(DeepPoint.parse('1000.00', '-0', bits: 64).toDecimalStrings(), (
      '1e3',
      '0e0',
    ));
    expect(DeepPoint.parse('-1.25e-3', '+.5', bits: 64).toDouble(), (
      -0.00125,
      0.5,
    ));
  });

  test('saved decimals can round-trip to the binary64 centre too', () {
    final point = DeepPoint.fromDouble(0.125, -1.25, 3);
    final (x, y) = point.toDecimalStrings(preserveDouble: true);
    expect((x, y), ('125e-3', '-125e-2'));
    expect(DeepPoint.parse(x, y, bits: point.bits), point);
    expect((double.parse(x), double.parse(y)), point.toDouble());
  });

  test('adds the binary64 offsets exactly, without passing through double', () {
    final point = DeepPoint.parse(x, y, bits: 200);
    final moved = point.translate(1e-30, -2e-31);
    // Independently computed by scaling the rounded decimal fractions and
    // adding the exact binary64 fractions at the same scale.
    expect(moved.bits, 200);
    expect(
      moved.mx,
      BigInt.parse(
        '-1194989653460645299499741176315036098152480196585213674297394',
      ),
    );
    expect(
      moved.my,
      BigInt.parse(
        '211836060686486415533030441354365199885613626708595982770039',
      ),
    );
    expect(moved.toDouble(), point.toDouble());
    expect(moved, isNot(point));
  });

  test(
    'imports binary64 exactly, widening when the requested grid cannot fit',
    () {
      final point = DeepPoint.fromDouble(0.1, -0.5, 4);
      expect(point.bits, 55);
      expect(point.mx, BigInt.parse('3602879701896397'));
      expect(point.my, -(BigInt.one << 54));
      expect(point.toDouble(), (0.1, -0.5));

      final shifted = DeepPoint.fromDouble(
        1,
        -1,
        64,
      ).translate(double.minPositive, -double.minPositive);
      expect(shifted.bits, 1074);
      expect(shifted.mx, (BigInt.one << 1074) + BigInt.one);
      expect(shifted.my, -shifted.mx);
      expect(shifted.toDouble(), (1.0, -1.0));
      final (cx, cy) = shifted.toDecimalStrings();
      expect(DeepPoint.parse(cx, cy, bits: shifted.bits), shifted);
    },
  );

  test('parsing and narrowing round signed ties to even', () {
    final point = DeepPoint.parse('0.375', '-0.625', bits: 3);
    expect(point.mx, BigInt.from(3));
    expect(point.my, BigInt.from(-5));
    final widened = point.withBits(200);
    expect(widened.mx, BigInt.from(3) << 197);
    expect(widened.my, BigInt.from(-5) << 197);
    expect(widened.withBits(3), point);

    final narrowed = widened.withBits(2);
    expect(narrowed.mx, BigInt.two);
    expect(narrowed.my, -BigInt.two);
    expect(DeepPoint.parse('0.375', '-0.625', bits: 2), narrowed);
    expect(DeepPoint.parse('0.8749', '-0.8751', bits: 2).toDouble(), (
      0.75,
      -1.0,
    ));
  });

  test('rounds to nearest binary64 across normal and subnormal boundaries', () {
    const tie = '1.00000000000000011102230246251565404236316680908203125';
    expect(DeepPoint.parse(tie, '-${tie}1', bits: 200).toDouble(), (
      1.0,
      -1.0000000000000002,
    ));
    final (tiny, negativeZero) = DeepPoint.parse(
      '3e-324',
      '-2e-324',
      bits: 1150,
    ).toDouble();
    expect(tiny, double.minPositive);
    expect(negativeZero, 0.0);
    expect(negativeZero.isNegative, isTrue);
    expect(
      DeepPoint.fromDouble(
        double.maxFinite,
        double.minPositive,
        1200,
      ).toDouble(),
      (double.maxFinite, double.minPositive),
    );
    expect(DeepPoint.parse('2e308', '-2e308', bits: 0).toDouble(), (
      double.infinity,
      double.negativeInfinity,
    ));
  });

  test('rejects invalid decimals and accepts up to 400 significant digits', () {
    for (final invalid in [
      '',
      'NaN',
      'Infinity',
      '-Infinity',
      '.',
      '1e',
      '1.0.0',
      '1,25',
      ' 1',
      '1\n',
      '1_000',
      '0.${'7' * 401}',
    ]) {
      expect(
        () => DeepPoint.parse(invalid, '1', bits: 200),
        throwsFormatException,
        reason: invalid,
      );
      expect(
        () => DeepPoint.parse('1', invalid, bits: 200),
        throwsFormatException,
        reason: invalid,
      );
    }
    final significant = '7' * 400;
    final point = DeepPoint.parse(
      '0.${significant}00',
      '1e-999999999999999999999',
      bits: 1400,
    );
    expect(point.toDecimalStrings(), ('${significant}e-400', '0e0'));
    expect(() => DeepPoint.fromDouble(double.nan, 0, 64), throwsArgumentError);
    expect(() => point.translate(0, double.infinity), throwsArgumentError);
  });

  for (final (origin, leadingExponent, canonicalDigits, digitLimit) in [
    (1.0, 0, 423, 425),
    (double.maxFinite, 308, 731, 733),
  ]) {
    test('1400-bit canonical round trip and digit limit at $origin', () {
      const bits = 1400;
      final point = DeepPoint.fromDouble(
        origin,
        0,
        bits,
      ).translate(double.minPositive, 0);
      final (cx, cy) = point.toDecimalStrings();
      expect(cx.split('e').first.length, canonicalDigits);
      expect(DeepPoint.parse(cx, cy, bits: bits), point);

      // Equivalent plain and canonical coefficients with the same leading
      // exponent must have the same limit, regardless of decimal placement.
      String plain(int digits) =>
          '000${'7' * (leadingExponent + 1)}.${'7' * (digits - leadingExponent - 1)}';
      String scientific(int digits) =>
          '${'7' * digits}e${leadingExponent - digits + 1}';
      expect(
        DeepPoint.parse(plain(digitLimit), '0', bits: bits),
        DeepPoint.parse(scientific(digitLimit), '0', bits: bits),
      );
      for (final input in [plain(digitLimit + 1), scientific(digitLimit + 1)]) {
        expect(
          () => DeepPoint.parse('0', input, bits: bits),
          throwsFormatException,
        );
      }
    });
  }

  test('a negative leading exponent adds no integer digits to the limit', () {
    const bits = 1400;
    const limit = 424;
    final coefficient = '0.00${'7' * limit}';
    expect(
      DeepPoint.parse(coefficient, '0', bits: bits).mx,
      greaterThan(BigInt.zero),
    );
    expect(
      () => DeepPoint.parse('${coefficient}7', '0', bits: bits),
      throwsFormatException,
    );
  });

  test(
    'bounds precision and magnitude without breaking decimal round trips',
    () {
      const maxBits = 16384;
      final finest = DeepPoint.fromDouble(
        1,
        0,
        maxBits,
      ).translate(double.minPositive, 0);
      final (fx, fy) = finest.toDecimalStrings();
      expect(DeepPoint.parse(fx, fy, bits: maxBits), finest);
      expect(() => finest.withBits(maxBits + 1), throwsRangeError);
      expect(
        () => DeepPoint.parse('0', '0', bits: maxBits + 1),
        throwsRangeError,
      );

      final lastInteger = '9' * 4096;
      final edge = DeepPoint.parse('$lastInteger.75', '-$lastInteger', bits: 2);
      final (cx, cy) = edge.toDecimalStrings();
      expect(DeepPoint.parse(cx, cy, bits: 2), edge);
      final limit = DeepPoint.parse('1e4096', '-1e4096', bits: 0);
      expect(limit.toDecimalStrings(), ('1e4096', '-1e4096'));
      expect(edge.withBits(0), limit.translate(0, 1));
      expect(() => limit.translate(0, -1), throwsRangeError);
      for (final input in [
        '1e4097',
        '2e4096',
        '1e9223372036854775807',
        '1e${'9' * 100}',
      ]) {
        expect(
          () => DeepPoint.parse(input, '0', bits: 64),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'zoom precision keeps 64 guard bits above the exact binary exponent',
    () {
      expect(DeepPoint.bitsForZoom(0.125), 64);
      expect(DeepPoint.bitsForZoom(1), 64);
      expect(DeepPoint.bitsForZoom(2), 65);
      expect(DeepPoint.bitsForZoom(3), 66);
      expect(DeepPoint.bitsForZoom(4503599627370496.0), 116);
      expect(DeepPoint.bitsForZoom(4503599627370497.0), 117);
      expect(DeepPoint.bitsForZoom(double.maxFinite), 1088);
    },
  );
}
