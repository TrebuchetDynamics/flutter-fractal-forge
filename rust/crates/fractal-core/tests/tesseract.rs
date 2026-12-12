use std::collections::HashSet;
use std::f64::consts::FRAC_PI_2;

use fractal_core::tesseract::{
    EDGES, PLANES, VERTICES, hypersphere_slice_radius, plane_rotation, project, transform,
};

#[test]
fn topology_has_the_expected_vertices_edges_faces_and_cells() {
    assert_eq!(VERTICES.len(), 16);
    assert_eq!(
        VERTICES
            .into_iter()
            .map(|p| p.map(|x| x as i8))
            .collect::<HashSet<_>>()
            .len(),
        16
    );
    assert!(VERTICES.into_iter().flatten().all(|x| x.abs() == 1.0));
    assert_eq!(EDGES.len(), 32);
    let mut pairs = HashSet::new();
    for (start, end, axis) in EDGES {
        let difference: Vec<_> = (0..4)
            .filter(|&i| VERTICES[start][i] != VERTICES[end][i])
            .collect();
        assert_eq!(difference, [axis]);
        assert!(pairs.insert((start.min(end), start.max(end))));
    }
    // Induced square/cube subgraphs: fix all but two/three coordinates and
    // count the resulting distinct vertex sets with the correct edge count.
    for (dimension, expected) in [(2, 24), (3, 8)] {
        let mut subgraphs = HashSet::new();
        for free in 0_u32..16 {
            if free.count_ones() != dimension {
                continue;
            }
            for root in VERTICES {
                let vertices: Vec<_> = (0..VERTICES.len())
                    .filter(|&other| {
                        (0..4).all(|axis| {
                            free & (1 << axis) != 0 || root[axis] == VERTICES[other][axis]
                        })
                    })
                    .collect();
                let edges = pairs
                    .iter()
                    .filter(|(a, b)| vertices.contains(a) && vertices.contains(b))
                    .count();
                assert_eq!(vertices.len(), 1 << dimension);
                assert_eq!(edges, (dimension as usize) << (dimension - 1));
                subgraphs.insert(vertices);
            }
        }
        assert_eq!(subgraphs.len(), expected);
    }
}

#[test]
fn every_plane_is_orthonormal_and_preserves_edge_lengths() {
    for plane in PLANES {
        for angle in [0.37, -2.41, FRAC_PI_2] {
            let m = plane_rotation(plane, angle);
            for i in 0..4 {
                for j in 0..4 {
                    let dot: f64 = m.iter().map(|row| row[i] * row[j]).sum();
                    assert!((dot - f64::from(i == j)).abs() < 1e-12);
                }
            }
            for (a, b, _) in EDGES {
                let a = transform(m, VERTICES[a]);
                let b = transform(m, VERTICES[b]);
                let length = (0..4).map(|i| (a[i] - b[i]).powi(2)).sum::<f64>().sqrt();
                assert!((length - 2.0).abs() < 1e-12);
            }
        }
    }
}

#[test]
fn positive_xw_rotation_takes_positive_x_to_positive_w() {
    let m = plane_rotation((0, 3), FRAC_PI_2);
    for (actual, expected) in transform(m, [1.0, 0.0, 0.0, 0.0])
        .into_iter()
        .zip([0.0, 0.0, 0.0, 1.0])
    {
        assert!((actual - expected).abs() < 1e-12);
    }
}

#[test]
fn perspective_enlarges_nearer_vertices_in_w_then_z() {
    let screen = project([0.0; 6], 4.0).unwrap();
    for (i, [x, y, z, w]) in VERTICES.into_iter().enumerate() {
        let s4 = 4.0 / (4.0 - w);
        let s3 = 8.0 / (8.0 - z * s4);
        assert!((screen[i][0] - x * s4 * s3).abs() < 1e-12);
        assert!((screen[i][1] - y * s4 * s3).abs() < 1e-12);
    }
    assert!(project([0.0; 6], 2.0).is_none());
}

#[test]
fn the_unit_hypersphere_sections_are_balls_points_or_empty() {
    for (w, radius) in [(0.0, 1.0), (0.6, 0.8), (-0.6, 0.8), (1.0, 0.0), (-1.0, 0.0)] {
        assert!((hypersphere_slice_radius(w).unwrap() - radius).abs() < 1e-12);
    }
    for w in [-1.01, 1.01, f64::NAN] {
        assert_eq!(hypersphere_slice_radius(w), None);
    }
}
