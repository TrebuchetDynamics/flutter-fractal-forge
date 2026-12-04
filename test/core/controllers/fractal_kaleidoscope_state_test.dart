import 'package:flutter_fractals/core/controllers/state/fractal_kaleidoscope_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FractalKaleidoscopeModulePolicy', () {
    const userState = FractalKaleidoscopeState(
      enabled: false,
      sectors: 6,
      mirror: false,
      rotation: 0.25,
      mirrorMode: 1,
    );

    test('forces only dedicated kaleidoscope catalog modules', () {
      expect(
        FractalKaleidoscopeModulePolicy.isForcedModuleId('kaleidoscope_basic'),
        isTrue,
      );
      expect(
        FractalKaleidoscopeModulePolicy.isForcedModuleId(
          'kaleidoscope_fractal',
        ),
        isTrue,
      );

      expect(
        FractalKaleidoscopeModulePolicy.isForcedModuleId(
          'flame-horseshoe-kaleidoscope',
        ),
        isFalse,
      );
      expect(
        FractalKaleidoscopeModulePolicy.isForcedModuleId(
          'f0148_kaleidoscope_julia',
        ),
        isFalse,
      );
    });

    test('leaves embedded-kaleidoscope fractal modules untouched', () {
      const current = FractalKaleidoscopeState(
        enabled: false,
        sectors: 6,
        mirror: true,
        rotation: 0.25,
        mirrorMode: 1,
      );

      final transition = FractalKaleidoscopeModulePolicy.transitionForModule(
        moduleId: 'flame-horseshoe-kaleidoscope',
        current: current,
        restoreAfterForcedModule: null,
      );

      expect(transition.effective.enabled, isFalse);
      expect(transition.effective.sectors, 6);
      expect(transition.effective.rotation, 0.25);
      expect(transition.effective.mirrorMode, 1);
      expect(transition.restoreAfterForcedModule, isNull);
    });

    test('restores the original settings after consecutive forced modules', () {
      final firstForced = FractalKaleidoscopeModulePolicy.transitionForModule(
        moduleId: 'kaleidoscope_basic',
        current: userState,
        restoreAfterForcedModule: null,
      );

      expect(firstForced.effective.enabled, isTrue);
      expect(firstForced.effective.sectors,
          FractalKaleidoscopeState.forcedModuleSectors);
      expect(firstForced.effective.mirrorMode,
          FractalKaleidoscopeState.forcedModuleMirrorMode);
      expect(firstForced.restoreAfterForcedModule, same(userState));

      final secondForced = FractalKaleidoscopeModulePolicy.transitionForModule(
        moduleId: 'kaleidoscope_fractal',
        current: firstForced.effective,
        restoreAfterForcedModule: firstForced.restoreAfterForcedModule,
      );

      expect(
        secondForced.restoreAfterForcedModule,
        same(userState),
        reason: 'Switching forced modules must keep the first saved state.',
      );

      final plain = FractalKaleidoscopeModulePolicy.transitionForModule(
        moduleId: 'mandelbrot',
        current: secondForced.effective,
        restoreAfterForcedModule: secondForced.restoreAfterForcedModule,
      );

      expect(plain.effective, same(userState));
      expect(plain.restoreAfterForcedModule, isNull);
    });

    test('clears the saved settings on the first plain module', () {
      final forced = FractalKaleidoscopeModulePolicy.transitionForModule(
        moduleId: 'kaleidoscope_basic',
        current: userState,
        restoreAfterForcedModule: null,
      );

      final firstPlain = FractalKaleidoscopeModulePolicy.transitionForModule(
        moduleId: 'mandelbrot',
        current: forced.effective,
        restoreAfterForcedModule: forced.restoreAfterForcedModule,
      );

      expect(firstPlain.effective, same(userState));
      expect(
        firstPlain.restoreAfterForcedModule,
        isNull,
        reason: 'Restoring the user settings must consume the saved state.',
      );

      final secondPlain = FractalKaleidoscopeModulePolicy.transitionForModule(
        moduleId: 'julia',
        current: firstPlain.effective,
        restoreAfterForcedModule: firstPlain.restoreAfterForcedModule,
      );

      expect(secondPlain.effective, same(userState));
      expect(secondPlain.restoreAfterForcedModule, isNull);
    });
  });
}
