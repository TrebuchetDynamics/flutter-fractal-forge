use fractal_core::{
    catalog_baseline::{CatalogBaseline, ParameterValue},
    normalization::ViewInput,
    number_wall_prime::NumberWallPrimeStatus,
    session::{Command, RawParams, RequestGuard, RequestProgress, Session, SessionError, Snapshot},
};
use serde_json::{Value, json};
use std::{collections::BTreeMap, sync::Arc};

const SESSION: u64 = 7;
const FAMILIES: [&str; 2] = ["mandelbulb", "quaternion_julia_3d"];
type Params = BTreeMap<String, ParameterValue>;

const BASELINE_PRESETS: &str = include_str!("../../../../migration/baseline/presets.json");

fn catalog_with_presets(presets: &str) -> Arc<CatalogBaseline> {
    Arc::new(
        CatalogBaseline::from_jsons(
            include_str!("../../../../migration/baseline/modules.json"),
            include_str!("../../../../migration/baseline/parameters.json"),
            presets,
            include_str!("../../../../migration/baseline/capabilities.json"),
        )
        .unwrap(),
    )
}

fn session_oracle_catalog() -> Arc<CatalogBaseline> {
    // module_semantics_oracle.dart's _RetainedRegistry selects the live Mandelbrot
    // default (core_escape_time_family.dart:11-14); explicit loads still use the
    // retained preset. Match that caller setup only for the session scenarios.
    let mut presets: Value = serde_json::from_str(BASELINE_PRESETS).unwrap();
    let mandelbrot = presets["payload"]["records"]
        .as_array_mut()
        .unwrap()
        .iter_mut()
        .find(|record| record["module_id"] == "mandelbrot")
        .unwrap();
    mandelbrot["default"]["params"]["colorScheme"] = json!(1);
    let view = &mut mandelbrot["default"]["view"];
    view["panX"] = json!(-0.747);
    view["panY"] = json!(0.1);
    view["zoom"] = json!(8.0);
    catalog_with_presets(&presets.to_string())
}

fn oracle() -> Value {
    serde_json::from_str(include_str!(
        "../../../../migration/oracles/module-semantics.json"
    ))
    .unwrap()
}

fn param(value: &Value) -> ParameterValue {
    serde_json::from_value(value.clone()).unwrap()
}

fn raw_params(value: &Value) -> RawParams {
    value
        .as_object()
        .unwrap()
        .iter()
        .map(|(id, v)| (id.clone(), param(v).into()))
        .collect()
}

fn view(value: &Value) -> ViewInput {
    let get = |key| value[key].as_f64().unwrap();
    ViewInput {
        zoom: get("zoom"),
        pan: [get("panX"), get("panY")],
        rotation: [get("rotX"), get("rotY"), get("rotZ")],
    }
}

fn assert_state(snapshot: &Snapshot, expected: &Value, label: &str) {
    assert_eq!(
        snapshot.module_id(),
        expected["module"].as_str().unwrap(),
        "{label}"
    );
    let params: Params = serde_json::from_value(expected["params"].clone()).unwrap();
    assert_eq!(snapshot.params(), &params, "{label}");
    let (actual, expected_view) = (snapshot.view(), view(&expected["view"]));
    for (a, b) in [actual.zoom()]
        .into_iter()
        .chain(actual.pan())
        .chain(actual.rotation())
        .zip(
            [expected_view.zoom]
                .into_iter()
                .chain(expected_view.pan)
                .chain(expected_view.rotation),
        )
    {
        assert!(
            (a - b).abs() < 1e-8,
            "{label}: {actual:?} != {expected_view:?}"
        );
    }
    assert_eq!(
        snapshot.transparent_background(),
        expected["transparentBackground"],
        "{label}"
    );
    assert_eq!(
        snapshot.rotation_locked(),
        expected["rotationLocked"],
        "{label}"
    );
    assert_eq!(
        json!({
            "glowEnabled": snapshot.glow_enabled(),
            "glowSigma": snapshot.glow_sigma(),
            "glowIntensity": snapshot.glow_intensity(),
            "fluidModeEnabled": snapshot.fluid_mode_enabled(),
            "fluidStrength": snapshot.fluid_strength(),
        }),
        expected["effects"],
        "{label}"
    );
    assert_eq!(
        json!({
            "enabled": snapshot.kaleidoscope_enabled(),
            "sectors": snapshot.kaleidoscope_sectors(),
            "mirror": snapshot.kaleidoscope_mirror(),
            "mirrorMode": snapshot.kaleidoscope_mirror_mode(),
            "rotation": snapshot.kaleidoscope_rotation(),
        }),
        expected["kaleidoscope"],
        "{label}"
    );
    assert_eq!(
        json!({
            "previousModuleId": snapshot.previous_module_id(),
            "isMorphing": snapshot.is_morphing(),
            "progress": snapshot.morph_progress(),
        }),
        expected["morph"],
        "{label}"
    );
    assert_eq!(
        snapshot.number_wall_pending().is_some(),
        expected["numberWall"]["pending"],
        "{label}"
    );
    let status = match expected["numberWall"]["status"].as_str() {
        None => None,
        Some("verifiedPrime") => Some(NumberWallPrimeStatus::VerifiedPrime),
        other => panic!("{label}: unknown status {other:?}"),
    };
    assert_eq!(snapshot.number_wall_status(), status, "{label}");
}

fn replay_step(session: &mut Session, step: &Value, label: &str) -> Snapshot {
    let revision = session.snapshot().revision();
    let input = &step["input"];
    let flag = |key| input[key].as_bool().unwrap();
    let text = |key| input[key].as_str().unwrap().to_owned();
    let op = step["op"].as_str().unwrap();
    let (command, animate) = match op {
        "selectModule" => (
            Command::SelectModule {
                module_id: text("moduleId"),
                reset_view: flag("resetView"),
                initial_params: raw_params(&input["initialParams"]),
            },
            Some(flag("animate")),
        ),
        "loadState" => {
            assert_eq!(step["result"], true, "{label}");
            let module = input["moduleId"]
                .as_str()
                .or(input["module"].as_str())
                .unwrap();
            let load = Command::Load {
                module_id: Some(module.into()),
                params: raw_params(&input["params"]),
                camera: view(&input["view"]).into(),
                transparent: flag("transparentBackground"),
            };
            if module == "number_wall" {
                assert!(!flag("animateModule"), "{label}");
                let token = session
                    .begin_number_wall(SESSION, revision, &load, RequestGuard::new(true), 100_000)
                    .unwrap_or_else(|err| panic!("{label}: {err}"))
                    .expect("wall load must stage a request");
                for _ in 0..32 {
                    if let RequestProgress::Finished(status) = session
                        .advance_number_wall(SESSION, session.snapshot().revision(), token, 4096)
                        .unwrap()
                    {
                        assert_eq!(status, NumberWallPrimeStatus::VerifiedPrime, "{label}");
                        return session.snapshot();
                    }
                }
                panic!("{label}: wall request did not finish");
            }
            (load, Some(flag("animateModule")))
        }
        "applyPreset" => (
            Command::ApplyPreset {
                module_id: text("moduleId"),
                params: raw_params(&input["params"]),
                camera: view(&input["view"]).into(),
            },
            None,
        ),
        "updateParam" => (
            Command::Param {
                id: text("id"),
                value: param(&input["value"]).into(),
            },
            None,
        ),
        "resetParams" => (Command::ResetParams, None),
        "resetView" => (Command::ResetView, None),
        "resetSession" => (Command::ResetSession, None),
        "updateZoom" => (Command::Zoom(input["zoom"].as_f64().unwrap()), None),
        "setTransparentBackground" => (Command::Transparent(flag("value")), None),
        "setRotationLocked" => (Command::RotationLocked(flag("value")), None),
        "setGlowEnabled" => (Command::GlowEnabled(flag("value")), None),
        "setFluidModeEnabled" => (Command::FluidModeEnabled(flag("value")), None),
        "setKaleidoscopeEnabled" => (Command::KaleidoscopeEnabled(flag("value")), None),
        "randomizeParams" => {
            assert!(!flag("animate"), "{label}");
            return session
                .randomize_params(SESSION, revision, input["seed"].as_i64().unwrap())
                .unwrap_or_else(|err| panic!("{label}: {err}"));
        }
        other => panic!("{label}: unknown operation {other}"),
    };
    let previous = session.snapshot();
    let mut snapshot = match animate {
        Some(value) => {
            session.apply_batch_with_module_animation(SESSION, revision, &[command], value)
        }
        None => session.apply_batch(SESSION, revision, &[command]),
    }
    .unwrap_or_else(|err| panic!("{label}: {err}"));
    // The Dart oracle runs in _isTest and skips the timer in
    // fractal_controller.dart:400-406. Check the real start, then compare the
    // equivalent settled state without asking Session to mimic test mode.
    if animate == Some(true) && previous.module_id() != snapshot.module_id() {
        assert_eq!(
            snapshot.previous_module_id(),
            Some(previous.module_id()),
            "{label}"
        );
        assert_eq!(snapshot.morph_progress(), 0.0, "{label}");
        let token = snapshot.morph_timeline_token().unwrap();
        for _ in 0..36 {
            snapshot = session
                .tick_morph_timeline(SESSION, snapshot.revision(), token)
                .unwrap();
        }
    }
    snapshot
}

#[test]
fn both_3d_families_replay_every_module_semantics_checkpoint() {
    let baseline = catalog_with_presets(BASELINE_PRESETS);
    let session_catalog = session_oracle_catalog();
    let mut replayed = Vec::new();
    for scenario in oracle()["scenarios"].as_array().unwrap() {
        let id = scenario["id"].as_str().unwrap();
        let (family, kind) = id.split_once('/').unwrap();
        if !FAMILIES.contains(&family) {
            continue;
        }
        replayed.push(id.to_owned());
        let catalog = if kind == "session" {
            &session_catalog
        } else {
            &baseline
        };
        let mut session = Session::new(catalog.clone(), SESSION, "mandelbrot").unwrap();
        for step in scenario["steps"].as_array().unwrap() {
            let label = format!("{id}/{}({})", step["seq"], step["op"]);
            let snapshot = replay_step(&mut session, step, &label);
            assert_state(&snapshot, &step["state"], &label);
            if snapshot.module_id() == "mandelbrot" {
                let (palette, pan, zoom) = match step["op"].as_str().unwrap() {
                    "selectModule" => (1, [-0.747, 0.1], 8.0),
                    "loadState" => (0, [-0.5, 0.0], 0.35),
                    op => panic!("{label}: unexpected Mandelbrot operation {op}"),
                };
                assert_eq!(
                    snapshot.params()["colorScheme"],
                    param(&json!(palette)),
                    "{label}"
                );
                for (actual, expected) in snapshot.view().pan().into_iter().zip(pan) {
                    assert!((actual - expected).abs() < 1e-8, "{label}: pan");
                }
                assert!(
                    (snapshot.view().zoom() - zoom).abs() < 1e-8,
                    "{label}: zoom"
                );
            }
        }
    }
    assert_eq!(
        replayed,
        [
            "mandelbulb/session",
            "mandelbulb/number-wall",
            "quaternion_julia_3d/session",
            "quaternion_julia_3d/number-wall"
        ]
    );
}

#[test]
fn admission_stays_on_exact_supported_ids() {
    let catalog = catalog_with_presets(BASELINE_PRESETS);
    for id in FAMILIES {
        assert_eq!(
            Session::new(catalog.clone(), SESSION, id)
                .unwrap()
                .snapshot()
                .module_id(),
            id
        );
    }
    for id in [
        "mandelbox",
        "mandelbulb_time_modulated",
        "burning_ship_power4",
        "unknown",
    ] {
        assert_eq!(
            Session::new(catalog.clone(), SESSION, id).unwrap_err(),
            SessionError::UnsupportedModule(id.into())
        );
    }
}

#[test]
fn mandelbulb_seeded_randomization_preserves_variant_with_or_without_timeline() {
    let catalog = catalog_with_presets(BASELINE_PRESETS);
    let oracle = oracle();
    let steps = oracle["scenarios"]
        .as_array()
        .unwrap()
        .iter()
        .find(|s| s["id"] == "mandelbulb/session")
        .unwrap()["steps"]
        .as_array()
        .unwrap();
    let seed_one = steps
        .iter()
        .find(|s| s["op"] == "randomizeParams" && s["input"]["seed"] == 1)
        .unwrap();
    // Seeds 2 and 3 supplement the immutable fixture (0, 1, 42). Captured
    // with its retained registry and controller on the same pinned Dart VM.
    for (seed, expected) in [
        (1, seed_one["state"]["params"].clone()),
        (
            2,
            json!({"power": 2.0, "iterations": 33, "steps": 141, "bailout": 4.9, "colorScheme": 3, "fractalType": 1}),
        ),
        (
            3,
            json!({"power": 5.6, "iterations": 27, "steps": 49, "bailout": 1.5, "colorScheme": 3, "fractalType": 1}),
        ),
    ] {
        let params: Params = serde_json::from_value(expected).unwrap();
        for animate in [false, true] {
            let mut session = Session::new(catalog.clone(), SESSION, "mandelbulb").unwrap();
            let before = session
                .apply_batch(
                    SESSION,
                    0,
                    &[
                        Command::Param {
                            id: "colorScheme".into(),
                            value: param(&json!(3)).into(),
                        },
                        Command::Param {
                            id: "fractalType".into(),
                            value: param(&json!(1)).into(),
                        },
                    ],
                )
                .unwrap();
            let snapshot = if animate {
                let token = session
                    .start_seeded_param_timeline(SESSION, before.revision(), seed)
                    .unwrap();
                let mut snapshot = session.snapshot();
                assert_eq!(snapshot.params(), before.params());
                for step in 1..=36 {
                    snapshot = session
                        .tick_param_timeline(SESSION, snapshot.revision(), token)
                        .unwrap();
                    assert_eq!(
                        snapshot.params()["fractalType"],
                        before.params()["fractalType"],
                        "seed {seed}, step {step}"
                    );
                }
                snapshot
            } else {
                session
                    .randomize_params(SESSION, before.revision(), seed)
                    .unwrap()
            };
            assert_eq!(snapshot.params(), &params, "seed {seed}, animate {animate}");
            assert_eq!(snapshot.view(), before.view());
        }
    }
}
