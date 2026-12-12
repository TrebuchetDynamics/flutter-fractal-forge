// Third-party: deep-zoom-practice, iq-cosine-palette, iq-bas-relief.
// See THIRD_PARTY_NOTICES.md.
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform float uTime;
uniform vec2  uResolution;
uniform vec2  uCenter;
uniform float uZoom;
uniform float uIterations;
uniform float uBailout;
uniform float uTransparentBg;
uniform float uFormula;
uniform float uExtra0;
uniform float uExtra1;
uniform float uExtra2;
uniform float uOrbitLength; // total sample count, including the critical orbit
uniform float uCritOffset;  // 0 when the main orbit starts at the critical point
uniform vec2  uRefDelta;
uniform float uColorScheme;
uniform vec2  uAbsoluteCenter;
uniform sampler2D uPalette;
uniform sampler2D uOrbit;

out vec4 fragColor;

// IEC 61966-2-1 sRGB transfer function (linear → display-encoded).
vec3 linearToSRGB(vec3 lin) {
  lin = clamp(lin, 0.0, 1.0);
  bvec3 cutoff = lessThan(lin, vec3(0.0031308));
  vec3 hi = 1.055 * pow(max(lin, vec3(0.0031308)), vec3(1.0 / 2.4)) - 0.055;
  vec3 lo = lin * 12.92;
  return mix(hi, lo, vec3(cutoff));
}

// See encodeOrbitFloat32 in perturb_orbit_texture.dart. Avoid bit ops so
// the decode also works on the runtime-effect shader backends.
float decodeOrbitComponent(vec4 bytes) {
  float e = mod(bytes.w, 128.0) * 2.0 + floor(bytes.z / 128.0);
  if (e == 0.0) return 0.0;
  float m = mod(bytes.z, 128.0) * 65536.0 + bytes.y * 256.0 + bytes.x;
  float signValue = bytes.w >= 128.0 ? -1.0 : 1.0;
  return signValue * (1.0 + m / 8388608.0) * exp2(e - 127.0);
}

vec2 fetchOrbit(int n) {
  const int SAMPLES_PER_ROW = 341;
  int row = n / SAMPLES_PER_ROW;
  int col = (n - row * SAMPLES_PER_ROW) * 3;
  float height = ceil(uOrbitLength / float(SAMPLES_PER_ROW));
  vec2 uv = (vec2(float(col), float(row)) + 0.5) / vec2(1023.0, height);
  vec2 texel = vec2(1.0 / 1023.0, 0.0);
  vec3 a = floor(texture(uOrbit, uv).rgb * 255.0 + 0.5);
  vec3 b = floor(texture(uOrbit, uv + texel).rgb * 255.0 + 0.5);
  vec3 c = floor(texture(uOrbit, uv + 2.0 * texel).rgb * 255.0 + 0.5);
  return vec2(decodeOrbitComponent(vec4(a, b.r)),
              decodeOrbitComponent(vec4(b.gb, c.rg)));
}

vec3 samplePalette(float t) {
  return texture(uPalette, vec2(clamp(t, 0.0, 1.0), 0.5)).rgb;
}

vec2 cmul(vec2 a, vec2 b) {
  return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}

// Same procedural palette as mandelbrot_df2.frag, not the Julia LUT.
vec3 mandelbrotPalette(float t, int scheme) {
  if (scheme == 0) {
    return vec3(
      0.5 + 0.5 * cos(6.28318 * (t + 0.0)),
      0.5 + 0.5 * cos(6.28318 * (t + 0.4)),
      0.5 + 0.5 * cos(6.28318 * (t + 0.7))
    );
  } else if (scheme == 1) {
    return vec3(
      0.5 + 0.5 * cos(6.28318 * (t + 0.5)),
      0.5 + 0.5 * cos(6.28318 * (t + 0.3)),
      0.5 + 0.5 * cos(6.28318 * (t + 0.0))
    );
  } else if (scheme == 2) {
    return vec3(
      0.5 + 0.5 * cos(6.28318 * (t + 0.0)),
      0.5 + 0.5 * cos(6.28318 * (t + 0.33)),
      0.5 + 0.5 * cos(6.28318 * (t + 0.67))
    );
  } else if (scheme == 3) {
    float g = 0.5 + 0.5 * cos(6.28318 * t);
    return vec3(g);
  }
  float s = float(scheme);
  vec3 a = 0.55 + 0.15 * sin(vec3(1.0, 2.0, 3.0) * (0.37 * s + 0.1));
  vec3 b = 0.45 + 0.25 * cos(vec3(1.7, 2.3, 2.9) * (0.29 * s + 0.2));
  vec3 c = 1.0  + 0.80 * sin(vec3(0.8, 1.3, 1.7) * (0.11 * s + 0.3));
  vec3 d = fract(sin(vec3(12.9898, 78.233, 37.719) * (s + 0.5)) * 43758.5453);
  vec3 col = a + b * cos(6.28318 * (c * t + d));
  return clamp(col, 0.0, 1.0);
}

// Form z / (dz/dc) without squaring the small, pixel-scaled derivative.
vec2 mandelbrotReliefNormal(vec2 z, vec2 der, float pixelStep) {
  float largest = max(abs(der.x), abs(der.y));
  if (largest == 0.0 || pixelStep == 0.0) return vec2(0.0);
  vec2 d = der / largest;
  float d2 = dot(d, d);
  vec2 normal = cmul(z, vec2(d.x, -d.y));
  float scale = largest * sqrt(d2) < pixelStep * 1e-6
      ? (largest / pixelStep) * 1e12 // DF2's denominator floor.
      : (pixelStep / largest) / d2;
  float nLen = length(normal);
  return nLen * scale > 1e-6 ? normal / nLen : normal * scale;
}

vec2 deltaMandelbrot(vec2 Zn, vec2 dz, vec2 dc) {
  return 2.0 * cmul(Zn, dz) + cmul(dz, dz) + dc;
}

vec2 deltaBurningShip(vec2 Zn, vec2 dz, vec2 dc) {
  vec2 Wn = vec2(abs(Zn.x), abs(Zn.y));
  vec2 dw = vec2(sign(Zn.x) * dz.x, sign(Zn.y) * dz.y);
  return 2.0 * cmul(Wn, dw) + cmul(dw, dw) + dc;
}

vec2 deltaBuffalo(vec2 Zn, vec2 dz, vec2 dc) {
  float Zr2 = Zn.x * Zn.x - Zn.y * Zn.y;
  float Zi2 = 2.0 * Zn.x * Zn.y;
  float sr = sign(Zr2);
  float si = sign(Zi2);
  float dRe = sr * (2.0 * (Zn.x * dz.x - Zn.y * dz.y) + dz.x * dz.x - dz.y * dz.y);
  float dIm = si * (2.0 * (Zn.x * dz.y + Zn.y * dz.x) + 2.0 * dz.x * dz.y);
  return vec2(dRe, dIm) + dc;
}

vec2 deltaTricorn(vec2 Zn, vec2 dz, vec2 dc) {
  vec2 conjZ = vec2(Zn.x, -Zn.y);
  vec2 conjDz = vec2(dz.x, -dz.y);
  return 2.0 * cmul(conjZ, conjDz) + cmul(conjDz, conjDz) + dc;
}

vec2 deltaCeltic(vec2 Zn, vec2 dz, vec2 dc) {
  float Zr2 = Zn.x * Zn.x - Zn.y * Zn.y;
  float sr = sign(Zr2);
  float dRe = sr * (2.0 * (Zn.x * dz.x - Zn.y * dz.y) + dz.x * dz.x - dz.y * dz.y);
  float dIm = 2.0 * (Zn.x * dz.y + Zn.y * dz.x) + 2.0 * dz.x * dz.y;
  return vec2(dRe, dIm) + dc;
}

vec2 deltaMultibrot3(vec2 Zn, vec2 dz, vec2 dc) {
  vec2 Z2 = cmul(Zn, Zn);
  return 3.0 * cmul(Z2, dz) + 3.0 * cmul(Zn, cmul(dz, dz)) + cmul(cmul(dz, dz), dz) + dc;
}

vec2 deltaMultibrot4(vec2 Zn, vec2 dz, vec2 dc) {
  vec2 Z2 = cmul(Zn, Zn);
  vec2 Z3 = cmul(Z2, Zn);
  vec2 dz2 = cmul(dz, dz);
  return 4.0 * cmul(Z3, dz) + 6.0 * cmul(Z2, dz2) + 4.0 * cmul(Zn, cmul(dz2, dz)) + cmul(dz2, dz2) + dc;
}

vec2 deltaMultibrot5(vec2 Zn, vec2 dz, vec2 dc) {
  vec2 Z2 = cmul(Zn, Zn);
  vec2 Z3 = cmul(Z2, Zn);
  vec2 Z4 = cmul(Z3, Zn);
  vec2 dz2 = cmul(dz, dz);
  vec2 dz3 = cmul(dz2, dz);
  vec2 dz4 = cmul(dz3, dz);
  vec2 dz5 = cmul(dz4, dz);

  return 5.0 * cmul(Z4, dz) +
      10.0 * cmul(Z3, dz2) +
      10.0 * cmul(Z2, dz3) +
      5.0 * cmul(Zn, dz4) +
      dz5 +
      dc;
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  float scale = min(uResolution.x, uResolution.y);
  vec2 uv = (fragCoord - 0.5 * uResolution) / max(1.0, scale);

  int formula = int(uFormula + 0.5);
  float bailoutSq = uBailout * uBailout;
  const int MAX_ITERS = 10000;
  int maxIter = int(clamp(uIterations, 4.0, float(MAX_ITERS)));
  bool mandelbrot = formula == 10;
  int scheme = int(uColorScheme);
  bool relief = mandelbrot && scheme >= 50 && scheme <= 63;
  vec2 der = vec2(0.0);
  float pixelStep = 1.0 / uZoom;

  // Julia mode (uExtra2 > 0.5): c is constant, so the dc source term is
  // zero and the pixel offset enters through the initial delta instead
  // (z0 = center + offset vs reference z0 = center => dz0 = offset).
  vec2 dc = uv / uZoom + uRefDelta;
  vec2 dz = vec2(0.0);
  if (uExtra2 > 0.5) {
    dz = dc;
    dc = vec2(0.0);
  }
  vec2 dzPrev = vec2(0.0);
  int it = 0;
  float finalMag2 = 0.0;

  bool canRebase = mandelbrot || formula == 0 || formula == 1 || formula == 4 ||
      (formula >= 6 && formula <= 8);
  int critOffset = int(uCritOffset);
  int end = critOffset > 0 ? critOffset : int(uOrbitLength);
  int index = 0;
  vec2 Zn = fetchOrbit(index);

  for (int n = 0; n < MAX_ITERS; n++) {
    if (n >= maxIter) {
      it = maxIter;
      break;
    }

    // Zhuoran's critical-point rebasing: keep the full state but change
    // reference to Z_0 = 0, either on cancellation or at the orbit's end.
    vec2 fullZ = Zn + dz;
    if (canRebase && (index + 1 == end || dot(fullZ, fullZ) < dot(dz, dz))) {
      dz = fullZ;
      index = critOffset;
      end = int(uOrbitLength);
      Zn = vec2(0.0);
    }
    vec2 dzNew;

    if (relief) {
      // Propagate the dual part in pixel-spacing units, independent of rebase.
      der = 2.0 * cmul(fullZ, der) + vec2(pixelStep, 0.0);
      // Long bounded orbits can still grow a large derivative. Renormalize
      // both terms together, retaining their ratio for the lighting step.
      if (max(abs(der.x), abs(der.y)) > 1e12) {
        der *= 1e-12;
        pixelStep *= 1e-12;
      }
    }

    if (mandelbrot || formula == 0) {
      dzNew = deltaMandelbrot(Zn, dz, dc);
    } else if (formula == 1) {
      // Legacy julia formula id: identical to Mandelbrot's delta; julia
      // behavior comes from the uExtra2 mode (dc = 0, dz0 = offset).
      dzNew = deltaMandelbrot(Zn, dz, dc);
    } else if (formula == 2) {
      dzNew = deltaBurningShip(Zn, dz, dc);
    } else if (formula == 3) {
      dzNew = deltaBuffalo(Zn, dz, dc);
    } else if (formula == 4) {
      dzNew = deltaTricorn(Zn, dz, dc);
    } else if (formula == 5) {
      dzNew = deltaCeltic(Zn, dz, dc);
    } else if (formula == 6) {
      dzNew = deltaMultibrot3(Zn, dz, dc);
    } else if (formula == 7) {
      dzNew = deltaMultibrot4(Zn, dz, dc);
    } else if (formula == 8) {
      dzNew = deltaMultibrot5(Zn, dz, dc);
    } else {
      float p = uExtra0;
      dzNew = 2.0 * cmul(Zn, dz) + cmul(dz, dz) + p * dzPrev + dc;
    }

    // Preserve the legacy heuristic for folded formulas and Phoenix.
    if (!canRebase && dot(dzNew, dzNew) > dot(Zn, Zn) * 1e12) {
      dzNew = Zn + dzNew;
    }

    dzPrev = dz;
    dz = dzNew;
    if (index + 1 < end) index++;
    vec2 nextZ = fetchOrbit(index);
    fullZ = (canRebase ? nextZ : Zn) + dz;
    Zn = nextZ;
    float mag2 = dot(fullZ, fullZ);
    if (mag2 > bailoutSq) {
      it = n;
      finalMag2 = mag2;
      break;
    }
    it = n + 1;
  }

  float contour = 0.0;
  float phase = uTime * 0.0001;
  if (mandelbrot) {
    // The absolute effective centre is for colour only, never for iteration.
    vec2 c = uAbsoluteCenter + uv / uZoom;
    contour = 0.18 * sin(12.0 * c.x + 7.0 * c.y) +
        0.12 * cos(23.0 * length(c));
  }

  if (it >= maxIter) {
    if (uTransparentBg > 0.5) {
      fragColor = vec4(0.0);
    } else if (mandelbrot) {
      vec3 interior = 0.72 * mandelbrotPalette(fract(contour + phase), scheme);
      fragColor = vec4(linearToSRGB(interior), 1.0);
    } else {
      fragColor = vec4(0.0, 0.0, 0.0, 1.0);
    }
    return;
  }

  float smoothVal = float(it) - log2(log2(max(1e-12, finalMag2))) + 4.0;
  if (mandelbrot) {
    float t = fract(smoothVal / 64.0);
    vec3 color;
    if (relief) {
      int reliefIndex = scheme - 50;
      float angle = float(reliefIndex) * (3.14159265 / 13.0);
      vec2 lightDir = vec2(cos(angle), sin(angle));
      vec2 normal = mandelbrotReliefNormal(Zn + dz, der, pixelStep);
      float light = pow(clamp((dot(normal, lightDir) + 0.5) / 1.5, 0.0, 1.0),
                        1.0 / 1.8);
      int basePalette = reliefIndex - (reliefIndex / 4) * 4;
      color = mandelbrotPalette(fract(t + phase), basePalette) * light;
    } else {
      color = mandelbrotPalette(fract(t + contour + phase), scheme);
    }
    fragColor = vec4(linearToSRGB(color), 1.0);
    return;
  }

  // uExtra1 = color cycle speed (cycles/sec). 0 = static, ~0.1 = gentle cycle.
  float t = fract(smoothVal / 64.0 + uTime * uExtra1);
  fragColor = vec4(linearToSRGB(samplePalette(t)), 1.0);
}
