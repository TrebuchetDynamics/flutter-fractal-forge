#include <flutter/runtime_effect.glsl>

// Curved Chaos Game: the chaos game played on a surface of constant
// curvature kappa, drawn per pixel by running the game backwards.
//
// The forward game picks one of n polygon vertices at random and jumps the
// fraction `jump` of the way toward it along the geodesic. Its attractor is the
// set that the n maps f_v(x) = v (+) ((1 - jump) (x) ((-v) (+) x)) carry onto
// itself, with (+) Mobius gyro-addition and (x) Mobius scalar multiplication in
// the kappa-stereographic model (Ungar's gyrovector spaces): kappa < 0 is the
// Poincare disk of radius 1/sqrt(-kappa), kappa = 0 the Euclidean plane and
// kappa > 0 the stereographic chart of a sphere of radius 1/sqrt(kappa).
//
// Per pixel, each step undoes the jump toward the nearest vertex (scale the
// geodesic distance from it by 1 / (1 - jump)). Points of the attractor stay
// bounded for many steps, others escape; the pixel is coloured by how long it
// stays bounded and by its first three addresses (which piece, sub-piece and
// sub-sub-piece of the attractor holds it). When the pieces overlap the
// nearest-vertex choice is only an approximation of the attractor.
//
// Uniform layout: 0 uTime, 1-2 uResolution, 3-4 uCenter, 5 uZoom,
// 6 uIterations, 7 uBailout, 8 uColorScheme, 9 uTransparentBg,
// 10 uVertices, 11 uJump, 12 uCurvature, 13 uSpread, 14 uGlobe.

precision highp float;

uniform float uTime;
uniform vec2  uResolution;
uniform vec2  uCenter;
uniform float uZoom;
uniform float uIterations;
uniform float uBailout;
uniform float uColorScheme;
uniform float uTransparentBg;
uniform float uVertices;
uniform float uJump;
uniform float uCurvature;
uniform float uSpread;
uniform float uGlobe;

out vec4 fragColor;

const float PI = 3.14159265;

vec3 linearToSRGB(vec3 lin) {
  lin = clamp(lin, 0.0, 1.0);
  bvec3 cutoff = lessThan(lin, vec3(0.0031308));
  vec3 hi = 1.055 * pow(max(lin, vec3(0.0031308)), vec3(1.0 / 2.4)) - 0.055;
  vec3 lo = lin * 12.92;
  return mix(hi, lo, vec3(cutoff));
}

vec3 iqPalette(float t, vec3 a, vec3 b, vec3 c, vec3 d) {
  return a + b * cos(6.28318 * (c * t + d));
}

vec3 palette(float t, float scheme) {
  float s = mod(scheme, 8.0);
  if (s < 1.0) return iqPalette(t, vec3(0.50), vec3(0.50), vec3(1.0), vec3(0.00, 0.33, 0.67));
  if (s < 2.0) return iqPalette(t, vec3(0.42, 0.25, 0.12), vec3(0.42, 0.30, 0.16), vec3(1.0, 0.85, 0.5), vec3(0.0, 0.15, 0.32));
  if (s < 3.0) return iqPalette(t, vec3(0.10, 0.18, 0.28), vec3(0.25, 0.35, 0.45), vec3(0.8, 0.9, 1.1), vec3(0.45, 0.18, 0.02));
  return iqPalette(t, vec3(0.52), vec3(0.48), vec3(1.0, 0.75, 0.55), vec3(fract(s * 0.21), 0.34, 0.67));
}

float tanhSafe(float x) {
  float e = exp(-2.0 * abs(clamp(x, -20.0, 20.0)));
  return sign(x) * (1.0 - e) / (1.0 + e);
}

float atanhSafe(float x) {
  x = clamp(x, -0.999999, 0.999999);
  return 0.5 * log((1.0 + x) / (1.0 - x));
}

// tan_k and its inverse: Euclidean, spherical or hyperbolic by the sign of k.
float tanK(float u, float k) {
  if (k > 1e-4) return tan(sqrt(k) * u) / sqrt(k);
  if (k < -1e-4) return tanhSafe(sqrt(-k) * u) / sqrt(-k);
  return u;
}

float atanK(float u, float k) {
  if (k > 1e-4) return atan(sqrt(k) * u) / sqrt(k);
  if (k < -1e-4) return atanhSafe(sqrt(-k) * u) / sqrt(-k);
  return u;
}

vec2 mobiusAdd(vec2 x, vec2 y, float k) {
  float xy = dot(x, y);
  float x2 = dot(x, x);
  float y2 = dot(y, y);
  vec2 num = (1.0 - 2.0 * k * xy - k * y2) * x + (1.0 + k * x2) * y;
  float den = 1.0 - 2.0 * k * xy + k * k * x2 * y2;
  return num / (abs(den) < 1e-9 ? 1e-9 : den);
}

vec2 vertexAt(int i, float n, float rv) {
  float a = PI * 0.5 + 6.28318 * float(i) / n;
  return rv * vec2(cos(a), sin(a));
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  float scale = max(1.0, min(uResolution.x, uResolution.y));
  vec2 uv = (fragCoord - 0.5 * uResolution) / scale;
  // Screen y grows downward; flip so the first vertex points up.
  uv.y = -uv.y;

  float k = clamp(uCurvature, -1.0, 1.0);
  float n = floor(clamp(uVertices, 3.0, 8.0) + 0.5);
  float jump = clamp(uJump, 0.2, 0.8);
  float s = 1.0 - jump;
  float spread = clamp(uSpread, 0.2, 3.5);
  // Keep the polygon inside half a great circle on the sphere.
  if (k > 1e-4) spread = min(spread, 0.95 * PI / sqrt(k) * 0.5);
  float rv = tanK(0.5 * spread, k);
  float escape = 2.6 * spread;

  vec2 view = uv * 2.4 / max(uZoom, 0.0001) + uCenter;
  vec2 z;
  float shade = 1.0;
  // Size of one pixel as a geodesic distance on the curved surface.
  float pixel = 2.4 / max(uZoom, 0.0001) / scale;
  bool globe = uGlobe > 0.5 && k > 1e-4;
  if (globe) {
    // Orthographic globe: sphere of unit display radius, tilted toward the viewer.
    vec2 g = view / 1.1;
    float r2 = dot(g, g);
    if (r2 >= 1.0) {
      float edge = 1.0 - smoothstep(1.0, 1.02, sqrt(r2));
      vec3 bg = vec3(0.006, 0.007, 0.014);
      fragColor = vec4(linearToSRGB(bg), uTransparentBg > 0.5 ? edge : 1.0);
      return;
    }
    float zs = sqrt(1.0 - r2);
    float tilt = 0.5;
    float yw = cos(tilt) * g.y + sin(tilt) * zs;
    float zw = -sin(tilt) * g.y + cos(tilt) * zs;
    // Stereographic chart from the south pole, scaled to radius 1/sqrt(k).
    z = vec2(g.x, yw) / max(1.0 + zw, 1e-4) / sqrt(k);
    shade = 0.35 + 0.65 * zs;
    pixel = pixel / 1.1 / sqrt(k) / max(zs, 0.2);
  } else {
    z = k < -1e-4 ? view / sqrt(-k) : view;
    pixel = (k < -1e-4 ? pixel / sqrt(-k) : pixel) * 2.0 /
        max(1.0 + k * dot(z, z), 1e-3);
    if (k < -1e-4 && length(view) >= 0.998) {
      float edge = 1.0 - smoothstep(0.998, 1.02, length(view));
      vec3 bg = vec3(0.006, 0.007, 0.014);
      fragColor = vec4(linearToSRGB(bg), uTransparentBg > 0.5 ? edge : 1.0);
      return;
    }
  }

  float maxIter = clamp(uIterations, 4.0, 96.0);
  float depth = 0.0;
  float address = 0.0;
  float weight = 1.0;
  bool alive = true;
  for (int i = 0; i < 96; i++) {
    if (float(i) >= maxIter) break;
    // Nearest vertex: the geodesic distance grows with |(-v) (+) z|.
    vec2 best = vec2(0.0);
    float bestD = 1e9;
    float bestI = 0.0;
    for (int j = 0; j < 8; j++) {
      if (float(j) >= n) break;
      vec2 v = vertexAt(j, n, rv);
      float d = length(mobiusAdd(-v, z, k));
      if (d < bestD) {
        bestD = d;
        best = v;
        bestI = float(j);
      }
    }
    vec2 w = mobiusAdd(-best, z, k);
    float r = length(w);
    float a = atanK(r, k) / s;
    if (k > 1e-4 && sqrt(k) * a >= 0.49 * PI) {
      alive = false;
      break;
    }
    vec2 w2 = r > 1e-9 ? w / r * tanK(a, k) : w;
    z = mobiusAdd(best, w2, k);
    float d0 = 2.0 * atanK(length(z), k);
    if (!(d0 <= escape)) {
      alive = false;
      break;
    }
    if (i < 3) {
      weight /= n;
      address += bestI * weight;
    }
    depth += 1.0;
  }

  // Same address colour inside and outside, faded by escape depth relative
  // to the depth at which a point one pixel from the attractor escapes
  // (each undo stretches distances by 1 / (1 - jump)). This works like a
  // distance estimate, so thin and dusty attractors both read at any zoom.
  float pixelDepth = log(pixel) / log(s);
  float t = alive ? 1.0 : clamp((depth - pixelDepth - 1.0) / 3.0, 0.0, 1.0);
  vec3 hue = palette(address + 0.5 * weight, uColorScheme) * 0.9 + 0.1;
  vec3 bg = vec3(0.006, 0.007, 0.014);
  vec3 col = mix(bg, hue, t * t);
  col *= shade;
  float alpha = uTransparentBg > 0.5 ? (alive ? 1.0 : clamp(t * 1.5, 0.0, 1.0)) : 1.0;
  fragColor = vec4(linearToSRGB(col), alpha);
}
