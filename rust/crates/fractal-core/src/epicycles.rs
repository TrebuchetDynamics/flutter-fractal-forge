//! Arc-length sampling and Fourier reconstruction of closed planar strokes.

use std::f64::consts::{FRAC_PI_2, TAU};

pub const SAMPLE_COUNT: usize = 256;

#[derive(Clone, Copy, Debug, Default)]
pub struct Point {
    pub x: f64,
    pub y: f64,
}

impl Point {
    pub const fn new(x: f64, y: f64) -> Self {
        Self { x, y }
    }

    fn distance(self, other: Self) -> f64 {
        (self.x - other.x).hypot(self.y - other.y)
    }

    fn rotate(self, radians: f64) -> Self {
        let (sin, cos) = radians.sin_cos();
        Self::new(self.x * cos - self.y * sin, self.x * sin + self.y * cos)
    }
}

/// Uniform distances along the closed polyline, with no duplicate endpoint.
/// Chords that straddle a corner can be shorter than the arc-length step.
pub fn resample_closed(path: &[Point], count: usize) -> Option<Vec<Point>> {
    if path.len() < 2 || count == 0 {
        return None;
    }
    let edges: Vec<_> = path
        .iter()
        .copied()
        .zip(path.iter().copied().cycle().skip(1))
        .map(|(a, b)| (a, b, a.distance(b)))
        .filter(|(_, _, length)| *length != 0.)
        .collect();
    let perimeter: f64 = edges.iter().map(|edge| edge.2).sum();
    if perimeter <= 0. || !perimeter.is_finite() {
        return None;
    }
    let mut start = 0.;
    let mut edge = 0;
    Some(
        (0..count)
            .map(|i| {
                let target = perimeter * (i as f64 / count as f64);
                while edge + 1 < edges.len() && target >= start + edges[edge].2 {
                    start += edges[edge].2;
                    edge += 1;
                }
                let (a, b, length) = edges[edge];
                let t = (target - start) / length;
                Point::new(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
            })
            .collect(),
    )
}

#[derive(Clone, Copy, Debug)]
pub struct Term {
    /// Signed frequency in revolutions per path traversal.
    pub frequency: i32,
    coefficient: Point,
}

impl Term {
    pub fn radius(self) -> f64 {
        self.coefficient.x.hypot(self.coefficient.y)
    }
}

pub enum BuiltinPath {
    Star,
    Square,
    Koch,
    HilbertLoop,
}

pub struct Series {
    samples: Vec<Point>,
    terms: Vec<Term>,
    size: f64,
}

impl Series {
    pub fn builtin(path: BuiltinPath) -> Self {
        let vertices = match path {
            BuiltinPath::Star => (0..10)
                .map(|i| {
                    let radius = if i % 2 == 0 { 1. } else { 0.45 };
                    Point::new(radius, 0.).rotate(TAU * i as f64 / 10. - FRAC_PI_2)
                })
                .collect(),
            BuiltinPath::Square => vec![
                Point::new(-1., -1.),
                Point::new(1., -1.),
                Point::new(1., 1.),
                Point::new(-1., 1.),
            ],
            BuiltinPath::Koch => {
                let mut outline: Vec<_> = (0..3)
                    .map(|i| Point::new(1., 0.).rotate(TAU * i as f64 / 3. - FRAC_PI_2))
                    .collect();
                for _ in 0..3 {
                    outline = outline
                        .iter()
                        .zip(outline.iter().cycle().skip(1))
                        .flat_map(|(a, b)| {
                            let delta = Point::new((b.x - a.x) / 3., (b.y - a.y) / 3.);
                            let p = Point::new(a.x + delta.x, a.y + delta.y);
                            let peak = delta.rotate(-TAU / 6.);
                            [
                                *a,
                                p,
                                Point::new(p.x + peak.x, p.y + peak.y),
                                Point::new(b.x - delta.x, b.y - delta.y),
                            ]
                        })
                        .collect();
                }
                outline
            }
            // Order-two Hilbert walk with a closing leg outside its grid.
            BuiltinPath::HilbertLoop => [
                (0., 0.),
                (1., 0.),
                (1., 1.),
                (0., 1.),
                (0., 2.),
                (0., 3.),
                (1., 3.),
                (1., 2.),
                (2., 2.),
                (2., 3.),
                (3., 3.),
                (3., 2.),
                (3., 1.),
                (2., 1.),
                (2., 0.),
                (3., 0.),
                (3., -1.),
                (0., -1.),
            ]
            .map(|(x, y)| Point::new(x - 1.5, y - 1.))
            .to_vec(),
        };
        Self::from_closed(&vertices).expect("built-in path has positive length")
    }

    pub fn from_closed(path: &[Point]) -> Option<Self> {
        let samples = resample_closed(path, SAMPLE_COUNT)?;
        // Use signed frequencies to interpolate between samples. The negative
        // Nyquist bin is chosen once; either sign agrees at the sample phases.
        let n = SAMPLE_COUNT as f64;
        let mut terms: Vec<_> = (-(SAMPLE_COUNT as i32) / 2..SAMPLE_COUNT as i32 / 2)
            .map(|frequency| {
                let mut coefficient = Point::default();
                for (i, sample) in samples.iter().enumerate() {
                    let point = sample.rotate(-TAU * f64::from(frequency) * i as f64 / n);
                    coefficient.x += point.x / n;
                    coefficient.y += point.y / n;
                }
                Term {
                    frequency,
                    coefficient,
                }
            })
            .collect();
        terms.sort_by(|a, b| b.radius().total_cmp(&a.radius()));
        let (mut min, mut max) = (samples[0], samples[0]);
        for point in &samples {
            min.x = min.x.min(point.x);
            min.y = min.y.min(point.y);
            max.x = max.x.max(point.x);
            max.y = max.y.max(point.y);
        }
        Some(Self {
            samples,
            terms,
            size: (max.x - min.x).max(max.y - min.y),
        })
    }

    pub fn samples(&self) -> &[Point] {
        &self.samples
    }

    pub fn terms(&self) -> &[Term] {
        &self.terms
    }

    /// Cumulative endpoints, largest term first. A DC term translates but has
    /// no rotating circle. The last endpoint is the partial sum at phase t.
    pub fn chain(&self, count: usize, t: f64) -> impl Iterator<Item = (Point, f64)> + '_ {
        self.terms
            .iter()
            .take(count)
            .scan(Point::default(), move |sum, term| {
                let vector = term.coefficient.rotate(TAU * t * f64::from(term.frequency));
                sum.x += vector.x;
                sum.y += vector.y;
                Some((
                    *sum,
                    if term.frequency == 0 {
                        0.
                    } else {
                        term.radius()
                    },
                ))
            })
    }

    pub fn evaluate(&self, count: usize, t: f64) -> Point {
        self.chain(count, t)
            .last()
            .map_or(Point::default(), |(point, _)| point)
    }

    /// Mean matched-phase distance, relative to the longest side of the path's box.
    pub fn relative_error(&self, count: usize) -> f64 {
        let n = SAMPLE_COUNT as f64;
        self.samples
            .iter()
            .enumerate()
            .map(|(i, target)| target.distance(self.evaluate(count, i as f64 / n)) / self.size)
            .sum::<f64>()
            / n
    }
}

/// Circle point at phase t, followed by heights going back one full turn.
pub fn wave(t: f64, show_trace: bool) -> impl Iterator<Item = f64> {
    let point = Point::new(1., 0.).rotate(TAU * t);
    [point.x, point.y].into_iter().chain(
        (0..if show_trace { 129 } else { 0 }).map(move |i| (TAU * (t - f64::from(i) / 128.)).sin()),
    )
}
