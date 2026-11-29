#include <flutter/runtime_effect.glsl>

precision highp float;

uniform float uTime;
uniform vec2  uResolution;
uniform vec2  uMousePos;
uniform float uZoom;
uniform vec3  uRotation;
uniform float uPower;
uniform float uIterations;
uniform float uSteps;
uniform float uBailout;
uniform float uColorScheme;
uniform float uFractalType;
uniform float uTransparentBg;

out vec4 fragColor;

vec3 linearToSRGB(vec3 lin) {
  lin = clamp(lin, 0.0, 1.0);
  bvec3 cutoff = lessThan(lin, vec3(0.0031308));
  vec3 hi = 1.055 * pow(max(lin, vec3(0.0031308)), vec3(1.0 / 2.4)) - 0.055;
  vec3 lo = lin * 12.92;
  return mix(hi, lo, vec3(cutoff));
}

mat3 rotationMatrix(vec3 a) {
  float cx = cos(a.x), sx = sin(a.x);
  float cy = cos(a.y), sy = sin(a.y);
  float cz = cos(a.z), sz = sin(a.z);
  return mat3(
    cy * cz, sx * sy * cz - cx * sz, cx * sy * cz + sx * sz,
    cy * sz, sx * sy * sz + cx * cz, cx * sy * sz - sx * cz,
    -sy,     sx * cy,                cx * cy
  );
}

vec3 palette(float t, float scheme) {
  float s = mod(scheme, 8.0);
  vec3 a = vec3(0.5);
  vec3 b = vec3(0.5);
  vec3 c = vec3(1.0);
  vec3 d = vec3(0.00, 0.33, 0.67);
  if (s < 1.0) { a = vec3(0.45, 0.20, 0.05); b = vec3(0.45, 0.30, 0.12); c = vec3(1.0, 0.75, 0.35); d = vec3(0.0, 0.16, 0.28); }
  else if (s < 2.0) { a = vec3(0.05, 0.18, 0.32); b = vec3(0.15, 0.30, 0.40); c = vec3(0.8, 0.9, 1.0); d = vec3(0.0, 0.12, 0.27); }
  else if (s < 3.0) { a = vec3(0.08, 0.06, 0.22); b = vec3(0.38, 0.22, 0.48); c = vec3(1.0, 0.8, 0.6); d = vec3(0.58, 0.22, 0.08); }
  else if (s < 4.0) { a = vec3(0.46); b = vec3(0.42); c = vec3(1.0); d = vec3(0.0); }
  return a + b * cos(6.28318 * (c * t + d));
}

// Sphere-inversion packing (fold into a unit cell, invert in a sphere), clipped
// to a ball. Unlike a min over shrinking spheres, this is a true distance bound:
// it converges as iterations rise, so a few iterations and a bounded march are
// enough. Measured on the CPU at the default view: about 40 fold iterations per
// pixel, against 828 for the old estimator, which hung Adreno 610 GPUs.
const int MAX_PACKING_ITERATIONS = 8;
const float PACKING_RADIUS = 3.2;

float apollonianDE(vec3 pos) {
  // Packing Scale 1.35..2.85 maps to inversion strength 1.0..1.3.
  float s = 1.0 + 0.2 * (clamp(uPower, 1.35, 2.85) - 1.35);
  int maxIter = int(clamp(uIterations, 3.0, float(MAX_PACKING_ITERATIONS)));
  int variant = int(mod(uFractalType, 4.0));

  vec3 p = pos;
  if (variant == 1) {
    // Tetrahedral: the same lattice seen along a body diagonal.
    p.xy = mat2(0.8660254, 0.5, -0.5, 0.8660254) * p.xy;
    p.yz = mat2(0.8164966, 0.5773503, -0.5773503, 0.8164966) * p.yz;
  } else if (variant == 3) {
    // Pearl Drift: the lattice slides slowly with time.
    float o = 0.35 + 0.08 * sin(uTime * 0.00025);
    p += o * vec3(1.0, 0.7, 0.4);
  }

  float scale = 1.0;
  for (int i = 0; i < MAX_PACKING_ITERATIONS; i++) {
    if (i >= maxIter) break;
    p = -1.0 + 2.0 * fract(0.5 * p + 0.5);
    float k = s / max(dot(p, p), 1e-6);
    p *= k;
    scale *= k;
  }

  float d;
  if (variant == 2) {
    // Cubic Voids: box-shaped cells instead of spheres.
    vec3 q = abs(p);
    d = 0.25 * (max(q.x, max(q.y, q.z)) - 0.75) / scale;
  } else {
    d = 0.25 * (length(p) - 0.9) / scale;
  }
  return max(d, length(pos) - PACKING_RADIUS);
}

float apollonianColor(vec3 pos) {
  return 0.35 * length(pos) + 0.15 * pos.y;
}

vec3 normalAt(vec3 p, float t) {
  // Tetrahedral differences: four estimator calls instead of six.
  float e = 0.001 * max(t, 0.05);
  vec2 k = vec2(1.0, -1.0);
  return normalize(
    k.xyy * apollonianDE(p + k.xyy * e) +
    k.yyx * apollonianDE(p + k.yyx * e) +
    k.yxy * apollonianDE(p + k.yxy * e) +
    k.xxx * apollonianDE(p + k.xxx * e));
}

// Marches only inside the bounding ball; returns (hit position, step) or w < 0.
vec4 march(vec3 ro, vec3 rd, out float tHit) {
  tHit = 0.0;
  float b = dot(ro, rd);
  float h = b * b - (dot(ro, ro) - PACKING_RADIUS * PACKING_RADIUS);
  if (h < 0.0) return vec4(0.0, 0.0, 0.0, -1.0);
  h = sqrt(h);
  float t = max(-b - h, 0.0);
  float tExit = -b + h;
  int maxSteps = int(clamp(uSteps, 20.0, 200.0));
  for (int i = 0; i < 200; i++) {
    if (i >= maxSteps) break;
    vec3 p = ro + rd * t;
    float d = apollonianDE(p);
    if (d < max(0.003 * t, 1e-4)) {
      tHit = t;
      return vec4(p, float(i));
    }
    t += d;
    if (t > tExit) break;
  }
  return vec4(0.0, 0.0, 0.0, -1.0);
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = (fragCoord - 0.5 * uResolution) * 2.0 / max(uResolution.y, 1.0);

  vec3 target = vec3(uMousePos, 0.0);
  mat3 rot = rotationMatrix(uRotation);
  vec3 ro = target + rot * vec3(0.0, 0.0, 3.8 / max(uZoom, 0.1));
  vec3 forward = normalize(target - ro);
  vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), forward));
  vec3 up = cross(forward, right);
  vec3 rd = normalize(forward + uv.x * right + uv.y * up);

  float tHit;
  vec4 hit = march(ro, rd, tHit);
  vec3 color;
  float alpha = 1.0;

  if (hit.w >= 0.0) {
    vec3 n = normalAt(hit.xyz, tHit);
    vec3 view = normalize(ro - hit.xyz);
    vec3 light1 = normalize(vec3(3.5, 4.0, 2.8) - hit.xyz);
    vec3 light2 = normalize(vec3(-3.0, -1.5, -2.0) - hit.xyz);
    float diff = max(dot(n, light1), 0.0) + 0.28 * max(dot(n, light2), 0.0);
    float spec = pow(max(dot(n, normalize(light1 + view)), 0.0), 64.0);
    float t = fract(apollonianColor(hit.xyz) + hit.w / max(uSteps, 1.0));
    vec3 base = palette(t, uColorScheme);
    float occlusion = 1.0 - clamp(hit.w / max(uSteps, 1.0), 0.0, 1.0);
    color = base * (0.10 + 0.78 * diff) * occlusion + vec3(1.0, 0.92, 0.78) * spec * 0.45;
    color = mix(vec3(0.015, 0.015, 0.028), color, exp(-0.08 * length(hit.xyz - ro)));
  } else {
    color = mix(vec3(0.01, 0.01, 0.02), vec3(0.04, 0.045, 0.08), uv.y * 0.5 + 0.5);
    alpha = uTransparentBg > 0.5 ? 0.0 : 1.0;
  }

  fragColor = vec4(linearToSRGB(color), alpha);
}
