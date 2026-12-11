//! Inert scalar/effect/Number Walls/trajectory owner. No app routing, executor or storage.

#[cfg(debug_assertions)]
#[path = "session_codec_fixture.rs"]
mod codec_fixture;
#[path = "session_effects.rs"]
mod effects;
#[path = "session_param_timeline.rs"]
mod param_timeline;
pub use param_timeline::ParamTimelineToken;
#[path = "session_physical_events.rs"]
mod physical_events;
pub use physical_events::{PhysicalRouting, PhysicalTransaction};
#[path = "session_morph_timeline.rs"]
mod morph_timeline;
pub use morph_timeline::MorphTimelineToken;
#[path = "session_number_wall.rs"]
mod number_wall;
#[path = "session_randomization.rs"]
mod randomization;
pub use number_wall::{RequestGuard, RequestKind, RequestProgress, RequestToken};
#[path = "session_trajectory_jobs.rs"]
mod trajectory_jobs;
pub use trajectory_jobs::{TrajectoryCache, TrajectoryFrame, TrajectoryProgress};
#[path = "session_trajectory.rs"]
mod trajectory;
use crate::trajectory::OrbitTrajectorySettings;
pub use trajectory::CameraInput;
use trajectory::default_camera;

use crate::{number_wall_frame::NumberWallFrame, number_wall_prime::NumberWallPrimeStatus};

use crate::{
    catalog_baseline::{
        CatalogBaseline, Dimension, Module, Parameter, ParameterKind, ParameterValue, Preset,
    },
    normalization::{FiniteView, RawScalar, ViewInput, normalize_parameter, normalize_view},
};
use std::{collections::BTreeMap, fmt, sync::Arc};

pub type RawParams = BTreeMap<String, RawScalar>;

const INITIAL_VIEW: ViewInput = ViewInput {
    zoom: 1.0,
    pan: [0.0; 2],
    rotation: [0.0; 3],
};

#[derive(Debug, Clone, PartialEq)]
pub enum Command {
    Zoom(f64),
    Pan([f64; 2]),
    Rotation([f64; 3]),
    View {
        camera: CameraInput,
        adaptive: bool,
    },
    Param {
        id: String,
        value: RawScalar,
    },
    SelectModule {
        module_id: String,
        reset_view: bool,
        initial_params: RawParams,
    },
    Transparent(bool),
    GlowEnabled(bool),
    GlowSigma(f64),
    GlowIntensity(f64),
    FluidModeEnabled(bool),
    FluidStrength(f64),
    RotationLocked(bool),
    KaleidoscopeEnabled(bool),
    KaleidoscopeSectors(i64),
    KaleidoscopeMirror(bool),
    KaleidoscopeRotation(f64),
    KaleidoscopeMirrorMode(i64),
    /// Ordinary presets normalize against the current module. Legacy Burning
    /// Ship degrees switch to Burning Ship; Number Walls stage a certified load.
    ApplyPreset {
        module_id: String,
        params: RawParams,
        camera: CameraInput,
    },
    /// Missing parameters use schema defaults, not the module default preset.
    Load {
        module_id: Option<String>,
        params: RawParams,
        camera: CameraInput,
        transparent: bool,
    },
    /// Exact text, never a schema-normalized or externally certified prime.
    NumberWallPrime(String),
    ResetParams,
    ResetView,
    ResetSession,
    Unsupported {
        operation: String,
    },
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum SessionError {
    WrongSession,
    StaleRevision,
    RevisionOverflow,
    DeferredOperation,
    UnsupportedModule(String),
    UnsupportedTrajectory,
    UnsupportedOperation(String),
    InvalidCatalog(String),
    InvalidParameterTarget(String),
    Randomization(crate::param_randomization::RandomizationError),
    Physical(crate::physical_events::PhysicalError),
}

impl fmt::Display for SessionError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{self:?}")
    }
}
impl std::error::Error for SessionError {}

/// Detached immutable state. Getters cannot mutate the session or another snapshot.
#[derive(Debug, Clone, PartialEq)]
pub struct Snapshot {
    session_id: u64,
    revision: u64,
    module_id: String,
    params: BTreeMap<String, ParameterValue>,
    view: FiniteView,
    trajectory: Option<OrbitTrajectorySettings>,
    trajectory_generation: u64,
    trajectory_pending: Option<RequestToken>,
    trajectory_status: Option<Result<(), crate::trajectory::TrajectoryError>>,
    trajectory_frame: Option<Arc<TrajectoryFrame>>,
    transparent_background: bool,
    last_adaptive_zoom: f64,
    effects: effects::Effects,
    morph: morph_timeline::MorphTimeline,
    pending: Option<RequestToken>,
    number_wall_status: Option<NumberWallPrimeStatus>,
    number_wall_frame: Option<Arc<NumberWallFrame>>,
    number_wall_randomize_undo: Option<Arc<NumberWallFrame>>,
}

impl Snapshot {
    pub fn session_id(&self) -> u64 {
        self.session_id
    }
    pub fn revision(&self) -> u64 {
        self.revision
    }
    pub fn module_id(&self) -> &str {
        &self.module_id
    }
    pub fn params(&self) -> &BTreeMap<String, ParameterValue> {
        &self.params
    }
    pub fn view(&self) -> FiniteView {
        self.view
    }
    pub fn transparent_background(&self) -> bool {
        self.transparent_background
    }
    pub fn last_adaptive_zoom(&self) -> f64 {
        self.last_adaptive_zoom
    }
}

/// Owns all supported candidate fields together; the validated catalog is shared
/// read-only. Identity allocation and mutation serialization belong to the caller.
#[derive(Debug)]
pub struct Session {
    catalog: Arc<CatalogBaseline>,
    state: Snapshot,
    pending: Option<number_wall::PendingRequest>,
    param_timeline: Option<param_timeline::ParamTimeline>,
    trajectory_request: Option<trajectory_jobs::PendingTrajectory>,
    trajectory_cache: TrajectoryCache,
    physical: crate::physical_events::PhysicalState,
}

impl Session {
    pub fn new(
        catalog: Arc<CatalogBaseline>,
        session_id: u64,
        module_id: &str,
    ) -> Result<Self, SessionError> {
        Self::with_trajectory_cache(catalog, session_id, module_id, TrajectoryCache::default())
    }

    /// Callers share one explicit service across Sessions to share completed samples.
    pub fn with_trajectory_cache(
        catalog: Arc<CatalogBaseline>,
        session_id: u64,
        module_id: &str,
        trajectory_cache: TrajectoryCache,
    ) -> Result<Self, SessionError> {
        let data = module_data(&catalog, module_id)?;
        let camera = default_camera(data.default)?;
        let view = normalize_view(camera.view, INITIAL_VIEW, module_id);
        let mut effects = effects::Effects::default();
        effects.apply_module_policy(module_id);
        let state = Snapshot {
            session_id,
            revision: 0,
            module_id: module_id.into(),
            params: default_params(&data, &RawParams::new()),
            view,
            trajectory: camera.trajectory_for(module_id)?,
            trajectory_generation: 0,
            trajectory_pending: None,
            trajectory_status: None,
            trajectory_frame: None,
            transparent_background: false,
            last_adaptive_zoom: view.zoom(),
            effects,
            morph: morph_timeline::MorphTimeline::default(),
            pending: None,
            number_wall_status: None,
            number_wall_frame: None,
            number_wall_randomize_undo: None,
        };
        Ok(Self {
            catalog,
            state,
            pending: None,
            param_timeline: None,
            trajectory_request: None,
            trajectory_cache,
            physical: crate::physical_events::PhysicalState::default(),
        })
    }

    pub fn snapshot(&self) -> Snapshot {
        self.state.clone()
    }

    /// Evaluate every command in order on a private copy, then publish once.
    /// Even empty batches check identity/revision; valid nonempty no-ops increment.
    pub fn apply_batch(
        &mut self,
        session_id: u64,
        expected_revision: u64,
        commands: &[Command],
    ) -> Result<Snapshot, SessionError> {
        self.apply_batch_animation(session_id, expected_revision, commands, None)
    }

    /// Explicit controller animate/animateModule option. Without this override,
    /// ordinary selections animate and loads do not, matching source defaults.
    pub fn apply_batch_with_module_animation(
        &mut self,
        session_id: u64,
        expected_revision: u64,
        commands: &[Command],
        animate: bool,
    ) -> Result<Snapshot, SessionError> {
        self.apply_batch_animation(session_id, expected_revision, commands, Some(animate))
    }

    fn apply_batch_animation(
        &mut self,
        session_id: u64,
        expected_revision: u64,
        commands: &[Command],
        animate: Option<bool>,
    ) -> Result<Snapshot, SessionError> {
        self.check_owner(session_id, expected_revision)?;
        if commands.is_empty() {
            return Ok(self.snapshot());
        }
        let revision = self
            .state
            .revision
            .checked_add(1)
            .ok_or(SessionError::RevisionOverflow)?;
        let mut candidate = self.state.clone();
        let mut physical = self.physical.clone();
        let mut cancel_param_timeline = false;
        for command in commands {
            cancel_param_timeline |= param_timeline::cancelled_by(&candidate, command);
            let before = candidate.clone();
            if number_wall::plan_command(
                &self.catalog,
                &mut candidate,
                command,
                self.pending.as_ref().map(|p| &p.target),
            )?
            .is_some()
            {
                return Err(SessionError::DeferredOperation);
            }
            morph_timeline::selection(&before, &mut candidate, command, animate)?;
            if before.module_id != candidate.module_id {
                physical.invalidate().map_err(SessionError::Physical)?;
            }
            trajectory_jobs::invalidate_changed(&before, &mut candidate, revision);
        }
        candidate.reserve_terminals(revision)?;
        candidate.revision = revision;
        self.physical = physical;
        if cancel_param_timeline {
            self.param_timeline = None;
        }
        if candidate.pending.is_none() {
            self.pending = None;
        }
        self.publish_candidate(candidate);
        Ok(self.snapshot())
    }
}

struct ModuleData<'a> {
    module: &'a Module,
    parameters: &'a [Parameter],
    default: &'a Preset,
}

fn supported(module_id: &str) -> Result<(), SessionError> {
    match module_id {
        "mandelbrot"
        | "burning_ship"
        | "mandelbulb"
        | "quaternion_julia_3d"
        | "julia"
        | "cantor_set"
        | "recursive_sine_sphere"
        | "kaleidoscope_basic"
        | "kaleidoscope_fractal"
        | "number_wall"
        | "gaussian_prime_lattice"
        | "thomas_attractor"
        | "four_wing"
        | "lorenz_2d" => Ok(()),
        _ => Err(SessionError::UnsupportedModule(module_id.into())),
    }
}

// lib/core/modules/burning_ship_degrees.dart:5-19 (degrees), 22-32 (pan Y).
// These are ingress IDs, not supported Session identities.
const BURNING_SHIP_ALIASES: [(&str, f64, bool); 13] = [
    ("burning_ship_cubic", 3.0, false),
    ("burning_ship_power4", 4.0, true),
    ("burning_ship_power5", 5.0, true),
    ("burning_ship_power6", 6.0, true),
    ("burning_ship_power7", 7.0, true),
    ("f0113_burning_ship_d_7", 7.0, false),
    ("f0114_burning_ship_d_8", 8.0, false),
    ("f0115_burning_ship_d_9", 9.0, false),
    ("f0116_burning_ship_d_10", 10.0, false),
    ("f0117_burning_ship_d_11", 11.0, false),
    ("f0118_burning_ship_d_12", 12.0, false),
    ("f0140_burning_ship_z_2_5", 2.5, false),
    ("f0141_burning_ship_z_1_5", 1.5, false),
];

fn burning_ship_alias(id: &str) -> Option<(f64, bool)> {
    BURNING_SHIP_ALIASES
        .iter()
        .find(|(alias, _, _)| *alias == id)
        .map(|&(_, power, flip_y)| (power, flip_y))
}

fn module_data<'a>(catalog: &'a CatalogBaseline, id: &str) -> Result<ModuleData<'a>, SessionError> {
    supported(id)?;
    catalog_module_data(catalog, id)
}

fn catalog_module_data<'a>(
    catalog: &'a CatalogBaseline,
    id: &str,
) -> Result<ModuleData<'a>, SessionError> {
    let missing = || SessionError::InvalidCatalog(id.into());
    Ok(ModuleData {
        module: catalog
            .modules()
            .payload
            .records
            .iter()
            .find(|m| m.id.as_str() == id)
            .ok_or_else(missing)?,
        parameters: &catalog
            .parameters()
            .payload
            .records
            .iter()
            .find(|p| p.module_id.as_str() == id)
            .ok_or_else(missing)?
            .parameters,
        default: &catalog
            .presets()
            .payload
            .records
            .iter()
            .find(|p| p.module_id.as_str() == id)
            .ok_or_else(missing)?
            .default,
    })
}

fn normalized_params(
    parameters: &[Parameter],
    values: &RawParams,
) -> BTreeMap<String, ParameterValue> {
    parameters
        .iter()
        .map(|p| {
            let default = RawScalar::from(p.default.clone());
            (
                p.id.clone(),
                normalize_parameter(p, values.get(&p.id).unwrap_or(&default)),
            )
        })
        .collect()
}

fn raw_preset_params(preset: &Preset) -> RawParams {
    preset
        .params
        .iter()
        .map(|(k, v)| (k.clone(), v.clone().into()))
        .collect()
}

fn default_params(
    data: &ModuleData<'_>,
    overrides: &RawParams,
) -> BTreeMap<String, ParameterValue> {
    let mut values = raw_preset_params(data.default);
    values.extend(overrides.clone());
    normalized_params(data.parameters, &values)
}

fn apply_burning_ship_alias(
    catalog: &CatalogBaseline,
    state: &mut Snapshot,
    (power, flip_y): (f64, bool),
    mut params: RawParams,
    overrides: &RawParams,
    mut camera: CameraInput,
) -> Result<(), SessionError> {
    let id = "burning_ship";
    let data = module_data(catalog, id)?;
    params.insert("power".into(), RawScalar::Float(power));
    params.extend(overrides.clone());
    if flip_y {
        let [x, y] = camera.view.pan;
        camera.view.pan = [x, -y];
    }
    state.module_id = id.into();
    state.params = normalized_params(data.parameters, &params);
    set_view(state, camera, false)?;
    state.effects.apply_module_policy(id);
    Ok(())
}

fn set_view(state: &mut Snapshot, camera: CameraInput, adaptive: bool) -> Result<(), SessionError> {
    state.trajectory = camera.trajectory_for(&state.module_id)?;
    let current = ViewInput {
        zoom: state.view.zoom(),
        pan: state.view.pan(),
        rotation: state.view.rotation(),
    };
    state.view = normalize_view(camera.view, current, &state.module_id);
    if !adaptive {
        state.last_adaptive_zoom = state.view.zoom();
    }
    Ok(())
}

fn reset_view(state: &mut Snapshot) {
    state.trajectory = None;
    state.view = normalize_view(INITIAL_VIEW, INITIAL_VIEW, &state.module_id);
    state.last_adaptive_zoom = state.view.zoom();
}

fn apply_command(
    catalog: &CatalogBaseline,
    state: &mut Snapshot,
    command: &Command,
) -> Result<(), SessionError> {
    match command {
        Command::Zoom(zoom) => {
            let camera = ViewInput {
                zoom: *zoom,
                pan: state.view.pan(),
                rotation: state.view.rotation(),
            };
            set_view(
                state,
                CameraInput {
                    trajectory: state.trajectory,
                    ..camera.into()
                },
                true,
            )?;
            adaptive_iterations(catalog, state)?;
        }
        Command::Pan(pan) => {
            let camera = ViewInput {
                zoom: state.view.zoom(),
                pan: *pan,
                rotation: state.view.rotation(),
            };
            set_view(
                state,
                CameraInput {
                    trajectory: state.trajectory,
                    ..camera.into()
                },
                false,
            )?;
        }
        Command::Rotation(rotation) => {
            let camera = ViewInput {
                zoom: state.view.zoom(),
                pan: state.view.pan(),
                rotation: *rotation,
            };
            set_view(
                state,
                CameraInput {
                    trajectory: state.trajectory,
                    ..camera.into()
                },
                false,
            )?;
        }
        Command::View { camera, adaptive } => {
            set_view(state, *camera, *adaptive)?;
            if *adaptive {
                adaptive_iterations(catalog, state)?;
            }
        }
        Command::Param { id, value } => {
            let data = module_data(catalog, &state.module_id)?;
            if let Some(schema) = data.parameters.iter().find(|p| p.id == *id) {
                state
                    .params
                    .insert(id.clone(), normalize_parameter(schema, value));
            }
        }
        Command::SelectModule {
            module_id,
            reset_view: reset,
            initial_params,
        } => {
            if let Some(alias) = burning_ship_alias(module_id) {
                let preset = catalog_module_data(catalog, module_id)?.default;
                state.number_wall_randomize_undo = None;
                return apply_burning_ship_alias(
                    catalog,
                    state,
                    alias,
                    raw_preset_params(preset),
                    initial_params,
                    default_camera(preset)?,
                );
            }
            let data = module_data(catalog, module_id)?;
            if module_id != "number_wall" {
                state.number_wall_randomize_undo = None;
            }
            if state.module_id != *module_id {
                state.module_id = module_id.clone();
                state.params = default_params(&data, initial_params);
                set_view(state, default_camera(data.default)?, false)?;
                state.effects.apply_module_policy(module_id);
            }
            if *reset {
                reset_view(state);
            }
        }
        Command::Transparent(value) => state.transparent_background = *value,
        Command::GlowEnabled(value) => state.effects.glow_enabled = *value,
        Command::GlowSigma(value) => {
            state.effects.glow_sigma = effects::bounded(*value, state.effects.glow_sigma, 0.1, 5.0);
        }
        Command::GlowIntensity(value) => {
            state.effects.glow_intensity =
                effects::bounded(*value, state.effects.glow_intensity, 0.0, 1.0);
        }
        Command::FluidModeEnabled(value) => state.effects.fluid_mode_enabled = *value,
        Command::FluidStrength(value) => {
            state.effects.fluid_strength =
                effects::bounded(*value, state.effects.fluid_strength, 0.0, 2.0);
        }
        Command::RotationLocked(value) => state.effects.rotation_locked = *value,
        Command::KaleidoscopeEnabled(value) => {
            state.effects.kaleidoscope.enabled =
                *value || effects::is_forced_module(&state.module_id);
        }
        Command::KaleidoscopeSectors(value) => {
            let clamped = (*value).clamp(4, 16);
            state.effects.kaleidoscope.sectors = clamped - clamped % 2;
        }
        Command::KaleidoscopeMirror(value) => state.effects.kaleidoscope.mirror = *value,
        Command::KaleidoscopeRotation(value) => {
            if value.is_finite() {
                state.effects.kaleidoscope.rotation = *value;
            }
        }
        Command::KaleidoscopeMirrorMode(value) => {
            state.effects.kaleidoscope.mirror_mode = (*value).clamp(0, 3);
        }
        Command::ApplyPreset {
            module_id,
            params,
            camera,
        } => {
            if let Some(alias) = burning_ship_alias(module_id) {
                return apply_burning_ship_alias(
                    catalog,
                    state,
                    alias,
                    RawParams::new(),
                    params,
                    *camera,
                );
            }
            supported(module_id)?;
            let data = module_data(catalog, &state.module_id)?;
            state.params = normalized_params(data.parameters, params);
            set_view(state, *camera, false)?;
        }
        Command::Load {
            module_id,
            params,
            camera,
            transparent,
        } => {
            let id = module_id.as_deref().unwrap_or(&state.module_id);
            if let Some(alias) = burning_ship_alias(id) {
                state.number_wall_randomize_undo = None;
                state.transparent_background = *transparent;
                return apply_burning_ship_alias(
                    catalog,
                    state,
                    alias,
                    RawParams::new(),
                    params,
                    *camera,
                );
            }
            let data = module_data(catalog, id)?;
            state.module_id = id.into();
            if state.module_id != "number_wall" {
                state.number_wall_randomize_undo = None;
            }
            state.effects.apply_module_policy(&state.module_id);
            state.params = normalized_params(data.parameters, params);
            set_view(state, *camera, false)?;
            state.transparent_background = *transparent;
        }
        Command::ResetParams => {
            state.params =
                default_params(&module_data(catalog, &state.module_id)?, &RawParams::new());
        }
        Command::ResetView => reset_view(state),
        Command::ResetSession => {
            let data = module_data(catalog, &state.module_id)?;
            state.params = default_params(&data, &RawParams::new());
            // fractal_controller.dart:615-622 keeps Mandelbulb's preset framing.
            // Burning Ship already uses this reset; Mandelbrot stays neutral.
            if matches!(state.module_id.as_str(), "burning_ship" | "mandelbulb") {
                set_view(state, default_camera(data.default)?, false)?;
            } else {
                reset_view(state);
            }
            state.transparent_background = false;
            state.effects.rotation_locked = false;
        }
        Command::NumberWallPrime(_) => {
            return Err(SessionError::DeferredOperation);
        }
        Command::Unsupported { operation } => {
            return Err(SessionError::UnsupportedOperation(operation.clone()));
        }
    }
    Ok(())
}

fn adaptive_iterations(
    catalog: &CatalogBaseline,
    state: &mut Snapshot,
) -> Result<(), SessionError> {
    let zoom = state.view.zoom();
    let zooming_in = zoom > state.last_adaptive_zoom * 1.01;
    state.last_adaptive_zoom = zoom;
    let data = module_data(catalog, &state.module_id)?;
    if !zooming_in || !matches!(data.module.dimension, Dimension::TwoD) {
        return Ok(());
    }
    let Some(schema) = data
        .parameters
        .iter()
        .find(|p| p.id == "iterations" && p.kind == ParameterKind::Integer)
    else {
        return Ok(());
    };
    let numeric = |value: &ParameterValue| match value {
        ParameterValue::Number(n) => n.as_f64(),
        _ => None,
    };
    let (Some(base), Some(min), Some(max), Some(current)) = (
        numeric(&schema.default),
        schema.min.as_f64(),
        schema.max.as_f64(),
        state.params.get("iterations").and_then(numeric),
    ) else {
        return Ok(());
    };
    let (base, min, max, current) = (base.round(), min.round(), max.round(), current.round());
    if ![base, min, max, current].iter().all(|n| n.is_finite()) || min > max {
        return Ok(());
    }
    let extra = ((zoom.max(1.0).ln() / std::f64::consts::LN_2) * 48.0)
        .round()
        .max(0.0);
    let target = (((base + extra + 3.0) / 4.0).trunc() * 4.0).clamp(min, max);
    if target <= current {
        return Ok(());
    }
    let delta = target - current;
    let step = if delta >= 256.0 {
        64.0
    } else if delta >= 96.0 {
        32.0
    } else if delta >= 32.0 {
        16.0
    } else {
        8.0
    };
    let next = (current + step).clamp(min, max);
    if next > current {
        state.params.insert(
            "iterations".into(),
            normalize_parameter(schema, &RawScalar::Float(next)),
        );
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pending_requests_reserve_terminal_revision_capacity() {
        let catalog = Arc::new(
            CatalogBaseline::from_jsons(
                include_str!("../../../../migration/baseline/modules.json"),
                include_str!("../../../../migration/baseline/parameters.json"),
                include_str!("../../../../migration/baseline/presets.json"),
                include_str!("../../../../migration/baseline/capabilities.json"),
            )
            .unwrap(),
        );
        let command = Command::Load {
            module_id: Some("number_wall".into()),
            params: [
                ("prime", RawScalar::Text("97".into())),
                ("rows", RawScalar::Number(4.into())),
                ("columns", RawScalar::Number(16.into())),
                ("columnStart", RawScalar::Number(3.into())),
            ]
            .into_iter()
            .map(|(k, v)| (k.into(), v))
            .collect(),
            camera: INITIAL_VIEW.into(),
            transparent: true,
        };
        for termination in ["complete", "edit", "cancel"] {
            let mut session = Session::new(catalog.clone(), 1, "mandelbrot").unwrap();
            // Only white-box setup; all mutations under test use production seams.
            session.state.revision = u64::MAX - 2;
            let token = session
                .begin_number_wall(1, u64::MAX - 2, &command, RequestGuard::new(true), 100_000)
                .unwrap()
                .unwrap();
            let pending = session.snapshot();
            assert_eq!(pending.revision(), u64::MAX - 1);
            assert_eq!(
                session.begin_number_wall(
                    1,
                    u64::MAX - 1,
                    &command,
                    RequestGuard::new(true),
                    100_000
                ),
                Err(SessionError::RevisionOverflow)
            );
            assert_eq!(
                session.apply_batch(1, u64::MAX - 1, &[Command::Transparent(false)]),
                Err(SessionError::RevisionOverflow)
            );
            assert_eq!(session.snapshot(), pending);
            if termination == "cancel" {
                assert_eq!(
                    session.cancel_number_wall(1, u64::MAX - 1, token).unwrap(),
                    RequestProgress::Finished(NumberWallPrimeStatus::Cancelled)
                );
                let done = session.snapshot();
                assert_eq!(
                    session.cancel_number_wall(1, u64::MAX, token).unwrap(),
                    RequestProgress::Finished(NumberWallPrimeStatus::Cancelled)
                );
                assert_eq!(session.snapshot(), done);
            } else if termination == "edit" {
                let done = session
                    .apply_batch(1, u64::MAX - 1, &[Command::Rotation([0.0; 3])])
                    .unwrap();
                assert_eq!(
                    done.number_wall_status(),
                    Some(NumberWallPrimeStatus::Cancelled)
                );
                assert_eq!(
                    session
                        .advance_number_wall(1, u64::MAX, token, 1024)
                        .unwrap(),
                    RequestProgress::Finished(NumberWallPrimeStatus::Cancelled)
                );
            } else {
                loop {
                    match session
                        .advance_number_wall(1, u64::MAX - 1, token, 1024)
                        .unwrap()
                    {
                        RequestProgress::Pending => assert_eq!(session.snapshot(), pending),
                        RequestProgress::Finished(status) => {
                            assert_eq!(status, NumberWallPrimeStatus::VerifiedPrime);
                            break;
                        }
                    }
                }
            }
            assert_eq!(session.snapshot().revision(), u64::MAX);
            assert_eq!(session.snapshot().number_wall_pending(), None);
        }
        for revision in [u64::MAX - 1, u64::MAX] {
            let mut session = Session::new(catalog.clone(), 1, "mandelbrot").unwrap();
            session.state.revision = revision;
            let before = session.snapshot();
            assert_eq!(
                session.begin_number_wall(1, revision, &command, RequestGuard::new(true), 100_000),
                Err(SessionError::RevisionOverflow)
            );
            assert_eq!(session.snapshot(), before);
            if revision == u64::MAX {
                assert_eq!(
                    session.randomize_params(1, revision, 42),
                    Err(SessionError::RevisionOverflow)
                );
                assert_eq!(session.snapshot(), before);
            }
        }

        let mut session = Session::new(catalog, 1, "number_wall").unwrap();
        let token = session
            .begin_number_wall(1, 0, &command, RequestGuard::new(true), 100_000)
            .unwrap()
            .unwrap();
        while matches!(
            session.advance_number_wall(1, 1, token, 1024).unwrap(),
            RequestProgress::Pending
        ) {}
        let original = session.snapshot();
        let token = session
            .begin_number_wall_randomization(1, 2, 42, RequestGuard::new(true), 100_000)
            .unwrap()
            .unwrap();
        while matches!(
            session.advance_number_wall(1, 3, token, 1024).unwrap(),
            RequestProgress::Pending
        ) {}
        session.state.revision = u64::MAX - 2;
        let token = session
            .begin_number_wall_randomization(1, u64::MAX - 2, 1, RequestGuard::new(true), 100_000)
            .unwrap()
            .unwrap();
        let pending = session.snapshot();
        assert_eq!(
            session.begin_number_wall_randomization(
                1,
                u64::MAX - 1,
                0,
                RequestGuard::new(true),
                100_000
            ),
            Err(SessionError::RevisionOverflow)
        );
        assert_eq!(session.snapshot(), pending);
        assert!(
            session
                .undo_number_wall_randomization(1, u64::MAX - 1)
                .unwrap()
        );
        assert_eq!(session.snapshot().params(), original.params());
        assert_eq!(
            session
                .advance_number_wall(1, u64::MAX, token, 1024)
                .unwrap(),
            RequestProgress::Finished(NumberWallPrimeStatus::Cancelled)
        );
        assert!(!session.undo_number_wall_randomization(1, u64::MAX).unwrap());
        // Overflow must preserve the undo frame, not consume it before checking.
        session.state = pending;
        session.state.pending = None;
        session.state.revision = u64::MAX;
        let before = session.snapshot();
        assert_eq!(
            session.undo_number_wall_randomization(1, u64::MAX),
            Err(SessionError::RevisionOverflow)
        );
        assert_eq!(session.snapshot(), before);
        session.state.revision = u64::MAX - 1;
        assert!(
            session
                .undo_number_wall_randomization(1, u64::MAX - 1)
                .unwrap()
        );
        assert_eq!(session.snapshot().params(), original.params());
    }

    #[test]
    fn trajectory_reservations_cover_admission_edits_timelines_and_both_terminal_owners() {
        let catalog = Arc::new(
            CatalogBaseline::from_jsons(
                include_str!("../../../../migration/baseline/modules.json"),
                include_str!("../../../../migration/baseline/parameters.json"),
                include_str!("../../../../migration/baseline/presets.json"),
                include_str!("../../../../migration/baseline/capabilities.json"),
            )
            .unwrap(),
        );
        for terminal in [
            "complete",
            "cancel",
            "revoke",
            "invalidate",
            "diverge",
            "cached",
        ] {
            let mut s = Session::new(catalog.clone(), 1, "thomas_attractor").unwrap();
            let d = s.snapshot().trajectory().unwrap();
            let settings = OrbitTrajectorySettings::new(
                d.system(),
                if terminal == "diverge" {
                    [1e13; 3].into()
                } else {
                    d.seed()
                },
                d.step_size(),
                0,
                256,
                d.projection(),
            )
            .unwrap();
            s.apply_batch(
                1,
                0,
                &[Command::View {
                    camera: CameraInput {
                        trajectory: Some(settings),
                        ..INITIAL_VIEW.into()
                    },
                    adaptive: false,
                }],
            )
            .unwrap();
            if terminal == "cached" {
                let token = s
                    .begin_trajectory(1, 1, RequestGuard::new(true))
                    .unwrap()
                    .unwrap();
                while matches!(
                    s.advance_trajectory(1, 2, token).unwrap(),
                    TrajectoryProgress::Pending { .. }
                ) {}
            }
            let timeline = s
                .start_param_timeline(1, s.snapshot().revision(), s.snapshot().params().clone())
                .unwrap();
            s.state.revision = u64::MAX - 2; // White-box setup; mutations use public seams.
            let guard = RequestGuard::new(true);
            let token = s
                .begin_trajectory(1, u64::MAX - 2, guard.clone())
                .unwrap()
                .unwrap();
            let before = s.snapshot();
            assert_eq!(
                s.begin_trajectory(1, before.revision(), RequestGuard::new(true)),
                Err(SessionError::RevisionOverflow)
            );
            assert_eq!(
                s.apply_batch(1, before.revision(), &[Command::Zoom(3.0)]),
                Err(SessionError::RevisionOverflow)
            );
            assert_eq!(
                s.start_param_timeline(1, before.revision(), before.params().clone()),
                Err(SessionError::RevisionOverflow)
            );
            assert_eq!(
                s.tick_param_timeline(1, before.revision(), timeline),
                Err(SessionError::RevisionOverflow)
            );
            assert_eq!(
                s.cancel_param_timeline(1, before.revision(), timeline),
                Err(SessionError::RevisionOverflow)
            );
            assert_eq!(s.snapshot(), before);
            match terminal {
                "cancel" => {
                    s.cancel_trajectory(1, before.revision(), token).unwrap();
                }
                "invalidate" => {
                    s.apply_batch(1, before.revision(), &[Command::ResetSession])
                        .unwrap();
                }
                _ => {
                    if terminal == "revoke" {
                        guard.revoke();
                    }
                    let result = loop {
                        if let TrajectoryProgress::Finished(result) =
                            s.advance_trajectory(1, before.revision(), token).unwrap()
                        {
                            break result;
                        }
                    };
                    match terminal {
                        "revoke" => {
                            assert_eq!(result, Err(crate::trajectory::TrajectoryError::Cancelled))
                        }
                        "diverge" => assert_eq!(
                            result,
                            Err(crate::trajectory::TrajectoryError::SafetyBounds)
                        ),
                        _ => assert_eq!(result.unwrap().cache_hit(), terminal == "cached"),
                    }
                }
            }
            assert_eq!(s.snapshot().revision(), u64::MAX);
            assert_eq!(s.snapshot().trajectory_pending(), None);
            let done = s.snapshot();
            assert_eq!(
                s.begin_trajectory(1, u64::MAX, RequestGuard::new(true)),
                Err(if terminal == "invalidate" {
                    SessionError::UnsupportedTrajectory
                } else {
                    SessionError::RevisionOverflow
                })
            );
            assert_eq!(s.snapshot(), done);
        }
        // Two independent requests reserve two terminal revisions, in either order.
        for trajectory_first in [false, true] {
            let mut s = Session::new(catalog.clone(), 1, "thomas_attractor").unwrap();
            let trajectory = s
                .begin_trajectory(1, 0, RequestGuard::new(true))
                .unwrap()
                .unwrap();
            let load = Command::Load {
                module_id: Some("number_wall".into()),
                params: [
                    ("prime".into(), RawScalar::Text("97".into())),
                    ("rows".into(), RawScalar::Number(4.into())),
                    ("columns".into(), RawScalar::Number(16.into())),
                    ("columnStart".into(), RawScalar::Number(3.into())),
                ]
                .into_iter()
                .collect(),
                camera: INITIAL_VIEW.into(),
                transparent: false,
            };
            s.state.revision = u64::MAX - 2;
            let before = s.snapshot();
            assert_eq!(
                s.begin_number_wall(
                    1,
                    before.revision(),
                    &load,
                    RequestGuard::new(true),
                    100_000
                ),
                Err(SessionError::RevisionOverflow)
            );
            assert_eq!(s.snapshot(), before);
            s.state.revision = u64::MAX - 3;
            let wall = s
                .begin_number_wall(1, u64::MAX - 3, &load, RequestGuard::new(true), 100_000)
                .unwrap()
                .unwrap();
            if trajectory_first {
                while matches!(
                    s.advance_trajectory(1, u64::MAX - 2, trajectory).unwrap(),
                    TrajectoryProgress::Pending { .. }
                ) {}
                assert_eq!(s.snapshot().revision(), u64::MAX - 1);
            }
            while matches!(
                s.advance_number_wall(1, s.snapshot().revision(), wall, 1024)
                    .unwrap(),
                RequestProgress::Pending
            ) {}
            assert_eq!(
                s.snapshot().revision(),
                if trajectory_first {
                    u64::MAX
                } else {
                    u64::MAX - 1
                }
            );
            assert_eq!(s.snapshot().trajectory_pending(), None);
            assert_eq!(
                s.advance_trajectory(1, s.snapshot().revision(), trajectory)
                    .unwrap(),
                TrajectoryProgress::Finished(Err(crate::trajectory::TrajectoryError::Cancelled))
            );
        }
    }

    #[test]
    fn revision_exhaustion_rejects_at_the_transaction_seam() {
        let catalog = CatalogBaseline::from_jsons(
            include_str!("../../../../migration/baseline/modules.json"),
            include_str!("../../../../migration/baseline/parameters.json"),
            include_str!("../../../../migration/baseline/presets.json"),
            include_str!("../../../../migration/baseline/capabilities.json"),
        )
        .unwrap();
        let mut session = Session::new(Arc::new(catalog), 1, "mandelbrot").unwrap();
        session
            .apply_physical(
                1,
                0,
                Some([300.0, 240.0]),
                &[crate::physical_events::PhysicalEvent {
                    sequence: 0,
                    source_us: Some(0),
                    consumed: false,
                    input: crate::physical_events::PhysicalInput::Pointer {
                        id: 1,
                        local: [80.0, 80.0],
                        phase: crate::physical_events::PointerPhase::Down,
                        kind: crate::physical_events::PointerKind::Touch,
                        buttons: 1,
                    },
                }],
            )
            .unwrap();
        // White-box setup only: production construction always starts at zero.
        session.state.revision = u64::MAX - 1;
        let last = session
            .apply_batch(1, u64::MAX - 1, &[Command::Transparent(false)])
            .unwrap();
        assert_eq!(last.revision(), u64::MAX);
        assert_eq!(session.apply_batch(1, u64::MAX, &[]), Ok(last.clone()));
        assert_eq!(
            session.apply_batch(1, u64::MAX, &[Command::Zoom(32.0), Command::ResetSession]),
            Err(SessionError::RevisionOverflow)
        );
        assert_eq!(session.snapshot(), last);

        // Raw transactions reserve revision capacity before publishing hidden anchors.
        let physical = session.physical.clone();
        assert_eq!(
            session.apply_physical(
                1,
                u64::MAX,
                Some([300.0, 240.0]),
                &[crate::physical_events::PhysicalEvent {
                    sequence: 1,
                    source_us: Some(16000),
                    consumed: false,
                    input: crate::physical_events::PhysicalInput::Pointer {
                        id: 1,
                        local: [120.0, 100.0],
                        phase: crate::physical_events::PointerPhase::Move,
                        kind: crate::physical_events::PointerKind::Touch,
                        buttons: 1,
                    },
                },]
            ),
            Err(SessionError::RevisionOverflow)
        );
        assert_eq!(session.physical, physical);
        assert_eq!(session.snapshot(), last);

        // Overflow must not consume a tick, replace its generation or cancel it.
        session.state.revision = 0;
        for id in ["julia", "mandelbrot"] {
            session
                .apply_batch(
                    1,
                    session.state.revision,
                    &[Command::SelectModule {
                        module_id: id.into(),
                        reset_view: false,
                        initial_params: RawParams::new(),
                    }],
                )
                .unwrap();
        }
        let morph = session.snapshot().morph_timeline_token().unwrap();
        let mut target = session.state.params.clone();
        target.insert("iterations".into(), ParameterValue::Number(438.into()));
        let token = session
            .start_param_timeline(1, session.state.revision, target.clone())
            .unwrap();
        session.state.revision = u64::MAX;
        let before = session.snapshot();
        let timeline = session.param_timeline.clone();
        assert_eq!(
            session.tick_morph_timeline(1, u64::MAX, morph),
            Err(SessionError::RevisionOverflow)
        );
        assert_eq!(
            session.cancel_morph_timeline(1, u64::MAX, morph),
            Err(SessionError::RevisionOverflow)
        );
        assert_eq!(
            session.apply_batch(
                1,
                u64::MAX,
                &[Command::SelectModule {
                    module_id: "julia".into(),
                    reset_view: false,
                    initial_params: RawParams::new(),
                }]
            ),
            Err(SessionError::RevisionOverflow)
        );
        assert_eq!(
            session.start_param_timeline(1, u64::MAX, target),
            Err(SessionError::RevisionOverflow)
        );
        assert_eq!(
            session.tick_param_timeline(1, u64::MAX, token),
            Err(SessionError::RevisionOverflow)
        );
        assert_eq!(
            session.cancel_param_timeline(1, u64::MAX, token),
            Err(SessionError::RevisionOverflow)
        );
        assert_eq!(
            session.apply_batch(1, u64::MAX, &[Command::ResetParams]),
            Err(SessionError::RevisionOverflow)
        );
        assert_eq!(session.snapshot(), before);
        assert_eq!(session.param_timeline, timeline);
        session.state.revision = u64::MAX - 1;
        let ticked = session.tick_param_timeline(1, u64::MAX - 1, token).unwrap();
        assert_eq!(ticked.revision(), u64::MAX);
        assert_eq!(
            ticked.params()["iterations"],
            ParameterValue::Number(357.into())
        );
    }
}
