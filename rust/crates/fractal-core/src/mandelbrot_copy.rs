// Third-party: mathr-minibrot-techniques, see THIRD_PARTY_NOTICES.md.
//! Critical orbit tools for the quadratic Mandelbrot parameter plane.

const MAX_PERIOD: u32 = 1000;
const NEWTON_STEPS: usize = 32;
const STEP_TOLERANCE: f64 = 1e-14;
const ORBIT_TOLERANCE: f64 = 1e-10;

/// A nucleus of exact period and the estimated width of its central component.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct MandelbrotCopy {
    pub x: f64,
    pub y: f64,
    pub period: u32,
    pub size: f64,
}

#[derive(Clone, Copy, Default)]
struct Complex(f64, f64);

impl Complex {
    fn times(self, b: Self) -> Self {
        Self(self.0 * b.0 - self.1 * b.1, self.0 * b.1 + self.1 * b.0)
    }

    fn orbit_step(self, c: Self) -> Self {
        let square = self.times(self);
        Self(square.0 + c.0, square.1 + c.1)
    }

    fn norm(self) -> f64 {
        self.0.hypot(self.1)
    }
}

/// Returns the first iterate of the critical orbit in the chosen disk around
/// zero, or none before escape or the period cap. This is a period guess, not
/// a proof that the starting point lies in a hyperbolic component.
pub fn find_period(x: f64, y: f64, radius: f64, cap: u32) -> Option<u32> {
    if !radius.is_finite() || radius <= 0.0 {
        return None;
    }
    let c = Complex(x, y);
    let mut z = Complex::default();
    for p in 1..=cap.min(MAX_PERIOD) {
        z = z.orbit_step(c);
        let norm = z.norm();
        if !norm.is_finite() || norm > 2.0 {
            break;
        }
        if norm <= radius {
            return Some(p);
        }
    }
    None
}

/// Solves f_c^period(0) = 0 using bounded complex Newton iteration. Repeated
/// lower-period roots and unconverged, singular or unresolvable results are
/// rejected rather than reported as copies.
pub fn find_nucleus(x: f64, y: f64, period: u32) -> Option<MandelbrotCopy> {
    if !(1..=MAX_PERIOD).contains(&period) {
        return None;
    }
    let mut c = Complex(x, y);
    for _ in 0..NEWTON_STEPS {
        let (mut z, mut derivative) = (Complex::default(), Complex::default());
        let mut quadratic = Complex(1.0, 0.0);
        let mut lower_period = false;
        for p in 1..=period {
            let twice_z = Complex(2.0 * z.0, 2.0 * z.1);
            derivative = twice_z.times(derivative);
            derivative.0 += 1.0;
            if p > 1 {
                quadratic = quadratic.times(twice_z);
            }
            z = z.orbit_step(c);
            if p < period && period.is_multiple_of(p) && z.norm() <= ORBIT_TOLERANCE {
                lower_period = true;
            }
        }
        let norm = derivative.norm();
        if !norm.is_finite() || norm == 0.0 {
            return None;
        }
        // Divide using a unit conjugate to avoid squaring a large derivative.
        let step = Complex(z.0 / norm, z.1 / norm)
            .times(Complex(derivative.0 / norm, -derivative.1 / norm));
        let step_norm = step.norm();
        if !step_norm.is_finite() {
            return None;
        }
        if step_norm <= STEP_TOLERANCE && z.norm() <= ORBIT_TOLERANCE {
            // The return map near z=0 has quadratic coefficient B and
            // parameter derivative A. Rescaling gives the parameter scale
            // 1/|AB|; the main cardioid spans one unit along its real axis.
            let size = 1.0 / (norm * quadratic.norm());
            return (!lower_period && size.is_finite() && size > 0.0).then_some(MandelbrotCopy {
                x: c.0,
                y: c.1,
                period,
                size,
            });
        }
        c = Complex(c.0 - step.0, c.1 - step.1);
    }
    None
}

/// A shallow-to-deep selection of primitive real minibrots. Only coarse
/// seeds are stored: each target's period, centre and size are solved here.
pub fn dive_candidates() -> Vec<MandelbrotCopy> {
    [-1.75, -1.941]
        .into_iter()
        .filter_map(|x| find_nucleus(x, 0.0, find_period(x, 0.0, 0.05, MAX_PERIOD)?))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    const AIRPLANE: f64 = -1.754_877_666_246_692_7;

    #[test]
    fn recovers_known_nuclei_and_their_first_returns() {
        for (period, x, y) in [
            (1, 0.0, 0.0),
            (2, -1.0, 0.0),
            (3, AIRPLANE, 0.0),
            (4, -1.310_702_641_336_833, 0.0),
            (4, -1.940_799_806_529_484_8, 0.0),
            (4, -0.156_520_166_833_755, 1.032_247_108_922_832),
            (4, -0.156_520_166_833_755, -1.032_247_108_922_832),
            (4, 0.282_271_390_766_914, 0.530_060_617_578_525),
            (4, 0.282_271_390_766_914, -0.530_060_617_578_525),
        ] {
            let start = (x + 0.0001, y - 0.0001);
            assert_eq!(find_period(start.0, start.1, 0.05, 1000), Some(period));
            assert_eq!(find_period(start.0, start.1, 0.05, period - 1), None);
            let copy = find_nucleus(start.0, start.1, period).unwrap();
            assert_eq!(copy.period, period);
            assert!((copy.x - x).hypot(copy.y - y) < 1e-10, "{copy:?}");
            assert!(copy.size > 0.0);
        }
        let copy = find_nucleus(-1.75, 0.0, 3).unwrap();
        assert!((copy.x - AIRPLANE).abs() < 1e-10);
        assert_eq!(find_period(-1.75, 0.0, 0.05, 1000), Some(3));
    }

    #[test]
    fn rejects_nonconvergence_and_lower_period_roots() {
        // Newton on c^2+c from this point takes more than the iteration budget.
        assert!(find_nucleus(1e30, 0.0, 2).is_none());
        assert!(find_nucleus(-0.5, 0.0, 2).is_none()); // singular derivative
        assert!(find_nucleus(-1.001, 0.0, 4).is_none()); // converges to period 2
        assert!(find_nucleus(0.0, 0.0, 0).is_none());
        assert_eq!(find_period(0.8, 1.0, 0.05, 1000), None);
    }

    #[test]
    fn estimated_size_matches_real_axis_width_of_period_three_component() {
        // The global real Mandelbrot interval doesn't escape on either side
        // of this nucleus. Scan for loss of the *attracting period-three orbit*
        // (escape from the local cardioid, into a satellite or the filament).
        let in_component = |c: f64| {
            let iterate = |z: f64| z * z + c;
            let z = (0..3600).fold(0.0, |z, _| iterate(z));
            let z1 = iterate(z);
            let z2 = iterate(z1);
            (iterate(z2) - z).abs() < 1e-8 && (8.0 * z * z1 * z2).abs() < 1.0
        };
        let boundary = |direction| {
            (1..=400)
                .map(|i| f64::from(i) * 0.0001)
                .find(|step| !in_component(AIRPLANE + direction * step))
                .unwrap()
        };
        let measured_width = boundary(-1.0) + boundary(1.0);
        let estimated = find_nucleus(-1.75, 0.0, 3).unwrap().size;
        assert!((estimated / measured_width - 1.0).abs() < 0.2);
    }
}
