use fractal_core::coastline::{dividers, fit_dimension, koch_polyline, measure_koch};

fn length(points: &[[f64; 2]]) -> f64 {
    // Compensate summation error when accumulating up to 3 * 4^8 chords.
    let mut sum = 0.;
    let mut correction = 0.;
    for p in points.windows(2) {
        let adjusted = (p[1][0] - p[0][0]).hypot(p[1][1] - p[0][1]) - correction;
        let next = sum + adjusted;
        correction = (next - sum) - adjusted;
        sum = next;
    }
    sum
}

#[test]
fn koch_approximants_have_the_expected_segment_count_and_length() {
    for snowflake in [false, true] {
        let sides = if snowflake { 3 } else { 1 };
        for depth in 0..=8 {
            let points = koch_polyline(snowflake, depth);
            assert_eq!(points.len() - 1, sides * 4_usize.pow(depth));
            let expected = sides as f64 * (4.0_f64 / 3.0).powi(depth as i32);
            assert!((length(&points) - expected).abs() < 1e-12);
            assert_eq!(points.first() == points.last(), snowflake);
        }
    }
}

#[test]
fn triadic_rulers_recover_the_koch_dimension() {
    for snowflake in [false, true] {
        let measurement = measure_koch(snowflake);
        assert_eq!(measurement.depth, 8);
        assert_eq!(measurement.walks.len(), 6);
        for (k, walk) in (1..=6).zip(&measurement.walks) {
            assert_eq!(walk.ruler, 3.0_f64.powi(-k));
        }
        assert!(
            (measurement.fit.dimension - 4.0_f64.ln() / 3.0_f64.ln()).abs() < 0.02,
            "estimated {}",
            measurement.fit.dimension
        );
        assert!(
            measurement
                .walks
                .windows(2)
                .all(|w| w[0].length < w[1].length)
        );
    }
}

#[test]
fn a_straight_line_has_dimension_one_even_with_a_short_final_step() {
    let line = [[0., 0.], [0.17, 0.], [1., 0.]];
    let walks = [0.3, 0.13, 0.05].map(|r| dividers(&line, r));
    assert!((fit_dimension(&walks).dimension - 1.).abs() < 0.02);
    assert!((walks[0].length - 1.).abs() < 1e-12);
    assert!((walks[0].points[1][0] - 0.3).abs() < 1e-12);
    assert_eq!(walks[0].points.last(), Some(&line[2]));
}

#[test]
fn each_full_compass_step_has_the_ruler_length_and_walks_do_not_overcount() {
    for snowflake in [false, true] {
        let curve = koch_polyline(snowflake, 5);
        for ruler in [0.04, 0.125, 1. / 9., 0.4, 0.75] {
            let walk = dividers(&curve, ruler);
            let steps = walk.points.windows(2).collect::<Vec<_>>();
            assert_eq!(walk.points.first(), curve.first());
            assert_eq!(walk.points.last(), curve.last());
            for step in &steps[..steps.len() - 1] {
                assert!((length(step) - ruler).abs() < 1e-12);
            }
            assert!(length(steps.last().unwrap()) <= ruler + 1e-12);
            assert!((walk.length - length(&walk.points)).abs() < 1e-12);
            assert!(walk.length <= length(&curve) + 1e-12);
        }
    }
}
