#include <flutter/runtime_effect.glsl>

precision highp float;

// Fractal Art Gallery: one shared 2D renderer for self-similar and
// number-theoretic "fractalish" art motifs. Each catalog entry pins a motif
// through the hidden uArtVariant slot; uArtA..uArtC are the motif's three
// visible shape parameters (labels live in the Dart catalog).
//
//   0  XOR munching squares    v = (x XOR y) mod A             (A = modulus)
//   1  Kaliset                 z <- |z| / |z|^2 - (A, B)       (C = n-fold mirror)
//   2  Vogel phyllotaxis       seed k at r = s*sqrt(k), theta = k*A degrees
//   3  Superformula bloom      nested Gielis curves, m = A, n1 = B, n2 = n3 = C
//   4  Conformal spiral pack   exp() of a hexagonal disc lattice (Doyle-style)
//   5  Recursive star rosette  {n/2} star strapwork, n = A, recursive inner/tip copies
//   6  Prouhet quilt           (s_b(x) + s_b(y)) mod m, base b = B, m = A
//   7  T-square                corner squares at half scale, overlap depth
//   8  Lacunary series         f(z) = sum A^n z^(B^n): natural boundary on |z| = 1
//   9  Recursive ring circles  n tangent circles in a circle, recursively
//  10  Droste spiral           log(z) * (1 - i ln(A) / (2 pi)), periodic picture
//  11  Polygon whirl           nested n-gons (n = A), each at fraction B along edges
//  12  Pappus chain            arbelos chain circles, AC/AB = A
//  13  Mondrian subdivision    hashed recursive rectangle splits, stop chance A
//  14  Zone plate moire        cos(pi (i^2 + j^2) / B) on the integer lattice
//
// Uniform layout follows the escape-time contract (slots 0-9) with a custom tail.
uniform float uTime;            // 0
uniform vec2  uResolution;      // 1-2
uniform vec2  uCenter;          // 3-4
uniform float uZoom;            // 5
uniform float uIterations;      // 6
uniform float uBailout;         // 7
uniform float uColorScheme;     // 8
uniform float uTransparentBg;   // 9
uniform float uArtVariant;      // 10 (hidden, fixed per catalog entry)
uniform float uArtA;            // 11
uniform float uArtB;            // 12
uniform float uArtC;            // 13

out vec4 fragColor;

const float PI = 3.14159265358979;
const float TAU = 6.28318530717959;
const float DEG = 0.017453292519943295;

vec3 linearToSRGB(vec3 lin) {
  lin = clamp(lin, 0.0, 1.0);
  bvec3 cutoff = lessThan(lin, vec3(0.0031308));
  vec3 hi = 1.055 * pow(max(lin, vec3(0.0031308)), vec3(1.0 / 2.4)) - 0.055;
  vec3 lo = lin * 12.92;
  return mix(hi, lo, vec3(cutoff));
}

vec3 palette(float t, int scheme) {
  if (scheme == 0) return vec3(0.5+0.5*cos(TAU*(t+0.0)), 0.5+0.5*cos(TAU*(t+0.4)), 0.5+0.5*cos(TAU*(t+0.7)));
  if (scheme == 1) return vec3(0.5+0.5*cos(TAU*(t+0.5)), 0.5+0.5*cos(TAU*(t+0.3)), 0.5+0.5*cos(TAU*(t+0.0)));
  if (scheme == 2) return vec3(0.5+0.5*cos(TAU*(t+0.0)), 0.5+0.5*cos(TAU*(t+0.33)), 0.5+0.5*cos(TAU*(t+0.67)));
  if (scheme == 3) { float g = 0.5+0.5*cos(TAU*t); return vec3(g); }
  float s = float(scheme);
  vec3 a = 0.55+0.15*sin(vec3(1.0,2.0,3.0)*(0.37*s+0.1));
  vec3 b = 0.45+0.25*cos(vec3(1.7,2.3,2.9)*(0.29*s+0.2));
  vec3 c4 = 1.0+0.80*sin(vec3(0.8,1.3,1.7)*(0.11*s+0.3));
  vec3 d = fract(sin(vec3(12.9898,78.233,37.719)*(s+0.5))*43758.5453);
  return clamp(a+b*cos(TAU*(c4*t+d)), 0.0, 1.0);
}

vec2 rot(vec2 p, float a) {
  float c = cos(a), s = sin(a);
  return vec2(c*p.x - s*p.y, s*p.x + c*p.y);
}

// Fold p into the sector |angle| <= PI/n (n-fold dihedral symmetry).
vec2 polarFold(vec2 p, float n) {
  float sector = TAU / n;
  float a = atan(p.y, p.x);
  a = mod(a + 0.5*sector, sector) - 0.5*sector;
  a = abs(a);
  return length(p) * vec2(cos(a), sin(a));
}

// ── 0: XOR munching squares ──────────────────────────────────────────
// SkSL runtime effects have no integer bitwise operators, so XOR is built
// digit by digit: bit_k(x) != bit_k(y) contributes 2^k.
float xorBits(float x, float y) {
  float v = 0.0;
  float w = 1.0;
  for (int k = 0; k < 14; k++) {
    float bx = mod(floor(x / w), 2.0);
    float by = mod(floor(y / w), 2.0);
    v += abs(bx - by) * w;
    w *= 2.0;
  }
  return v;
}

vec4 xorSquares(vec2 p) {
  vec2 q = mod(floor(abs(p * 128.0)), 256.0);
  float m = max(2.0, floor(uArtA + 0.5));
  float v = xorBits(q.x, q.y);
  float r = mod(v, m);
  // The XOR value itself draws nested self-similar squares; residue zero
  // mod m picks out the Sierpinski-like skeleton on top.
  float edge = 1.0 - step(0.5, r);
  return vec4(v / 256.0, 0.3 + 0.7 * v / 255.0, edge, 1.0);
}

// ── 1: Kaliset ───────────────────────────────────────────────────────
vec4 kaliset(vec2 p, int iters) {
  float n = floor(uArtC + 0.5);
  if (n >= 2.0) p = polarFold(p, n);
  vec2 c = vec2(uArtA, uArtB);
  float acc = 0.0;
  float prev = 0.0;
  float trap = 1e9;
  for (int i = 0; i < 64; i++) {
    if (i >= iters) break;
    p = abs(p) / max(dot(p, p), 1e-6) - c;
    float l = length(p);
    acc += exp(-6.0 * abs(l - prev));
    trap = min(trap, abs(p.x * p.y));
    prev = l;
  }
  float t = acc / max(float(iters), 1.0);
  float glow = clamp(1.6 * t + 0.25 * exp(-12.0 * trap), 0.0, 1.0);
  return vec4(t * 1.8 + 0.1, glow, 0.0, 1.0);
}

// ── 2: Vogel phyllotaxis ─────────────────────────────────────────────
vec4 phyllotaxis(vec2 p) {
  float seeds = clamp(floor(uArtB + 0.5), 50.0, 3000.0);
  float angle = uArtA * DEG;
  float s = 0.46 / sqrt(seeds);
  float r = length(p);
  float k0 = (r / s) * (r / s);
  // Neighbouring seeds differ in index by Fibonacci numbers up to ~2*sqrt(k).
  float window = clamp(2.2 * sqrt(k0) + 6.0, 6.0, 90.0);
  float best = 1e9;
  float bestK = -1.0;
  for (int j = 0; j < 181; j++) {
    float k = floor(k0) + float(j) - 90.0;
    float dk = k - k0;
    if (dk > window || dk < -window) continue;
    if (k < 0.0 || k > seeds) continue;
    float th = k * angle;
    vec2 c = s * sqrt(k) * vec2(cos(th), sin(th));
    float d = length(p - c);
    if (d < best) { best = d; bestK = k; }
  }
  if (bestK < 0.0) return vec4(0.0);
  float radius = s * clamp(uArtC, 0.1, 1.0) * 0.62 * (0.6 + 0.4 * sqrt(bestK / seeds));
  float inside = 1.0 - smoothstep(radius * 0.85, radius, best);
  if (inside <= 0.0) return vec4(0.0);
  // Colour by the two leading parastichy families (mod 13 and mod 21).
  float t = mod(bestK, 21.0) / 21.0 + 0.5 * mod(bestK, 13.0) / 13.0;
  float shade = mix(0.55, 1.0, 1.0 - best / max(radius, 1e-6));
  return vec4(t, shade * inside, 0.0, 1.0);
}

// ── 3: Superformula bloom ────────────────────────────────────────────
float superformula(float th, float m, float n1, float n2) {
  float a = pow(abs(cos(m * th * 0.25)), n2);
  float b = pow(abs(sin(m * th * 0.25)), n2);
  return pow(max(a + b, 1e-6), -1.0 / n1);
}

vec4 superBloom(vec2 p, int iters) {
  float m = clamp(uArtA, 1.0, 24.0);
  float n1 = clamp(uArtB, 0.1, 20.0);
  float n2 = clamp(uArtC, 0.1, 20.0);
  int layers = int(clamp(float(iters), 1.0, 24.0));
  float count = 0.0;
  float line = 1e9;
  float scale = 1.0;
  for (int i = 0; i < 24; i++) {
    if (i >= layers) break;
    vec2 q = rot(p, float(i) * PI / m) / scale;
    float th = atan(q.y, q.x);
    float rr = superformula(th, m, n1, n2);
    rr = rr / max(1.0, superformula(0.0, m, n1, n2));
    float ratio = length(q) / (0.42 * rr);
    if (ratio < 1.0) count += 1.0;
    line = min(line, abs(ratio - 1.0) * scale);
    scale *= 0.78;
  }
  if (count < 0.5 && line > 0.02) return vec4(0.0);
  float stroke = 1.0 - smoothstep(0.0, 0.02, line);
  return vec4(count / float(layers) + 0.07 * stroke, mix(0.5, 1.0, stroke), 0.0, 1.0);
}

// ── 4: Conformal spiral packing ──────────────────────────────────────
vec4 spiralPacking(vec2 p) {
  float r = length(p);
  if (r < 1e-5) return vec4(0.0);
  vec2 w = vec2(log(r), atan(p.y, p.x));
  float mArms = floor(clamp(uArtA, 1.0, 30.0) + 0.5);
  float nArms = floor(clamp(uArtB, 0.0, 30.0) + 0.5);
  // Hexagonal lattice whose vector m*u + n*v is rotated onto (0, 2*pi), so
  // the exponential map closes it up into a spiral of tangent near-circles.
  vec2 u = vec2(1.0, 0.0);
  vec2 v = vec2(0.5, 0.8660254);
  vec2 T = mArms * u + nArms * v;
  float tl = length(T);
  float sc = TAU / tl;
  float ang = atan(T.y, T.x);
  // Lattice -> w: rotate by (pi/2 - ang) and scale by sc. Invert for w.
  vec2 q = rot(w, ang - 0.5 * PI) / sc;
  // Lattice coordinates in basis (u, v).
  float b = q.y / 0.8660254;
  float a = q.x - 0.5 * b;
  vec2 base = floor(vec2(a, b));
  float best = 1e9;
  vec2 bestCell = vec2(0.0);
  for (int i = 0; i < 2; i++) {
    for (int j = 0; j < 2; j++) {
      vec2 cell = base + vec2(float(i), float(j));
      vec2 c = cell.x * u + cell.y * v;
      float d = length(q - c);
      if (d < best) { best = d; bestCell = cell; }
    }
  }
  float rad = 0.5 * clamp(uArtC, 0.2, 1.0);
  float inside = 1.0 - smoothstep(rad * 0.92, rad, best);
  if (inside <= 0.0) return vec4(0.0);
  float t = mod(bestCell.x + 2.0 * bestCell.y, 3.0) / 3.0 + 0.05 * bestCell.x;
  float shade = mix(0.45, 1.0, 1.0 - best / rad);
  return vec4(t, shade * inside, 0.0, 1.0);
}

// ── 5: Recursive star rosette ────────────────────────────────────────
vec4 starRosette(vec2 p, int iters) {
  float n = floor(clamp(uArtA, 5.0, 16.0) + 0.5);
  float kIn = clamp(uArtB, 0.2, 0.6);
  float kTip = clamp(uArtC, 0.1, 0.5);
  int levels = int(clamp(float(iters), 1.0, 10.0));
  float scale = 1.0;
  float best = 1e9;
  float depth = 0.0;
  float bestDepth = 0.0;
  float sector = TAU / n;
  // Star {n/2}: chord from vertex angle 0 to vertex angle 2*sector.
  vec2 a0 = vec2(1.0, 0.0);
  vec2 a1 = vec2(cos(2.0 * sector), sin(2.0 * sector));
  vec2 dir = normalize(a1 - a0);
  vec2 nrm = vec2(-dir.y, dir.x);
  for (int i = 0; i < 10; i++) {
    if (i >= levels) break;
    vec2 q = polarFold(p, n);
    float dl = abs(dot(q - a0, nrm));
    float dc = abs(length(q) - 1.0);
    float d = min(dl, dc * 1.5) * scale;
    if (d < best) { best = d; bestDepth = depth; }
    if (length(q) < 0.62) {
      p = rot(p, PI / n) / kIn;
      scale *= kIn;
    } else {
      p = (q - vec2(1.0, 0.0)) / kTip;
      scale *= kTip;
    }
    depth += 1.0;
  }
  float width = 0.018;
  float stroke = 1.0 - smoothstep(width * 0.6, width, best);
  float halo = exp(-best * 40.0);
  if (stroke <= 0.0 && halo < 0.05) return vec4(0.0);
  return vec4(bestDepth / float(levels) + 0.1, max(stroke, 0.45 * halo), 0.0, 1.0);
}

// ── 6: Prouhet / generalized Thue-Morse quilt ────────────────────────
float digitSum(float x, float base) {
  float s = 0.0;
  for (int k = 0; k < 16; k++) {
    if (x < 1.0) break;
    s += mod(x, base);
    x = floor(x / base);
  }
  return s;
}

vec4 prouhetQuilt(vec2 p) {
  float m = max(2.0, floor(uArtA + 0.5));
  float base = clamp(floor(uArtB + 0.5), 2.0, 7.0);
  vec2 q = floor(abs(p * 12.0));
  float v = mod(digitSum(q.x, base) + digitSum(q.y, base), m);
  // Coarser scales add a soft self-similar wash on top of the crisp parity.
  float wash = 0.0;
  float w = 0.5;
  vec2 c = q;
  for (int k = 0; k < 4; k++) {
    c = floor(c / base);
    wash += w * mod(digitSum(c.x, base) + digitSum(c.y, base), m) / m;
    w *= 0.5;
  }
  float t = 0.45 * v / m + 0.8 * wash;
  return vec4(t, mix(0.35, 1.0, v / max(m - 1.0, 1.0)), 0.0, 1.0);
}

// ── 7: T-square ──────────────────────────────────────────────────────
vec4 tSquare(vec2 p, int iters) {
  int levels = int(clamp(float(iters), 1.0, 14.0));
  float k = clamp(uArtA, 0.3, 0.6);
  float count = 0.0;
  float scale = 1.0;
  float edge = 1e9;
  p *= 1.25;
  for (int i = 0; i < 14; i++) {
    if (i >= levels) break;
    vec2 d = abs(p) - vec2(0.5);
    float box = max(d.x, d.y);
    if (box < 0.0) count += 1.0;
    edge = min(edge, abs(box) * scale);
    p = abs(p) - vec2(0.5);
    p /= k;
    scale *= k;
  }
  if (count < 0.5) return vec4(0.0);
  float line = 1.0 - smoothstep(0.0, 0.004, edge);
  return vec4(count / float(levels), mix(0.75, 1.0, line) * (0.5 + 0.5 * count / float(levels)), 0.0, 1.0);
}

// ── 8: Lacunary series ───────────────────────────────────────────────
vec2 cmul(vec2 a, vec2 b) { return vec2(a.x*b.x - a.y*b.y, a.x*b.y + a.y*b.x); }

vec4 lacunary(vec2 p, int iters) {
  float a = clamp(uArtA, 0.2, 1.0);
  float kPow = floor(clamp(uArtB, 2.0, 4.0) + 0.5);
  int terms = int(clamp(float(iters), 1.0, 18.0));
  vec2 z = p * 1.15;
  vec2 w = z;
  vec2 f = vec2(0.0);
  float coef = 1.0;
  for (int n = 0; n < 18; n++) {
    if (n >= terms) break;
    f += coef * w;
    coef *= a;
    // w <- w^k for k in {2, 3, 4}: the exponents k^n grow geometrically.
    vec2 w2 = cmul(w, w);
    if (kPow > 3.5) w = cmul(w2, w2);
    else if (kPow > 2.5) w = cmul(w2, w);
    else w = w2;
    if (dot(w, w) > 1e12) break;
  }
  // Hadamard gap theorem: the series diverges for |z| > 1 and the unit circle
  // is a natural boundary, so nothing is drawn outside it.
  if (length(z) > 1.0) return vec4(0.0);
  float mag = length(f);
  float hue = atan(f.y, f.x) / TAU + 0.5;
  float rings = fract(log2(max(mag, 1e-6)) * 1.5);
  float shade = 0.55 + 0.45 * smoothstep(0.0, 0.25, rings) * (1.0 - smoothstep(0.75, 1.0, rings));
  float vignette = 1.0 - smoothstep(0.985, 1.0, length(z)) * 0.6;
  return vec4(hue, shade * vignette, 0.0, 1.0);
}

// ── 9: Recursive ring circles ────────────────────────────────────────
vec4 ringCircles(vec2 p, int iters) {
  float n = floor(clamp(uArtA, 3.0, 12.0) + 0.5);
  float twist = uArtB;
  float sn = sin(PI / n);
  float r = sn / (1.0 + sn);
  float rc = 1.0 - 2.0 * r;
  int levels = int(clamp(float(iters), 1.0, 12.0));
  p *= 1.05;
  if (length(p) > 1.0) return vec4(0.0);
  float scale = 1.0;
  float depth = 0.0;
  float edge = abs(length(p) - 1.0);
  for (int i = 0; i < 12; i++) {
    if (i >= levels) break;
    if (rc > 0.0 && length(p) < rc) {
      p = rot(p, twist * PI / n) / rc;
      scale *= rc;
    } else {
      vec2 q = polarFold(p, n);
      vec2 c = vec2(1.0 - r, 0.0);
      if (length(q - c) > r) break;
      p = rot(q - c, twist * PI / n) / r;
      scale *= r;
    }
    depth += 1.0;
    edge = min(edge, abs(length(p) - 1.0) * scale);
  }
  float line = 1.0 - smoothstep(0.0, 0.006, edge);
  float t = depth / float(levels);
  return vec4(t, mix(0.35 + 0.5 * t, 1.0, line), 0.0, 1.0);
}

// ── 10: Droste spiral ────────────────────────────────────────────────
// Escher's "Print Gallery" map: in w = log z the self-similar picture is
// periodic under w -> w + ln S and w -> w + 2 pi i. Multiplying w by
// beta = 1 - i ln S / (2 pi) sends one turn (2 pi i) to ln S + 2 pi i, one
// picture period plus one turn, so the branch cut of log closes seamlessly and
// the stack of rescaled copies becomes a single continuous spiral.
// beta = e^{-ia} / cos(a) with tan(a) = ln S / (2 pi).
vec4 drosteSpiral(vec2 p) {
  float S = clamp(uArtA, 1.5, 16.0);
  float lnS = log(S);
  float r = length(p);
  if (r < 1e-6) return vec4(0.0);
  vec2 w = vec2(log(r), atan(p.y, p.x));
  float a = atan(lnS / TAU);
  vec2 w2 = rot(w, -a) / cos(a);
  // Fold the radial log coordinate into one period [0, ln S) of the picture.
  float u = mod(w2.x, lnS);
  // The picture must repeat exactly when u wraps from ln S back to 0, so it
  // is drawn in the periodic coordinates (u / ln S, angle) rather than in z.
  float v = mod(w2.y, TAU) / TAU;
  float checker = mod(floor(u / lnS * 4.0) + floor(v * 24.0), 2.0);
  float frame = 1.0 - smoothstep(0.0, 0.03 * lnS, min(u, lnS - u));
  float t = u / lnS;
  return vec4(t + 0.25 * checker, mix(0.45 + 0.45 * checker, 1.0, frame), frame, 1.0);
}

// ── 11: Polygon whirl ────────────────────────────────────────────────
// Inscribing a regular n-gon at fraction t along each edge scales it by
// s = |(1-t) + t e^{2 pi i/n}| and turns it by arg of the same number, so
// level k is the base polygon scaled by s^k and turned by k*theta.
vec4 polygonWhirl(vec2 p, int iters) {
  float n = floor(clamp(uArtA, 3.0, 12.0) + 0.5);
  float t = clamp(uArtB, 0.01, 0.5);
  vec2 step1 = vec2(1.0 - t, 0.0) + t * vec2(cos(TAU / n), sin(TAU / n));
  float s = length(step1);
  float theta = atan(step1.y, step1.x);
  float apothem = cos(PI / n);
  int levels = int(clamp(float(iters), 1.0, 120.0));
  float scale = 1.0;
  float edge = 1e9;
  float depth = 0.0;
  p *= 1.05;
  for (int k = 0; k < 120; k++) {
    if (k >= levels) break;
    vec2 q = rot(p, -float(k) * theta) / scale;
    // Rotate so an edge midpoint sits on +x, then fold into one sector.
    vec2 f = polarFold(rot(q, PI / n), n);
    float d = f.x - apothem;
    if (d < 0.0) depth += 1.0;
    edge = min(edge, abs(d) * scale);
    scale *= s;
  }
  if (depth < 0.5) return vec4(0.0);
  float line = 1.0 - smoothstep(0.0, 0.003, edge);
  float band = mod(depth, 2.0);
  return vec4(depth / float(levels), mix(0.45 + 0.4 * band, 1.0, line), line, 1.0);
}

// ── 12: Pappus chain ─────────────────────────────────────────────────
// Arbelos on AB = [0, 1] with AC = r. Chain circle n (Pappus, c. 320 AD):
// centre (r(1+r) / 2D, n r(1-r) / D), radius r(1-r) / 2D, D = n^2 (1-r)^2 + r.
vec4 pappusChain(vec2 p, int iters) {
  float r = clamp(uArtA, 0.1, 0.9);
  p = p * 1.1 + vec2(0.5, 0.0);
  // Inside the big semicircle's disc and outside both small discs.
  float big = length(p - vec2(0.5, 0.0)) - 0.5;
  float left = length(p - vec2(0.5 * r, 0.0)) - 0.5 * r;
  float right = length(p - vec2(0.5 * (1.0 + r), 0.0)) - 0.5 * (1.0 - r);
  float edge = min(abs(big), min(abs(left), abs(right)));
  int count = int(clamp(float(iters), 1.0, 120.0));
  float best = 1e9;
  float bestN = -1.0;
  for (int i = 0; i < 241; i++) {
    float n = float(i - 120);
    if (abs(n) > float(count)) continue;
    float D = n * n * (1.0 - r) * (1.0 - r) + r;
    vec2 c = vec2(r * (1.0 + r) / (2.0 * D), n * r * (1.0 - r) / D);
    float rad = r * (1.0 - r) / (2.0 * D);
    if (n == 0.0) continue;
    float d = length(p - c) - rad;
    if (d < best) { best = d; bestN = n; }
  }
  edge = min(edge, abs(best));
  float line = 1.0 - smoothstep(0.0, 0.0025, edge);
  if (best < 0.0) {
    float t = abs(bestN) / 12.0 + (bestN < 0.0 ? 0.5 : 0.0);
    return vec4(t, mix(0.85, 1.0, line), line, 1.0);
  }
  bool arbelos = big < 0.0 && left > 0.0 && right > 0.0;
  if (arbelos) return vec4(0.05, mix(0.22, 1.0, line), line, 1.0);
  if (line > 0.0) return vec4(0.0, line, line, 1.0);
  if (big < 0.0) return vec4(0.6 + 0.1 * step(0.0, -left), 0.35, 0.0, 1.0);
  return vec4(0.0);
}

// ── 13: Mondrian subdivision ─────────────────────────────────────────
float hash1(vec2 v) {
  return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453);
}

vec4 mondrian(vec2 p, int iters) {
  float stopChance = clamp(uArtA, 0.0, 0.6);
  float seed = floor(uArtB + 0.5);
  int levels = int(clamp(float(iters), 1.0, 14.0));
  vec2 tile = floor(p + 0.5);
  vec2 lo = tile - 0.5;
  vec2 hi = tile + 0.5;
  vec2 id = tile * 17.0 + vec2(seed, 3.0 * seed);
  float depth = 0.0;
  for (int i = 0; i < 14; i++) {
    if (i >= levels) break;
    float h = hash1(id);
    if (i > 1 && h < stopChance) break;
    float split = 0.3 + 0.4 * hash1(id + 7.1);
    vec2 size = hi - lo;
    // Split the longer side, so cells stay roughly square on average.
    if (size.x >= size.y) {
      float x = lo.x + split * size.x;
      if (p.x < x) { hi.x = x; id = id * 1.31 + vec2(1.0, 0.0); }
      else { lo.x = x; id = id * 1.31 + vec2(2.0, 0.0); }
    } else {
      float y = lo.y + split * size.y;
      if (p.y < y) { hi.y = y; id = id * 1.31 + vec2(0.0, 1.0); }
      else { lo.y = y; id = id * 1.31 + vec2(0.0, 2.0); }
    }
    depth += 1.0;
  }
  vec2 inset = min(p - lo, hi - p);
  float border = min(inset.x, inset.y);
  float line = 0.006 * (1.0 + 0.5 * step(depth, 2.0));
  if (border < line) return vec4(0.0, 0.0, 0.0, 1.0);
  float c = hash1(id + 3.7);
  // White canvas: main() mixes toward white by 0.35 * z, so z = 1/0.35.
  if (c < 0.62) return vec4(0.0, 1.0, 2.857143, 1.0);
  return vec4(c * 3.0, 1.0, 0.0, 1.0);
}

// ── 14: Zone plate moire ─────────────────────────────────────────────
// The chirp cos(pi (i^2 + j^2) / M) sampled on integers is periodic with
// period M in i and j (up to a sign for odd M), so the lattice shows a grid
// of replicated zone plates: a discrete Gauss-sum picture.
vec4 zonePlate(vec2 p) {
  float N = clamp(floor(uArtA + 0.5), 50.0, 1200.0);
  float M = clamp(floor(uArtB + 0.5), 8.0, 2000.0);
  vec2 ij = floor(p * N);
  // Reduce i^2 + j^2 exactly modulo 2M before the cosine (float32 is exact
  // for these integer magnitudes).
  float i = mod(ij.x, 2.0 * M);
  float j = mod(ij.y, 2.0 * M);
  float k = mod(i * i + j * j, 2.0 * M);
  float v = 0.5 + 0.5 * cos(PI * k / M);
  return vec4(0.08 + 0.5 * k / (2.0 * M), 0.15 + 0.85 * v, 0.0, 1.0);
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  float scale = min(uResolution.x, uResolution.y);
  vec2 uv = (fragCoord - 0.5 * uResolution) / max(1.0, scale);
  vec2 p = uv / max(0.000001, uZoom) + uCenter;
  p.y = -p.y;

  int variant = int(floor(uArtVariant + 0.5));
  int iters = int(clamp(uIterations, 1.0, 500.0));
  int schemeInt = int(uColorScheme);

  // Each motif returns (palette t, brightness, edge flag, coverage).
  vec4 m;
  if (variant == 0) m = xorSquares(p);
  else if (variant == 1) m = kaliset(p, iters);
  else if (variant == 2) m = phyllotaxis(p);
  else if (variant == 3) m = superBloom(p, iters);
  else if (variant == 4) m = spiralPacking(p);
  else if (variant == 5) m = starRosette(p, iters);
  else if (variant == 6) m = prouhetQuilt(p);
  else if (variant == 7) m = tSquare(p, iters);
  else if (variant == 8) m = lacunary(p, iters);
  else if (variant == 9) m = ringCircles(p, iters);
  else if (variant == 10) m = drosteSpiral(p);
  else if (variant == 11) m = polygonWhirl(p, iters);
  else if (variant == 12) m = pappusChain(p, iters);
  else if (variant == 13) m = mondrian(p, iters);
  else m = zonePlate(p);

  if (m.w <= 0.0) {
    fragColor = (uTransparentBg > 0.5) ? vec4(0.0) : vec4(0.0, 0.0, 0.0, 1.0);
    return;
  }

  int pal = schemeInt >= 50 ? (schemeInt - 50) - ((schemeInt - 50) / 4) * 4 : schemeInt;
  vec3 col = palette(fract(m.x + uTime * 0.0001), pal) * clamp(m.y, 0.0, 1.0);
  // m.z up to 1/0.35 lets a motif ask for pure white (Mondrian canvas).
  col = mix(col, vec3(1.0), clamp(0.35 * m.z, 0.0, 1.0));
  fragColor = vec4(linearToSRGB(col), 1.0);
}
