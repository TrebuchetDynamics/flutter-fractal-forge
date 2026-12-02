#include <flutter/runtime_effect.glsl>

precision highp float;

// Fractal Sculpture Gallery: one shared ray-marched renderer for recursive
// 3D sculptures. Each catalog entry pins its sculpture through uFractalType
// (slot 14, hidden in the UI); uPower is the sculpture's one shape control.
//
//   0  Sphereflake          6-fold recursive spheres, child ratio 1/uPower
//   1  Cube flake           same recursion with cubes (3D quadratic-Koch bloom)
//   2  Icosahedral KIFS     H3 mirror folds, scale toward the icosahedron vertex
//   3  Dodecahedral KIFS    H3 mirror folds, scale toward the dodecahedron vertex
//   4  Icosidodecahedral    H3 mirror folds, scale toward the edge midpoint
//   5  Mosely snowflake     3x3x3 cube subdivision keeping the 18 face+edge cells
//   6  Mosely heavier       removes only the 8 corners (19 cells)
//   7  Ring of rings        uPower rings threaded on every ring, recursively
//   8  Branching tree       4-way KIFS tree, branch angle uPower degrees
//   9  Ridged mountains     ridged fBm heightfield, roughness uPower
//  10  Octahedron flake     octahedra sprouting from every vertex, ratio 1/uPower
//  11  Seashell horn        log-spiral of spheres, growth uPower per chamber
//  12  Inverted Menger      Menger sponge under sphere inversion
//  13  Menger geode         Menger sponge cut by a sphere, uPower = cut radius
//  14  Recursive pagoda     twisted slab spawning 4 towers, twist uPower degrees
//  15  Pythagoras cube tree four tilted half-size cubes per cube, tilt uPower
//  16  Coiled coil          coil on a coil on a ring, uPower turns per turn
//  17  Recursive cube frame box frames on every corner, ratio uPower
//  18  Snow crystal         six-fold dendrite plate, branch point uPower
//  19  Recursive aqueduct   arch tiers, uPower times more arches per tier
//  20  Puzzle ball          concentric pierced shells, window angle uPower
//
// Uniform layout matches the shared Raymarched3D contract.
uniform float uTime;          // 0
uniform vec2  uResolution;    // 1-2
uniform vec2  uMousePos;      // 3-4, shared camera pan target
uniform float uZoom;          // 5
uniform vec3  uRotation;      // 6-8
uniform float uPower;         // 9   per-sculpture shape control
uniform float uIterations;    // 10
uniform float uSteps;         // 11
uniform float uBailout;       // 12
uniform float uColorScheme;   // 13
uniform float uFractalType;   // 14  sculpture id (fixed per catalog entry)
uniform float uTransparentBg; // 15

out vec4 fragColor;

const float PI = 3.14159265358979;

vec3 linearToSRGB(vec3 lin) {
    lin = clamp(lin, 0.0, 1.0);
    bvec3 cutoff = lessThan(lin, vec3(0.0031308));
    vec3 hi = 1.055 * pow(max(lin, vec3(0.0031308)), vec3(1.0 / 2.4)) - 0.055;
    vec3 lo = lin * 12.92;
    return mix(hi, lo, vec3(cutoff));
}

mat3 rotationMatrix(vec3 angles) {
    float cx = cos(angles.x), sx = sin(angles.x);
    float cy = cos(angles.y), sy = sin(angles.y);
    float cz = cos(angles.z), sz = sin(angles.z);
    return mat3(
        cy * cz, sx * sy * cz - cx * sz, cx * sy * cz + sx * sz,
        cy * sz, sx * sy * sz + cx * cz, cx * sy * sz - sx * cz,
        -sy,     sx * cy,                cx * cy
    );
}

vec2 rot2(vec2 p, float a) {
    float c = cos(a), s = sin(a);
    return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

float boxSDF(vec3 p, float h) {
    vec3 q = abs(p) - vec3(h);
    return length(max(q, vec3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

float boxSDF3(vec3 p, vec3 h) {
    vec3 q = abs(p) - h;
    return length(max(q, vec3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// Orbit trap used for colouring; written by the active distance estimator.
float gTrap = 0.0;

// Sort |p| so that p.x >= p.y >= p.z >= 0 (octahedral fundamental domain).
vec3 octaFold(vec3 p) {
    p = abs(p);
    if (p.x < p.y) p.xy = p.yx;
    if (p.x < p.z) p.xz = p.zx;
    if (p.y < p.z) p.yz = p.zy;
    return p;
}

float octaSDF(vec3 p, float r) {
    return (abs(p.x) + abs(p.y) + abs(p.z) - r) * 0.57735027;
}

float flakeShape(vec3 p, int shape) {
    if (shape == 1) return boxSDF(p, 0.7);
    if (shape == 2) return octaSDF(p, 1.0);
    return length(p) - 1.0;
}

// ── 0/1/10: flakes ──────────────────────────────────────────────────────
// Parent of radius 1; after the octahedral fold the nearest child sits on
// +x at distance 1 + k with radius k. Only the nearest branch is followed,
// which keeps the bound conservative because the other children are farther.
// Octahedra touch vertex to vertex: the child centre is at 1 + k on +x.
float flakeDE(vec3 p, int iters, int shape) {
    float k = 1.0 / clamp(uPower, 2.0, 5.0);
    float s = 1.0;
    float d = flakeShape(p, shape);
    float reach = shape == 1 ? 0.7 + 0.7 * k : 1.0 + k;
    float depth = 0.0;
    for (int i = 0; i < 12; i++) {
        if (i >= iters) break;
        p = octaFold(p);
        p -= vec3(reach, 0.0, 0.0);
        p /= k;
        s *= k;
        float di = flakeShape(p, shape) * s;
        if (di < d) { d = di; depth = float(i + 1); }
    }
    gTrap = depth / max(float(iters), 1.0);
    return d;
}

// ── 2/3/4: H3 (icosahedral) KIFS ─────────────────────────────────────
// Knighty's polyhedral fold for the <2,3,5> reflection group: five rounds of
// two axis mirrors plus one oblique mirror reach the fundamental triangle
// whose corners pab, pbc, pca are vertices of the icosahedron, dodecahedron
// and icosidodecahedron.
vec3 h3Fold(vec3 p) {
    float cospin = cos(PI / 5.0);
    float scospin = sqrt(0.75 - cospin * cospin);
    vec3 nc = vec3(-0.5, -cospin, scospin);
    for (int i = 0; i < 5; i++) {
        p.xy = abs(p.xy);
        p -= 2.0 * min(0.0, dot(p, nc)) * nc;
    }
    return p;
}

float h3KifsDE(vec3 p, int iters, int corner) {
    float cospin = cos(PI / 5.0);
    float scospin = sqrt(0.75 - cospin * cospin);
    vec3 pab = vec3(0.0, 0.0, 1.0);
    vec3 pbc = normalize(vec3(scospin, 0.0, 0.5));
    vec3 pca = normalize(vec3(0.0, scospin, cospin));
    vec3 c = corner == 0 ? pab : (corner == 1 ? pbc : pca);
    float scale = clamp(uPower, 1.5, 3.5);
    float s = 1.0;
    float trap = 1e9;
    for (int i = 0; i < 14; i++) {
        if (i >= iters) break;
        p = h3Fold(p);
        p = p * scale - c * (scale - 1.0);
        s *= scale;
        trap = min(trap, dot(p, p));
    }
    gTrap = clamp(sqrt(trap) * 0.5, 0.0, 1.0);
    return (length(p) - 1.2) / s;
}

// ── 5/6/12/13: 3x3x3 cube subdivisions ──────────────────────────────
// Unit cube [-1,1]^3 split into 3x3x3 cells. After the octahedral fold the
// number of "side" coordinates k (|x| > 1/3) classifies a cell: k = 0 centre,
// 1 face, 2 edge, 3 corner.
//   mode 0  Mosely snowflake (lighter): remove centre + 8 corners, keep 18
//   mode 1  Mosely snowflake (heavier): remove the 8 corners, keep 19
//   mode 2  Menger sponge: remove centre + 6 faces, keep 20
// Removed cells are carved as holes, max(solid, -hole), and the recursion
// continues inside the nearest kept cell, as in the classic Menger estimator.
float cubeSubdivisionDE(vec3 p, int iters, int mode) {
    float d = boxSDF(p, 1.0);
    float s = 1.0;
    float depth = 0.0;
    float third = 1.0 / 3.0;
    // Outer holes sit flush with the cell face, where max(solid, -hole)
    // would be exactly 0 and stop the ray; push them slightly outward.
    float grow = 0.03;
    for (int i = 0; i < 8; i++) {
        if (i >= iters) break;
        p = octaFold(p);
        float cornerHole = boxSDF(p - vec3(2.0 * third + grow), third + grow);
        float centreHole = boxSDF(p, third);
        float faceHole = boxSDF3(p - vec3(2.0 * third + grow, 0.0, 0.0),
                                 vec3(third + grow, third, third));
        float hole = mode == 0 ? min(centreHole, cornerHole)
                   : (mode == 1 ? cornerHole : min(centreHole, faceHole));
        hole *= s;
        if (-hole > d) { d = -hole; depth = float(i + 1); }
        vec3 side = step(vec3(third), p);
        float k = side.x + side.y + side.z;
        if (mode == 2) {
            if (k < 2.0) side = vec3(1.0, 1.0, 0.0);
        } else {
            if (k > 2.5) side.z = 0.0;
            if (mode == 0 && k < 0.5) side.x = 1.0;
        }
        p = (p - side * (2.0 * third)) * 3.0;
        s /= 3.0;
    }
    gTrap = depth / max(float(iters), 1.0);
    return d;
}

// Sphere inversion of a Menger sponge placed beside the inversion centre:
// q = pc * R^2 / |pc|^2 - offset. The sponge lies at distance 1.2..3.2 from
// the centre, so its image is bounded (|pc| in 0.78..2.08) and every face
// becomes a spherical cap. The map's local scale is R^2 / |pc|^2, so a
// distance d at q is about d * |pc|^2 / R^2 at p; 0.6 keeps the march safe
// across the varying scale. pc recentres the image on the origin.
float invertedMengerDE(vec3 p, int iters) {
    float r2 = 2.5;
    vec3 pc = p + vec3(0.0, 0.0, 1.3);
    float pp = max(dot(pc, pc), 1e-6);
    vec3 q = pc * (r2 / pp) - vec3(0.0, 0.0, 2.2);
    return 0.6 * cubeSubdivisionDE(q, iters, 2) * pp / r2;
}

float mengerGeodeDE(vec3 p, int iters) {
    float cut = clamp(uPower, 0.8, 1.7);
    float sponge = cubeSubdivisionDE(p, iters, 2);
    return max(sponge, length(p) - cut);
}

// ── 11: Seashell horn ────────────────────────────────────────────────
// Chamber k sits on a conical log-spiral: radius a*g^k, angle k*phi,
// height -b*a*g^k, with sphere radius c*a*g^k. Because the distance from the
// apex grows monotonically with k, only chambers near
// k0 = log(|p| / (a*sqrt(1+b^2))) / log(g) can be nearest.
float seashellDE(vec3 p, int iters) {
    float g = clamp(uPower, 1.03, 1.2);
    float lg = log(g);
    float phi = 0.42;
    float a = 0.015;
    float b = 0.9;
    float c = 0.44;
    float kMax = floor(log(1.15 / a) / lg);
    // Work relative to the apex, which sits above the opening.
    p.y -= 0.55;
    float k0 = log(max(length(p), 1e-4) / (a * sqrt(1.0 + b * b))) / lg;
    float d = 1e9;
    float bestK = 0.0;
    for (int j = -5; j <= 5; j++) {
        float k = clamp(floor(k0) + float(j), 0.0, kMax);
        float r = a * pow(g, k);
        vec3 centre = vec3(r * cos(k * phi), -b * r, r * sin(k * phi));
        float di = length(p - centre) - c * r;
        if (di < d) { d = di; bestK = k; }
    }
    // Growth lines: shade every chamber, stronger every 8th.
    gTrap = fract(bestK / 8.0);
    return d * 0.8;
}

// ── 14: Recursive pagoda ─────────────────────────────────────────────
float pagodaDE(vec3 p, int iters) {
    float twist = clamp(uPower, 0.0, 45.0) * PI / 180.0;
    float s = 1.0;
    p.y += 0.9;
    float d = 1e9;
    float depth = 0.0;
    for (int i = 0; i < 8; i++) {
        if (i >= iters) break;
        float slab = boxSDF3(p - vec3(0.0, 0.12, 0.0), vec3(1.0, 0.12, 1.0)) * s;
        float post = boxSDF3(p - vec3(0.0, 0.5, 0.0), vec3(0.18, 0.3, 0.18)) * s;
        float di = min(slab, post);
        if (di < d) { d = di; depth = float(i); }
        // Four child towers (scale 0.4) stand apart on the slab's quadrants, twisted.
        p.y -= 0.8;
        p.xz = abs(p.xz) - vec2(0.58);
        p.xz = rot2(p.xz, twist);
        p /= 0.4;
        s *= 0.4;
    }
    gTrap = depth / max(float(iters), 1.0);
    return d;
}

// ── 7: Ring of rings ─────────────────────────────────────────────────
float torusSDF(vec3 p, float R, float r) {
    return length(vec2(length(p.xy) - R, p.z)) - r;
}

float ringsDE(vec3 p, int iters) {
    float n = floor(clamp(uPower, 3.0, 16.0) + 0.5);
    float k = clamp(2.6 / n, 0.12, 0.45);
    float tube = 0.06;
    float s = 1.0;
    float d = torusSDF(p, 1.0, tube);
    float depth = 0.0;
    for (int i = 0; i < 6; i++) {
        if (i >= iters) break;
        float sector = 2.0 * PI / n;
        float a = atan(p.y, p.x);
        a = mod(a + 0.5 * sector + 0.25 * sector * float(i), sector) - 0.5 * sector;
        p.xy = length(p.xy) * vec2(cos(a), sin(a));
        p.x -= 1.0;
        // The child ring is threaded on the parent tube: its plane contains
        // the parent's radial and axial directions.
        p = vec3(p.x, p.z, p.y);
        p /= k;
        s *= k;
        float di = torusSDF(p, 1.0, tube) * s;
        if (di < d) { d = di; depth = float(i + 1); }
    }
    gTrap = depth / max(float(iters), 1.0);
    return d;
}

// ── 8: Branching tree ────────────────────────────────────────────────
float capsuleY(vec3 p, float h, float r) {
    p.y -= clamp(p.y, 0.0, h);
    return length(p) - r;
}

float treeDE(vec3 p, int iters) {
    float angle = clamp(uPower, 10.0, 70.0) * PI / 180.0;
    float k = 0.68;
    float s = 1.0;
    p.y += 1.2;
    float d = capsuleY(p, 1.0, 0.09);
    float depth = 0.0;
    for (int i = 0; i < 12; i++) {
        if (i >= iters) break;
        p.y -= 1.0;
        // Four branches: fold into the first quadrant, then centre that
        // quadrant on +x, where the tilted child branch lives.
        p.xz = abs(p.xz);
        p.xz = rot2(p.xz, -PI / 4.0);
        p.xy = rot2(p.xy, angle);
        p /= k;
        s *= k;
        float di = capsuleY(p, 1.0, 0.09) * s;
        if (di < d) { d = di; depth = float(i + 1); }
    }
    gTrap = depth / max(float(iters), 1.0);
    return d;
}

// ── 9: Ridged mountains ──────────────────────────────────────────────
float hash2(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float valueNoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash2(i);
    float b = hash2(i + vec2(1.0, 0.0));
    float c = hash2(i + vec2(0.0, 1.0));
    float d = hash2(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float ridgedHeight(vec2 xz, int octaves) {
    float gain = clamp(uPower, 0.3, 0.7);
    float amp = 0.55;
    float h = 0.0;
    float weight = 1.0;
    vec2 q = xz * 1.3;
    for (int i = 0; i < 10; i++) {
        if (i >= octaves) break;
        float n = 1.0 - abs(2.0 * valueNoise(q) - 1.0);
        n *= n * weight;
        weight = clamp(n * 1.6, 0.0, 1.0);
        h += amp * n;
        amp *= gain;
        q = vec2(1.6 * q.x - 1.2 * q.y, 1.2 * q.x + 1.6 * q.y) + 3.1;
    }
    return h;
}

float mountainsDE(vec3 p, int iters) {
    int octaves = int(clamp(float(iters), 1.0, 10.0));
    float h = ridgedHeight(p.xz, octaves) - 0.6;
    gTrap = clamp((p.y + 0.6) / 0.9, 0.0, 1.0);
    // Heightfields are not true distances; damp the step and bound the slab.
    return max((p.y - h) * 0.4, abs(p.x) > 2.2 || abs(p.z) > 2.2 ? max(abs(p.x), abs(p.z)) - 2.2 : -1e9);
}

// ── 15: Pythagoras cube tree ─────────────────────────────────────────
// A cube trunk carries four half-size cubes on the quadrants of its top
// face, each tilted outward by uPower degrees and turned 45 degrees, and so
// on: a 3D take on the Pythagoras tree.
float pythagorasCubeTreeDE(vec3 p, int iters) {
    float tilt = clamp(uPower, 0.0, 60.0) * PI / 180.0;
    float k = 0.5;
    float s = 1.0;
    p.y += 1.0;
    float d = boxSDF3(p - vec3(0.0, 0.5, 0.0), vec3(0.5));
    float depth = 0.0;
    for (int i = 0; i < 10; i++) {
        if (i >= iters) break;
        p.y -= 1.0;
        p.xz = abs(p.xz);
        p.xz = rot2(p.xz, -PI / 4.0);
        p.x -= 0.3536;
        p.xy = rot2(p.xy, tilt);
        p /= k;
        s *= k;
        float di = boxSDF3(p - vec3(0.0, 0.5, 0.0), vec3(0.5)) * s;
        if (di < d) { d = di; depth = float(i + 1); }
    }
    gTrap = depth / max(float(iters), 1.0);
    return d;
}

// ── 16: Coiled coil ──────────────────────────────────────────────────
// A wire coiled around a coil around a ring. Each level has a core curve with
// local coordinates: arc length s and a cross-section c. The next wire is a
// helix on the cylinder of radius r around that core, angle k s + phase.
// Unwrapping the cylinder surface, (U, V) = (s, r theta), the helix is a line
// of slope r k; the point's offset dv from that line gives the next level's
// arc length and cross-section (a moving frame, curvature ignored). The first
// coil makes 16 turns around the ring and every later wire makes uPower turns
// per turn of its core; integer turns keep the wire closed across the seam.
// Far from a level's envelope (radius "reach") its plain distance is used.
float coiledCoilDE(vec3 p, int iters) {
    float n = floor(clamp(uPower, 6.0, 20.0) + 0.5);
    int levels = int(clamp(float(iters), 1.0, 3.0));
    float ratio = 0.28;
    float r = 0.25;
    float tube = 0.35 * r * pow(ratio, float(levels - 1));
    float reach = tube;
    for (int i = 0; i < 3; i++) {
        if (i >= levels) break;
        reach += r;
        r *= ratio;
    }
    float s = atan(p.z, p.x);
    vec2 c = vec2(length(p.xz) - 1.0, p.y);
    float k = 16.0;
    r = 0.25;
    for (int i = 0; i < 3; i++) {
        if (i >= levels) break;
        float rho = length(c);
        float coarse = rho - reach;
        if (coarse > 0.1 * reach) {
            gTrap = float(i) / float(levels);
            return coarse * 0.8;
        }
        float theta = atan(c.y, c.x);
        float w = theta - k * s - 1.3 * float(i);
        w = mod(w + PI, 2.0 * PI) - PI;
        float dv = r * w;
        float L = sqrt(1.0 + r * k * r * k);
        s = s * L + dv * r * k / L;
        c = vec2(rho - r, dv / L);
        reach -= r;
        k = n * k / L;
        r *= ratio;
    }
    gTrap = 0.5 + 0.5 * sin(atan(c.y, c.x));
    return (length(c) - tube) * 0.8;
}

// ── 17: Recursive cube frame ─────────────────────────────────────────
// Square-section edges of a cube (box frame), with a frame scaled by uPower
// centred on every corner, recursively.
float boxFrameSDF(vec3 p, vec3 b, float e) {
    p = abs(p) - b;
    vec3 q = abs(p + e) - e;
    return min(min(
        length(max(vec3(p.x, q.y, q.z), 0.0)) + min(max(p.x, max(q.y, q.z)), 0.0),
        length(max(vec3(q.x, p.y, q.z), 0.0)) + min(max(q.x, max(p.y, q.z)), 0.0)),
        length(max(vec3(q.x, q.y, p.z), 0.0)) + min(max(q.x, max(q.y, p.z)), 0.0));
}

float cubeFrameDE(vec3 p, int iters) {
    float k = clamp(uPower, 0.3, 0.55);
    float s = 1.0;
    float d = boxFrameSDF(p, vec3(1.0), 0.07);
    float depth = 0.0;
    for (int i = 0; i < 8; i++) {
        if (i >= iters) break;
        p = (abs(p) - vec3(1.0)) / k;
        s *= k;
        float di = boxFrameSDF(p, vec3(1.0), 0.07) * s;
        if (di < d) { d = di; depth = float(i + 1); }
    }
    gTrap = depth / max(float(iters), 1.0);
    return d;
}

// ── 18: Snow crystal ─────────────────────────────────────────────────
// Six-fold dendrite in the xy plane: fold into a 30 degree wedge around +x,
// draw the arm, then recurse with a smaller six-armed star centred at
// uPower along the arm. Plate thickness shrinks with each level.
float snowCrystalDE(vec3 p, int iters) {
    float x0 = clamp(uPower, 0.4, 0.8);
    float k = clamp(0.9 - x0, 0.2, 0.45);
    float s = 1.0;
    float sector = PI / 3.0;
    float d = 1e9;
    float depth = 0.0;
    vec2 q = p.xy;
    float z = p.z;
    for (int i = 0; i < 9; i++) {
        if (i > iters) break;
        float a = atan(q.y, q.x);
        a = abs(mod(a + 0.5 * sector, sector) - 0.5 * sector);
        q = length(q) * vec2(cos(a), sin(a));
        float arm = length(vec2(q.x - clamp(q.x, 0.0, 1.0), q.y)) - 0.045;
        if (i == 0) {
            // Hexagonal centre plate.
            float hex = max(q.x * 0.8660254 + q.y * 0.5, q.x) - 0.22;
            arm = min(arm, hex);
        }
        vec2 w = vec2(arm, abs(z) - 0.05);
        float di = (min(max(w.x, w.y), 0.0) + length(max(w, vec2(0.0)))) * s;
        if (di < d) { d = di; depth = float(i); }
        q = (q - vec2(x0, 0.0)) / k;
        z /= k;
        s *= k;
    }
    gTrap = depth / max(float(iters), 1.0);
    return d * 0.8;
}

// ── 19: Recursive aqueduct ───────────────────────────────────────────
// Tiers of round arches; each tier sits on the last and has uPower times as
// many arches at 1/uPower the size, like the stacked tiers of a Roman
// aqueduct carried on down to small scales.
float aqueductDE(vec3 p, int iters) {
    float n = floor(clamp(uPower, 2.0, 3.0) + 0.5);
    float halfW = 1.6;
    float period = 0.8;
    float h = 0.9;
    float y0 = -1.0;
    float t = 0.2;
    float d = 1e9;
    float depth = 0.0;
    for (int i = 0; i < 7; i++) {
        if (i >= iters) break;
        float ly = p.y - y0;
        float block = max(max(abs(p.x) - halfW, abs(ly - 0.5 * h) - 0.5 * h),
                          abs(p.z) - t);
        float qx = mod(p.x + halfW, period) - 0.5 * period;
        float r = 0.32 * period;
        float spring = 0.6 * h;
        float hole = min(max(abs(qx) - r, ly - spring),
                         length(vec2(qx, ly - spring)) - r);
        float di = max(block, -hole);
        if (di < d) { d = di; depth = float(i); }
        y0 += h;
        h /= n;
        period /= n;
        t *= 0.75;
    }
    gTrap = depth / max(float(iters), 1.0);
    return d;
}

// ── 20: Puzzle ball ──────────────────────────────────────────────────
// Concentric carved shells, like an ivory puzzle ball: shell k has radius
// 0.72^k, and its 6 face and 8 corner directions are cut out as round
// windows (cones of half-angle uPower and 0.7 uPower), each shell turned a
// little more so the windows do not line up.
float coneHole(vec3 p, vec3 dir, float alpha) {
    float l = length(p);
    float c = clamp(dot(p, dir) / max(l, 1e-6), -1.0, 1.0);
    float theta = acos(c);
    return l * sin(clamp(theta - alpha, -PI * 0.5, PI * 0.5));
}

float puzzleBallDE(vec3 p, int iters) {
    float alpha = clamp(uPower, 0.15, 0.6);
    float r = 1.0;
    float d = 1e9;
    float depth = 0.0;
    for (int i = 0; i < 8; i++) {
        if (i >= iters) break;
        vec3 q = p;
        q.xz = rot2(q.xz, 0.45 * float(i));
        q.xy = rot2(q.xy, 0.3 * float(i));
        q = octaFold(q);
        float shell = abs(length(q) - r) - 0.045 * r;
        float holes = min(coneHole(q, vec3(1.0, 0.0, 0.0), alpha),
                          coneHole(q, vec3(0.57735027), 0.7 * alpha));
        float di = max(shell, -holes);
        if (di < d) { d = di; depth = float(i); }
        r *= 0.72;
    }
    gTrap = depth / max(float(iters), 1.0);
    return d;
}

float sceneDE(vec3 p, int iters) {
    int v = int(floor(uFractalType + 0.5));
    if (v == 0) return flakeDE(p, iters, 0);
    if (v == 1) return flakeDE(p, iters, 1);
    if (v == 2) return h3KifsDE(p, iters, 0);
    if (v == 3) return h3KifsDE(p, iters, 1);
    if (v == 4) return h3KifsDE(p, iters, 2);
    if (v == 5) return cubeSubdivisionDE(p, iters, 0);
    if (v == 6) return cubeSubdivisionDE(p, iters, 1);
    if (v == 7) return ringsDE(p, iters);
    if (v == 8) return treeDE(p, iters);
    if (v == 9) return mountainsDE(p, iters);
    if (v == 10) return flakeDE(p, iters, 2);
    if (v == 11) return seashellDE(p, iters);
    if (v == 12) return invertedMengerDE(p, iters);
    if (v == 13) return mengerGeodeDE(p, iters);
    if (v == 14) return pagodaDE(p, iters);
    if (v == 15) return pythagorasCubeTreeDE(p, iters);
    if (v == 16) return coiledCoilDE(p, iters);
    if (v == 17) return cubeFrameDE(p, iters);
    if (v == 18) return snowCrystalDE(p, iters);
    if (v == 19) return aqueductDE(p, iters);
    return puzzleBallDE(p, iters);
}

vec3 getColor(float t, int scheme) {
    vec3 fire = mix(vec3(0.35, 0.05, 0.02), vec3(1.0, 0.7, 0.2), t);
    vec3 ocean = mix(vec3(0.02, 0.15, 0.3), vec3(0.4, 0.9, 1.0), t);
    vec3 psychedelic = vec3(
        sin(t * 6.28) * 0.5 + 0.5,
        sin(t * 6.28 + 2.09) * 0.5 + 0.5,
        sin(t * 6.28 + 4.19) * 0.5 + 0.5
    );
    vec3 gray = vec3(0.25 + 0.75 * t);
    if (scheme == 1) return ocean;
    if (scheme == 2) return psychedelic;
    if (scheme == 3) return gray;
    return fire;
}

vec3 getNormal(vec3 pos, int iters, float eps) {
    vec2 e = vec2(eps, 0.0);
    float d = sceneDE(pos, iters);
    return normalize(vec3(
        sceneDE(pos + e.xyy, iters) - d,
        sceneDE(pos + e.yxy, iters) - d,
        sceneDE(pos + e.yyx, iters) - d
    ));
}

float computeAO(vec3 pos, vec3 n, int iters) {
    float ao = 0.0;
    float w = 1.0;
    for (int i = 1; i <= 4; i++) {
        float h = 0.03 * float(i);
        ao += w * (h - sceneDE(pos + n * h, iters));
        w *= 0.6;
    }
    return clamp(1.0 - 3.0 * ao, 0.0, 1.0);
}

void main() {
    vec2 fragCoord = FlutterFragCoord().xy;
    vec2 uv = (fragCoord - 0.5 * uResolution) * 2.0 / uResolution.y;
    uv.y = -uv.y;

    int iters = int(clamp(uIterations, 1.0, 14.0));

    vec3 target = vec3(uMousePos, 0.0);
    mat3 rot = rotationMatrix(uRotation);
    vec3 camPos = target + rot * vec3(0.0, 0.0, 3.6 / max(uZoom, 0.1));
    vec3 forward = normalize(target - camPos);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), forward));
    vec3 up = cross(forward, right);
    vec3 rd = normalize(forward * 1.6 + uv.x * right + uv.y * up);

    int maxSteps = int(clamp(uSteps, 10.0, 220.0));
    float minDist = 0.0007 / max(uZoom, 0.1);
    float t = 0.0;
    bool hit = false;
    float steps = 0.0;
    for (int i = 0; i < 220; i++) {
        if (i >= maxSteps) break;
        vec3 pos = camPos + rd * t;
        float d = sceneDE(pos, iters);
        if (d < minDist * (1.0 + t)) { hit = true; break; }
        t += d * 0.9;
        steps += 1.0;
        if (t > 24.0) break;
    }

    vec3 color;
    float alpha = 1.0;
    if (hit) {
        vec3 pos = camPos + rd * t;
        float trap = 0.0;
        sceneDE(pos, iters);
        trap = gTrap;
        vec3 n = getNormal(pos, iters, max(minDist * (1.0 + t), 1e-4));
        float ao = computeAO(pos, n, iters);
        vec3 lightDir = normalize(vec3(0.6, 0.8, 0.5));
        vec3 viewDir = normalize(camPos - pos);
        vec3 halfDir = normalize(lightDir + viewDir);
        float diff = max(dot(n, lightDir), 0.0);
        float spec = pow(max(dot(n, halfDir), 0.0), 40.0);
        float rim = pow(1.0 - max(dot(n, viewDir), 0.0), 3.0);
        vec3 base = getColor(fract(trap * 0.85 + 0.08), int(uColorScheme));
        color = base * (0.18 + 0.82 * diff) * ao + vec3(0.35) * spec + base * rim * 0.25;
        float fog = exp(-t * 0.08);
        color = mix(vec3(0.03, 0.035, 0.06), color, fog);
    } else {
        color = mix(vec3(0.02, 0.02, 0.04), vec3(0.07, 0.08, 0.14), uv.y * 0.5 + 0.5);
        color += vec3(0.04, 0.05, 0.09) * clamp(steps / max(float(maxSteps), 1.0), 0.0, 1.0);
        alpha = mix(1.0, 0.0, step(0.5, uTransparentBg));
    }
    fragColor = vec4(linearToSRGB(color), alpha);
}
