import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../../test/fractal/deep_zoom_perturbation_gpu.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('native Julia at 1e20 matches the deep oracle', (tester) async {
    await tester.runAsync(() => expectDeepJuliaFrame(deepJuliaZoom));
  });

  testWidgets('native Mandelbrot at 1e29 matches the deep oracle', (
    tester,
  ) async {
    await tester.runAsync(() => expectDeepMandelbrotFrame(1e29));
  });
}
