//! Geometry of the side-length-two hypercube and unit 4-ball.

/// Coordinate planes in application order: XY, XZ, YZ, XW, YW, ZW.
pub const PLANES: [(usize, usize); 6] = [(0, 1), (0, 2), (1, 2), (0, 3), (1, 3), (2, 3)];

/// Vertices in (x, y, z, w) order; a set bit selects +1 for that coordinate.
pub const VERTICES: [[f64; 4]; 16] = {
    let mut vertices = [[-1.0; 4]; 16];
    let mut v = 0;
    while v < 16 {
        let mut axis = 0;
        while axis < 4 {
            if v & (1 << axis) != 0 {
                vertices[v][axis] = 1.0;
            }
            axis += 1;
        }
        v += 1;
    }
    vertices
};

/// Each edge is (start index, end index, original axis index).
pub const EDGES: [(usize, usize, usize); 32] = {
    let mut edges = [(0, 0, 0); 32];
    let mut index = 0;
    let mut v = 0;
    while v < 16 {
        let mut axis = 0;
        while axis < 4 {
            let other = v ^ (1 << axis);
            if v < other {
                edges[index] = (v, other, axis);
                index += 1;
            }
            axis += 1;
        }
        v += 1;
    }
    edges
};

/// Rotate a column vector in the ordered (a, b) plane. Positive angles turn
/// +a toward +b, so +90° in XW sends the positive x basis vector to positive w.
pub fn plane_rotation((a, b): (usize, usize), radians: f64) -> [[f64; 4]; 4] {
    let mut m = std::array::from_fn(|i| std::array::from_fn(|j| f64::from(i == j)));
    let (sin, cos) = radians.sin_cos();
    m[a][a] = cos;
    m[b][b] = cos;
    m[a][b] = -sin;
    m[b][a] = sin;
    m
}

/// Multiply a four-coordinate column vector by a row-major matrix.
pub fn transform(m: [[f64; 4]; 4], v: [f64; 4]) -> [f64; 4] {
    m.map(|row| row.into_iter().zip(v).map(|(a, b)| a * b).sum())
}

/// Rotate all vertices, project from +w onto w=0, then from +z onto z=0.
/// The 4D distance must be at least 3: all rotated vertices have norm 2,
/// and each 3D projection thus has norm at most 6, short of the z camera at 8.
pub fn project(angles_degrees: [f64; 6], distance: f64) -> Option<[[f64; 2]; 16]> {
    if !distance.is_finite() || distance < 3.0 || angles_degrees.iter().any(|a| !a.is_finite()) {
        return None;
    }
    let rotations = std::array::from_fn::<_, 6, _>(|i| {
        plane_rotation(PLANES[i], angles_degrees[i].to_radians())
    });
    Some(VERTICES.map(|vertex| {
        let [x, y, z, w] = rotations.into_iter().fold(vertex, |v, m| transform(m, v));
        let s4 = 1.0 / (1.0 - w / distance);
        let s3 = 8.0 / (8.0 - z * s4);
        [x * s4 * s3, y * s4 * s3]
    }))
}

/// Radius of the closed 3-ball at w, zero for a point and None outside.
pub fn hypersphere_slice_radius(w: f64) -> Option<f64> {
    (-1.0..=1.0).contains(&w).then(|| (1.0 - w * w).sqrt())
}
