// Third-party: mandelbrot-coastline, richardson-dividers, see THIRD_PARTY_NOTICES.md.

//! Measurements on finite Koch polylines, in units of the initiator side.

pub type Point = [f64; 2];
const HEIGHT: f64 = 0.866_025_403_784_438_6;

/// Replace each segment by four equal segments with an outward triangular bump.
pub fn koch_polyline(snowflake: bool, depth: u32) -> Vec<Point> {
    fn append(points: &mut Vec<Point>, a: Point, b: Point, depth: u32) {
        if depth == 0 {
            points.push(b);
            return;
        }
        let dx = (b[0] - a[0]) / 3.;
        let dy = (b[1] - a[1]) / 3.;
        let p = [a[0] + dx, a[1] + dy];
        let q = [b[0] - dx, b[1] - dy];
        let tip = [p[0] + 0.5 * dx - HEIGHT * dy, p[1] + 0.5 * dy + HEIGHT * dx];
        for pair in [a, p, tip, q, b].windows(2) {
            append(points, pair[0], pair[1], depth - 1);
        }
    }

    let start = [0., 0.];
    let end = [1., 0.];
    let mut points = vec![start];
    append(&mut points, start, end, depth);
    if snowflake {
        let apex = [0.5, -HEIGHT];
        append(&mut points, end, apex, depth);
        append(&mut points, apex, start, depth);
    }
    points
}

pub struct Walk {
    pub ruler: f64,
    pub length: f64,
    pub points: Vec<Point>,
}

fn delta(a: Point, b: Point) -> Point {
    [a[0] - b[0], a[1] - b[1]]
}

fn dot(a: Point, b: Point) -> f64 {
    a[0] * b[0] + a[1] * b[1]
}

/// Advance to the first intersection of the polyline with a compass circle
/// centered at the last mark. Count the final, possibly shorter chord as well.
/// Takes a nonempty normalized polyline and a positive ruler (above roundoff).
pub fn dividers(curve: &[Point], ruler: f64) -> Walk {
    let mut anchor = curve[0];
    let mut from = anchor;
    let mut marks = vec![anchor];
    let mut length = 0.;
    for &end in &curve[1..] {
        loop {
            let offset = delta(end, anchor);
            let distance = offset[0].hypot(offset[1]);
            // Snap within roundoff so an exact hit at a vertex is not missed.
            if distance < ruler - 1e-14 {
                break;
            }
            let next = if distance <= ruler + 1e-14 {
                end
            } else {
                // Start inside the circle; take the forward root of
                // |from + t * direction - anchor|² = ruler².
                let direction = delta(end, from);
                let relative = delta(from, anchor);
                let a = dot(direction, direction);
                let b = dot(direction, relative);
                let c = dot(relative, relative) - ruler * ruler;
                let t = ((-b + (b * b - a * c).sqrt()) / a).min(1.);
                [from[0] + t * direction[0], from[1] + t * direction[1]]
            };
            let step = delta(next, anchor);
            length += step[0].hypot(step[1]);
            marks.push(next);
            anchor = next;
            from = next;
            if next == end {
                break;
            }
        }
        from = end;
    }
    if from != anchor {
        let step = delta(from, anchor);
        length += step[0].hypot(step[1]);
        marks.push(from);
    }
    Walk {
        ruler,
        length,
        points: marks,
    }
}

pub struct DimensionFit {
    pub dimension: f64,
    /// Least-squares slope in ln(length) vs. ln(ruler).
    pub slope: f64,
    pub intercept: f64,
}

/// Fit log lengths at two or more distinct positive ruler sizes.
pub fn fit_dimension(walks: &[Walk]) -> DimensionFit {
    let samples: Vec<_> = walks
        .iter()
        .map(|w| (w.ruler.ln(), w.length.ln()))
        .collect();
    let n = samples.len() as f64;
    let x_mean = samples.iter().map(|(x, _)| x).sum::<f64>() / n;
    let y_mean = samples.iter().map(|(_, y)| y).sum::<f64>() / n;
    let covariance = samples
        .iter()
        .map(|(x, y)| (x - x_mean) * (y - y_mean))
        .sum::<f64>();
    let variance = samples
        .iter()
        .map(|(x, _)| (x - x_mean).powi(2))
        .sum::<f64>();
    let slope = covariance / variance;
    DimensionFit {
        dimension: 1. - slope,
        slope,
        intercept: y_mean - slope * x_mean,
    }
}

pub struct KochMeasurement {
    pub depth: u32,
    pub curve: Vec<Point>,
    pub walks: Vec<Walk>,
    pub fit: DimensionFit,
    pub known_dimension: f64,
}

pub fn measure_koch(snowflake: bool) -> KochMeasurement {
    let depth = 8;
    let curve = koch_polyline(snowflake, depth);
    let walks: Vec<_> = (1..=6)
        .map(|k| dividers(&curve, 3.0_f64.powi(-k)))
        .collect();
    let fit = fit_dimension(&walks);
    KochMeasurement {
        depth,
        curve,
        walks,
        fit,
        known_dimension: 4.0_f64.ln() / 3.0_f64.ln(),
    }
}
