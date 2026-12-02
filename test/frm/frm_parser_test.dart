import 'package:flutter_fractals/features/formulas/frm/complex.dart';
import 'package:flutter_fractals/features/formulas/frm/frm_ast.dart';
import 'package:flutter_fractals/features/formulas/frm/frm_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FrmParser (subset)', () {
    test('parses multiple formulas with init/iter sections', () {
      const src = r'''
; comment
Mandelbrot {
  z = (0,0)
  c = pixel
:
  z = z*z + c
}

Julia {
  z = pixel
  c = (0.285, 0.01)
:
  z = z*z + c
}
''';

      final file = FrmParser(src).parseFile();
      expect(
          file.formulas.map((f) => f.name).toList(), ['Mandelbrot', 'Julia']);
      expect(file.formulas[0].init.length, 2);
      expect(file.formulas[0].iter.length, 1);
    });

    test('rejects adjacent assignments without a newline separator', () {
      const src = r'''
Test {
  z = (0,0) c = pixel
:
  z = z*z + c
}
''';

      expect(
        () => FrmParser(src).parseFile(),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Expected newline after statement',
          ),
        ),
      );
    });

    test('reports unterminated body when EOF appears before section separator',
        () {
      const src = r'''
Test {
  z = (0,0)
''';

      expect(
        () => FrmParser(src).parseFile(),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Unterminated formula body',
          ),
        ),
      );
    });

    test('rejects complex-valued components inside complex literals', () {
      const src = r'''
Test {
  z = ((1,2), 3)
:
  z = z
}
''';

      _expectInitThrows(
        src,
        contains('Complex literal components must evaluate to real scalars'),
      );
    });

    test('rejects complex division by zero before leaking non-finite state',
        () {
      const src = r'''
Test {
  z = (1,0) / (0,0)
:
  z = z
}
''';

      final ctx = _expectInitThrows(
        src,
        contains('Complex divisor must be finite and non-zero'),
      );
      expect(ctx.vars, isNot(contains('z')));
    });

    test('rejects arithmetic overflow before leaking non-finite state', () {
      const src = r'''
Test {
  z = (1e308,0) * (1e308,0)
:
  z = z
}
''';

      final ctx = _expectInitThrows(
        src,
        contains('Complex arithmetic result must be finite'),
      );
      expect(ctx.vars, isNot(contains('z')));
    });

    test('rejects non-finite numeric literals before evaluation', () {
      const src = r'''
Test {
  z = 1e999
:
  z = z
}
''';

      expect(
        () => FrmParser(src).parseFile(),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Numeric literal must be finite',
          ),
        ),
      );
    });

    test('evaluates a simple iter statement', () {
      const src = r'''
Test {
  z = (0,0)
  c = (1,0)
:
  z = z*z + c
}
''';

      final formula = FrmParser(src).parseFile().formulas.single;
      final ctx = FrmEvalContext(vars: {
        'z': const Complex(0, 0),
        'c': const Complex(1, 0),
        'pixel': const Complex(0, 0),
      });

      for (final s in formula.init) {
        s.run(ctx);
      }
      // z=(0,0), c=(1,0)
      expect(ctx.vars['z']!.re, 0);
      expect(ctx.vars['c']!.re, 1);

      for (final s in formula.iter) {
        s.run(ctx);
      }
      // z = 0*0 + 1
      expect(ctx.vars['z']!.re, closeTo(1, 1e-12));
      expect(ctx.vars['z']!.im, closeTo(0, 1e-12));
    });

    test('returns immutable parse result lists', () {
      const src = r'''
Test {
  z = (0,0)
:
  z = z*z
}
''';

      final file = FrmParser(src).parseFile();
      final formula = file.formulas.single;

      expect(
        () => file.formulas.add(
          FrmFormula(name: 'Other', init: const [], iter: const []),
        ),
        throwsUnsupportedError,
      );
      expect(
        () => formula.init.add(const FrmAssign('c', FrmVar('pixel'))),
        throwsUnsupportedError,
      );
      expect(
        () => formula.iter.clear(),
        throwsUnsupportedError,
      );
    });

    test('rejects pathologically deep expression nesting without crashing', () {
      String body(String expr) => 'Deep {\n  z = $expr\n:\n  z = z\n}\n';

      // Deeply nested parens would overflow the stack without the depth guard;
      // the parser must reject them with a FormatException instead.
      final deepParens = body('${'(' * 2000}1${')' * 2000}');
      expect(() => FrmParser(deepParens).parseFile(),
          throwsA(isA<FormatException>()));

      // Long unary-minus chains recurse through _parsePrimary the same way.
      final deepMinus = body('${'-' * 2000}1');
      expect(() => FrmParser(deepMinus).parseFile(),
          throwsA(isA<FormatException>()));

      // A chained power recurses for each exponent, after _parsePrimary has
      // released its depth count.
      final deepPower = body('${'z^' * 2000}1');
      expect(() => FrmParser(deepPower).parseFile(),
          throwsA(isA<FormatException>()));

      // A modestly nested expression (well under the limit) still parses.
      final okPower = body('${'z^' * 32}1');
      expect(FrmParser(okPower).parseFile().formulas.single.name, 'Deep');
      final ok = body('${'(' * 32}1${')' * 32} + pixel');
      expect(FrmParser(ok).parseFile().formulas.single.name, 'Deep');
    });
  });
}

FrmFormula _parseSingle(String src) =>
    FrmParser(src).parseFile().formulas.single;

FrmEvalContext _pixelContext() =>
    FrmEvalContext(vars: {'pixel': const Complex(0, 0)});

FrmEvalContext _expectInitThrows(String src, Object messageMatcher) {
  final formula = _parseSingle(src);
  final ctx = _pixelContext();

  expect(
    () => formula.init.single.run(ctx),
    throwsA(
      isA<StateError>().having(
        (e) => e.message,
        'message',
        messageMatcher,
      ),
    ),
  );
  return ctx;
}
