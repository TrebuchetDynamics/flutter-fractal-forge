import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_fractals/core/modules/builders/escape_time_catalog.dart';
import 'package:flutter_fractals/core/modules/builders/raymarched_3d/fractal_sculpture_gallery.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_test/flutter_test.dart';

/// Guards the Fractal Art Gallery (2D) and Fractal Sculpture Gallery (3D):
/// identity, hidden-variant defaults, a CPU mirror of the shader's XOR
/// emulation, and numeric render health of every default view.
const _artShader =
    'shaders/ifs_and_geometric/art_gallery/fractal_art_gallery_gpu.frag';

const _artVariants = {
  'art_xor_munching_squares': 0,
  'art_kaliset': 1,
  'art_kali_mandala': 1,
  'art_vogel_phyllotaxis': 2,
  'art_phyllotaxis_spokes': 2,
  'art_superformula_bloom': 3,
  'art_doyle_spiral_packing': 4,
  'art_recursive_star_rosette': 5,
  'art_thue_morse_quilt': 6,
  'art_prouhet_ternary_quilt': 6,
  'art_t_square': 7,
  'art_lacunary_boundary': 8,
  'art_recursive_ring_circles': 9,
  'art_twisted_ring_circles': 9,
  'art_droste_spiral': 10,
  'art_polygon_whirl_square': 11,
  'art_polygon_whirl_pentagon': 11,
  'art_pappus_chain': 12,
  'art_mondrian_subdivision': 13,
  'art_zone_plate_moire': 14,
  'art_hitomezashi_stitching': 15,
  'art_ford_circles': 16,
  'art_ford_circles_disc': 16,
  'art_h_tree': 17,
  'art_fractal_spirograph': 18,
  'art_hyperbolic_tiling': 19,
  'art_modular_times_table': 20,
};

const _sculptures = {
  'sculpture_sphereflake': 0,
  'sculpture_cube_flake': 1,
  'sculpture_icosahedral_kifs': 2,
  'sculpture_dodecahedral_kifs': 3,
  'sculpture_icosidodecahedral_kifs': 4,
  'sculpture_mosely_snowflake': 5,
  'sculpture_mosely_heavier': 6,
  'sculpture_ring_of_rings': 7,
  'sculpture_branching_tree': 8,
  'sculpture_ridged_mountains': 9,
  'sculpture_octahedron_flake': 10,
  'sculpture_seashell_horn': 11,
  'sculpture_inverted_menger': 12,
  'sculpture_menger_geode': 13,
  'sculpture_recursive_pagoda': 14,
  'sculpture_pythagoras_cube_tree': 15,
  'sculpture_coiled_coil': 16,
  'sculpture_recursive_cube_frame': 17,
  'sculpture_snow_crystal': 18,
  'sculpture_recursive_aqueduct': 19,
  'sculpture_puzzle_ball': 20,
};

/// Mirror of `xorBits` in the gallery shader (no integer bitwise ops in SkSL).
double xorByDigits(double x, double y) {
  var v = 0.0;
  var w = 1.0;
  for (var k = 0; k < 14; k++) {
    final bx = (x / w).floorToDouble() % 2;
    final by = (y / w).floorToDouble() % 2;
    v += (bx - by).abs() * w;
    w *= 2;
  }
  return v;
}

/// Mirrors of `stitchCount` and the cell colour in the Hitomezashi motif.
int _thueMorse(int n) {
  var s = 0;
  for (var v = n; v > 0; v >>= 1) {
    s += v & 1;
  }
  return s & 1;
}

int _stitchCount(int n, double slope, bool tm) =>
    tm ? n ~/ 2 + (n.isOdd ? _thueMorse(n - 1) : 0) : (n * slope).floor();

int _stitchBit(int k, double slope, bool tm) =>
    _stitchCount(k + 1, slope, tm) - _stitchCount(k, slope, tm);

int _hitomezashiColour(int i, int j, double slope, bool tm) {
  final c1 = _stitchCount(1, slope, tm);
  final si = _stitchCount(i + 1, slope, tm) - c1;
  final sj = _stitchCount(j + 1, slope, tm) - c1;
  return (sj + (j.isOdd ? i - si : si)) % 2;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final registry = ModuleRegistry();

  group('Fractal Art Gallery (2D)', () {
    final entries =
        escapeTimeCatalog.where((e) => e.shaderAsset == _artShader).toList();

    test('exactly the gallery entries use the shared shader', () {
      expect(entries.map((e) => e.id).toSet(), _artVariants.keys.toSet());
      for (final e in entries) {
        expect(e.category, 'Fractal Art');
        expect(e.extraParams.length, lessThanOrEqualTo(3));
      }
    });

    test('digit-wise XOR emulation matches integer XOR', () {
      for (var x = 0; x < 300; x += 7) {
        for (var y = 0; y < 300; y += 11) {
          expect(xorByDigits(x.toDouble(), y.toDouble()), (x ^ y).toDouble());
        }
      }
    });

    test('Hitomezashi closed-form colours flip exactly across stitches', () {
      for (final (slope, tm) in [
        (0.0, true),
        (0.382, false),
        (0.4142, false)
      ]) {
        // The shader offsets indices by 2048; check around that origin.
        for (var i = 2001; i < 2100; i++) {
          for (var j = 2001; j < 2100; j++) {
            final c = _hitomezashiColour(i, j, slope, tm);
            // Vertical line x = i, segment [j, j+1]: stitched when j + a_i is odd.
            final vertical = (j + _stitchBit(i, slope, tm)).isOdd;
            expect(c != _hitomezashiColour(i - 1, j, slope, tm), vertical);
            final horizontal = (i + _stitchBit(j, slope, tm)).isOdd;
            expect(c != _hitomezashiColour(i, j - 1, slope, tm), horizontal);
          }
        }
      }
      // The Thue-Morse prefix count matches a direct sum.
      var sum = 0;
      for (var n = 0; n < 300; n++) {
        expect(_stitchCount(n, 0, true), sum);
        sum += _thueMorse(n);
      }
    });
  });

  group('Fractal Sculpture Gallery (3D)', () {
    test('each sculpture pins a distinct hidden fractalType', () {
      expect(
        fractalSculptureGalleryCatalog.map((c) => c.id).toSet(),
        _sculptures.keys.toSet(),
      );
      for (final config in fractalSculptureGalleryCatalog) {
        expect(config.shaderAsset, fractalSculptureGalleryShader);
        expect(config.maxFractalType, 0, reason: 'variant stays hidden');
        final module = registry.byId(config.id);
        expect(module.dimension, FractalDimension.threeD);
        expect(module.defaultPreset.params['fractalType'] ?? 0,
            _sculptures[config.id],
            reason: 'default preset carries the pinned sculpture');
        expect(module.parameters.any((p) => p.id == 'fractalType'), isFalse);
      }
    });
  });

  test('both gallery shaders are registered in pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- $_artShader'));
    expect(pubspec, contains('- $fractalSculptureGalleryShader'));
  });

  group('render health of every default view', () {
    Future<Uint8List> render(FractalModule module, int size) async {
      final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
      final shader = program.fragmentShader();
      ui.Picture? picture;
      ui.Image? image;
      try {
        final s = ui.Size(size.toDouble(), size.toDouble());
        module.setUniforms(
          shader,
          FractalRenderState(
            params: module.defaultPreset.params,
            view: module.defaultPreset.view,
            transparentBackground: false,
          ),
          s,
          0,
        );
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder)
            .drawRect(ui.Offset.zero & s, ui.Paint()..shader = shader);
        picture = recorder.endRecording();
        image = await picture.toImage(size, size);
        final bytes =
            (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        return Uint8List.fromList(bytes.buffer.asUint8List());
      } finally {
        image?.dispose();
        picture?.dispose();
        shader.dispose();
      }
    }

    final signatures = <String, String>{};
    for (final id in [..._artVariants.keys, ..._sculptures.keys]) {
      test(id, () async {
        final module = registry.byId(id);
        final rgba = await render(module, 48);
        final pixels = rgba.length ~/ 4;
        var lit = 0;
        final colours = <int>{};
        for (var i = 0; i < rgba.length; i += 4) {
          final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
          if (r + g + b > 60) lit++;
          colours.add(((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4));
        }
        // Visible structure: some lit coverage and real colour variety.
        expect(lit / pixels, greaterThan(0.05), reason: '$id coverage');
        expect(colours.length, greaterThan(8), reason: '$id colour variety');
        signatures[id] = rgba.take(4 * pixels).toList().toString();
      });
    }

    test('distinct entries render distinct images', () {
      final values = signatures.values.toList();
      expect(values.toSet().length, values.length);
    });
  });
}
