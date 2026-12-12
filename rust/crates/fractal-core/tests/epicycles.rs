use std::f64::consts::TAU;

use fractal_core::epicycles::{BuiltinPath, Point, SAMPLE_COUNT, Series, resample_closed};

#[test]
fn a_counterclockwise_circle_has_only_the_first_harmonic() {
    let r = 2.75;
    let circle: Vec<_> = (0..SAMPLE_COUNT)
        .map(|i| {
            let (sin, cos) = (TAU * i as f64 / SAMPLE_COUNT as f64).sin_cos();
            Point::new(r * cos, r * sin)
        })
        .collect();
    let series = Series::from_closed(&circle).unwrap();
    let (first, rest) = series.terms().split_first().unwrap();
    assert_eq!(first.frequency, 1);
    assert!((first.radius() - r).abs() < 1e-9);
    assert!(rest.iter().all(|term| term.radius() < 1e-9));
}

#[test]
fn each_doubling_improves_square_and_all_terms_recover_every_sample() {
    let square = Series::builtin(BuiltinPath::Square);
    let mut last = f64::INFINITY;
    for terms in [1, 2, 4, 8, 16, 32, 64] {
        let error = square.relative_error(terms);
        assert!(error < last, "{terms} terms: {error} >= {last}");
        last = error;
    }
    assert!(square.relative_error(SAMPLE_COUNT) < 1e-9);
}

#[test]
fn resampling_ignores_uneven_and_repeated_input_spacing_and_closes_the_path() {
    let uneven: Vec<_> = [
        (0., 0.),
        (0.01, 0.),
        (0.91, 0.),
        (1., 0.),
        (1., 0.),
        (1., 0.99),
        (1., 1.),
        (0.4, 1.),
        (0., 1.),
        (0., 0.32),
    ]
    .map(|(x, y)| Point::new(x, y))
    .to_vec();
    let points = resample_closed(&uneven, SAMPLE_COUNT).unwrap();
    assert_eq!(points.len(), SAMPLE_COUNT);
    let spacing = 4. / SAMPLE_COUNT as f64;
    for (a, b) in points.iter().zip(points.iter().cycle().skip(1)) {
        assert!((((a.x - b.x).hypot(a.y - b.y) / spacing) - 1.).abs() < 0.01);
    }
    assert!(resample_closed(&[Point::new(0., 0.); 8], SAMPLE_COUNT).is_none());
}
