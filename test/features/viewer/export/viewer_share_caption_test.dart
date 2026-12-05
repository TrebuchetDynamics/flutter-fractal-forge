import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/viewer/export/viewer_export_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('compact and readable viewer links carry fluid mode and strength', () {
    final controller = FractalController(ModuleRegistry())
      ..setFluidModeEnabled(true)
      ..setFluidStrength(1.4)
      ..setTransparentBackground(true);
    addTearDown(controller.dispose);

    for (final readable in [false, true]) {
      final link = buildViewerShareUri(
        moduleId: controller.module.id,
        params: controller.params,
        view: FractalViewState.initial(),
        controller: controller,
        transparentBackground: false,
        readable: readable,
      );
      expect(link.loopOmitted, isFalse);
      final query = link.uri.queryParameters;
      expect(query, isNot(contains('l')));
      expect(query['fluidModeEnabled'], 'true');
      expect(query['fluidStrength'], '1.4');
      expect(query['transparent'], readable ? 'false' : isNull);
      if (readable) {
        expect(query['zoom'], '1');
        expect(query['glowEnabled'], 'false');
        expect(query['kaleidoscopeMirror'], 'true');
        expect(query.keys, isNot(contains('p')));
      } else {
        expect(query.keys, isNot(contains('z')));
        expect(query.keys, isNot(contains('glowEnabled')));
        expect(query.keys, isNot(contains('kaleidoscopeMirror')));
        expect(query.keys, isNot(contains('p')));
        expect(query['p.colorScheme'], '${controller.params['colorScheme']}');
      }
    }
  });

  test('share caption carries brand handle, hashtag, and fractal name', () {
    final caption = ViewerShareCaption.build(fractalName: 'Mandelbulb');

    expect(caption, contains('Mandelbulb'));
    expect(caption, contains('@FractalForgeApp'));
    expect(caption, contains('#fractal'));
  });

  test('share caption embeds a direct fractal URL when provided', () {
    const url =
        'https://fractal.trebuchetdynamics.com/?type=mandelbrot&zoom=10';
    final caption = ViewerShareCaption.build(
      fractalName: 'Mandelbrot',
      shareUrl: url,
    );

    expect(caption.split('\n'), contains(url));
    expect(caption, startsWith('Mandelbrot in Fractal Forge.'));
  });

  test('share caption omits the link line when no url is available', () {
    final caption = ViewerShareCaption.build(fractalName: 'Julia');

    expect(caption, isNot(contains('https://')));
    // Still discoverable: handle + hashtag are always present.
    expect(caption, contains('@FractalForgeApp'));
  });
}
