import 'dart:typed_data';
import 'dart:ui' as ui;

/// Width in pixels of a binary32 orbit texture (341 complex values per row).
const kDeepOrbitTextureWidth = 1023;
const _deepSamplesPerRow = kDeepOrbitTextureWidth ~/ 3;

int _deepTextureHeight(int length) =>
    (length + _deepSamplesPerRow - 1) ~/ _deepSamplesPerRow;

/// Packs binary32 real/imaginary pairs into three RGB texels each. Each
/// component is little-endian, the ninth RGB byte is zero, and all alpha
/// bytes (including row padding) are 255 to prevent premultiplication loss.
///
/// For sample `i`, the first texel is `(3 * (i mod 341), floor(i / 341))`.
/// Sample each texel at its centre: `(texel + 0.5) / textureSize`.
/// Round `channel * 255` to recover each byte, then decode finite normal
/// values with arithmetic (no bit ops):
/// `sign = b3 >= 128`, `e = (b3 mod 128)*2 + floor(b2/128)`,
/// `m = (b2 mod 128)*65536 + b1*256 + b0`,
/// `value = (sign ? -1 : 1) * (1 + m/2^23) * exp2(e - 127)`.
/// The shader treats `e = 0` as zero (including subnormals).
Uint8List encodeOrbitFloat32(Float32List zs) {
  if (zs.length.isOdd) {
    throw ArgumentError('Expected real/imaginary pairs');
  }
  final length = zs.length ~/ 2;
  final bytes = Uint8List(
    kDeepOrbitTextureWidth * _deepTextureHeight(length) * 4,
  );
  final bits = ByteData.sublistView(zs);
  for (var i = 0; i < length; i++) {
    final re = bits.getUint32(i * 8, Endian.host);
    final im = bits.getUint32(i * 8 + 4, Endian.host);
    final out = i * 12; // Row width is a multiple of three pixels.
    bytes[out] = re & 255;
    bytes[out + 1] = (re >> 8) & 255;
    bytes[out + 2] = (re >> 16) & 255;
    bytes[out + 4] = re >> 24;
    bytes[out + 5] = im & 255;
    bytes[out + 6] = (im >> 8) & 255;
    bytes[out + 8] = (im >> 16) & 255;
    bytes[out + 9] = im >> 24;
  }
  for (var i = 3; i < bytes.length; i += 4) {
    bytes[i] = 255;
  }
  return bytes;
}

/// Rasterizes the RGBA output of [encodeOrbitFloat32] for [length] samples.
ui.Image rasterizeDeepOrbitBytes(Uint8List bytes, int length) {
  if (length <= 0) {
    throw ArgumentError.value(length, 'length', 'Must be positive');
  }
  final height = _deepTextureHeight(length);
  if (bytes.length != kDeepOrbitTextureWidth * height * 4) {
    throw ArgumentError(
      'Byte count does not match the deep orbit texture size',
    );
  }
  return _rasterizeOrbitBytes(bytes, kDeepOrbitTextureWidth, height);
}

/// Rasterizes encoded perturbation orbit bytes (RGBA, [totalPx] pixels) into
/// the `totalPx`×1 data texture the perturbation shader samples as `uOrbit`.
///
/// This is a DATA texture: every byte must survive rasterization exactly
/// (no anti-aliasing, blending, or color-space conversion), or the reference
/// orbit silently loses precision. The byte-exactness contract is locked by
/// `test/perturb/perturb_orbit_texture_test.dart` (software rasterizer) and
/// `integration_test/rendering/perturb_orbit_texture_gpu_test.dart` (real GPU).
///
/// One `drawVertices` call (two triangles per pixel, constant color per quad)
/// replaces the previous per-pixel `drawRect` loop, which issued up to 4,000
/// draw ops on the UI thread on every deep-zoom navigation step.
ui.Image rasterizePerturbOrbitBytes(Uint8List bytes, int totalPx) =>
    _rasterizeOrbitBytes(bytes, totalPx, 1);

ui.Image _rasterizeOrbitBytes(Uint8List bytes, int width, int height) {
  final totalPx = width * height;
  final positions = _positionsFor(width, totalPx);
  final colors = _colorsBuffer(totalPx);
  for (int x = 0; x < totalPx; x++) {
    final i = x * 4;
    // ui.Vertices colors are ARGB32, matching Color.value encoding.
    final argb =
        (bytes[i + 3] << 24) |
        (bytes[i] << 16) |
        (bytes[i + 1] << 8) |
        bytes[i + 2];
    final v = x * 6;
    for (int k = 0; k < 6; k++) {
      colors[v + k] = argb;
    }
  }

  final vertices = ui.Vertices.raw(
    ui.VertexMode.triangles,
    positions,
    colors: colors,
  );

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(
    recorder,
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
  );
  // BlendMode.dst keeps the vertex colors untouched by the (shader-less)
  // paint; the default paint has anti-aliasing off.
  canvas.drawVertices(vertices, ui.BlendMode.dst, ui.Paint());
  final picture = recorder.endRecording();
  ui.Image image;
  try {
    image = picture.toImageSync(width, height);
  } finally {
    picture.dispose();
  }
  vertices.dispose();
  return image;
}

// Reusable geometry/color buffers: orbit textures are rebuilt every
// navigation step, so caching by geometry avoids ~240KB of allocations
// per frame on the original single-row path.
Float32List _cachedPositions = Float32List(0);
Int32List _cachedColors = Int32List(0);
int _cachedWidth = 0;

Float32List _positionsFor(int width, int totalPx) {
  if (_cachedWidth == width && _cachedPositions.length == totalPx * 12) {
    return _cachedPositions;
  }
  final positions = Float32List(totalPx * 12);
  for (int x = 0; x < totalPx; x++) {
    final left = (x % width).toDouble();
    final right = left + 1;
    final top = (x ~/ width).toDouble();
    final bottom = top + 1;
    final p = x * 12;
    // Two triangles covering this pixel.
    positions[p] = left;
    positions[p + 1] = top;
    positions[p + 2] = right;
    positions[p + 3] = top;
    positions[p + 4] = left;
    positions[p + 5] = bottom;
    positions[p + 6] = right;
    positions[p + 7] = top;
    positions[p + 8] = right;
    positions[p + 9] = bottom;
    positions[p + 10] = left;
    positions[p + 11] = bottom;
  }
  _cachedWidth = width;
  _cachedPositions = positions;
  return positions;
}

Int32List _colorsBuffer(int totalPx) {
  if (_cachedColors.length != totalPx * 6) {
    _cachedColors = Int32List(totalPx * 6);
  }
  return _cachedColors;
}
