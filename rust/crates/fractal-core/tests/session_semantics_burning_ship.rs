use fractal_core::{
    catalog_baseline::{CatalogBaseline, ParameterValue},
    normalization::{RawScalar, ViewInput},
    number_wall_prime::{DEFAULT_MAX_TRIAL_DIVISIONS, NumberWallPrimeStatus as WallStatus},
    session::{
        Command, RawParams, RequestGuard, RequestProgress, RequestToken, Session, SessionError,
        Snapshot,
    },
};
use serde_json::{Value, json};
use std::{
    collections::BTreeMap,
    sync::{Arc, OnceLock},
};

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

const BASELINE_PRESETS: &str = include_str!("../../../../migration/baseline/presets.json");

fn catalog() -> Arc<CatalogBaseline> {
    static CATALOG: OnceLock<Arc<CatalogBaseline>> = OnceLock::new();
    CATALOG
        .get_or_init(|| catalog_with_presets(BASELINE_PRESETS))
        .clone()
}

fn session_oracle_catalog() -> Arc<CatalogBaseline> {
    // The oracle's _RetainedRegistry uses the live Mandelbrot default when
    // selecting it, but explicitly loads the retained preset elsewhere.
    // Mirror that caller's setup (core_escape_time_family.dart:11-14) here,
    // without changing the engine's retained defaults or the Burning Ship data.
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

fn raw(value: &Value) -> RawScalar {
    serde_json::from_value::<ParameterValue>(value.clone())
        .unwrap()
        .into()
}

fn params(value: &Value) -> RawParams {
    value
        .as_object()
        .unwrap()
        .iter()
        .map(|(key, value)| (key.clone(), raw(value)))
        .collect()
}

fn view(value: &Value) -> ViewInput {
    let n = |key: &str| value[key].as_f64().unwrap();
    ViewInput {
        zoom: n("zoom"),
        pan: [n("panX"), n("panY")],
        rotation: [n("rotX"), n("rotY"), n("rotZ")],
    }
}

fn command(op: &str, input: &Value) -> Command {
    let module_id = || input["moduleId"].as_str().unwrap().to_owned();
    let flag = || input["value"].as_bool().unwrap();
    match op {
        "loadState" => Command::Load {
            module_id: Some(
                input["moduleId"]
                    .as_str()
                    .or_else(|| input["module"].as_str())
                    .unwrap()
                    .into(),
            ),
            params: params(&input["params"]),
            camera: view(&input["view"]).into(),
            transparent: input["transparentBackground"].as_bool().unwrap(),
        },
        "selectModule" => Command::SelectModule {
            module_id: module_id(),
            reset_view: input["resetView"].as_bool().unwrap(),
            initial_params: params(&input["initialParams"]),
        },
        "applyPreset" => Command::ApplyPreset {
            module_id: module_id(),
            params: params(&input["params"]),
            camera: view(&input["view"]).into(),
        },
        "updateParam" => Command::Param {
            id: input["id"].as_str().unwrap().into(),
            value: raw(&input["value"]),
        },
        "updateZoom" => Command::Zoom(input["zoom"].as_f64().unwrap()),
        "resetParams" => Command::ResetParams,
        "resetView" => Command::ResetView,
        "resetSession" => Command::ResetSession,
        "setTransparentBackground" => Command::Transparent(flag()),
        "setRotationLocked" => Command::RotationLocked(flag()),
        "setGlowEnabled" => Command::GlowEnabled(flag()),
        "setFluidModeEnabled" => Command::FluidModeEnabled(flag()),
        "setKaleidoscopeEnabled" => Command::KaleidoscopeEnabled(flag()),
        _ => panic!("unknown Burning Ship oracle operation: {op}"),
    }
}

fn begin_wall(session: &mut Session, cmd: &Command) -> RequestToken {
    session
        .begin_number_wall(
            1,
            session.snapshot().revision(),
            cmd,
            RequestGuard::new(true),
            DEFAULT_MAX_TRIAL_DIVISIONS,
        )
        .unwrap()
        .unwrap()
}

fn execute(session: &mut Session, step: &Value, context: &str) -> Snapshot {
    let op = step["op"].as_str().unwrap();
    let input = &step["input"];
    let revision = session.snapshot().revision();
    if op == "randomizeParams" {
        assert_eq!(input["animate"], false, "{context}");
        return session
            .randomize_params(1, revision, input["seed"].as_i64().unwrap())
            .unwrap_or_else(|e| panic!("{context}: {e}"));
    }
    let cmd = command(op, input);
    // The source oracle runs under Flutter's test VM with timers disabled.
    // Verify live alias morphs independently below.
    match session.apply_batch_with_module_animation(1, revision, std::slice::from_ref(&cmd), false)
    {
        Ok(snapshot) => {
            assert_eq!(
                step["result"],
                if op == "loadState" {
                    json!(true)
                } else {
                    Value::Null
                },
                "{context}"
            );
            snapshot
        }
        Err(SessionError::DeferredOperation) if op == "loadState" => {
            assert_eq!(step["result"], true, "{context}");
            let token = begin_wall(session, &cmd);
            for _ in 0..64 {
                match session
                    .advance_number_wall(1, session.snapshot().revision(), token, 1024)
                    .unwrap()
                {
                    RequestProgress::Pending => (),
                    RequestProgress::Finished(status) => {
                        assert_eq!(status, WallStatus::VerifiedPrime, "{context}");
                        return session.snapshot();
                    }
                }
            }
            panic!("{context}: small oracle Number Walls request did not finish");
        }
        Err(e) => panic!("{context}: {e}"),
    }
}

fn assert_state(snapshot: &Snapshot, expected: &Value, context: &str) {
    assert_eq!(snapshot.module_id(), expected["module"], "{context}");
    let expected_params: BTreeMap<String, ParameterValue> =
        serde_json::from_value(expected["params"].clone()).unwrap();
    assert_eq!(snapshot.params(), &expected_params, "{context}");
    let expected_view = view(&expected["view"]);
    let actual_view = snapshot.view();
    for (a, b) in [actual_view.zoom()]
        .into_iter()
        .chain(actual_view.pan())
        .chain(actual_view.rotation())
        .zip(
            [expected_view.zoom]
                .into_iter()
                .chain(expected_view.pan)
                .chain(expected_view.rotation),
        )
    {
        assert!(
            (a - b).abs() <= 1e-8,
            "{context}: view component {a} != {b}"
        );
    }
    assert_eq!(
        snapshot.transparent_background(),
        expected["transparentBackground"],
        "{context}"
    );
    assert_eq!(
        snapshot.rotation_locked(),
        expected["rotationLocked"],
        "{context}"
    );
    assert_eq!(
        json!({
            "glowEnabled": snapshot.glow_enabled(), "glowIntensity": snapshot.glow_intensity(), "glowSigma": snapshot.glow_sigma(),
            "fluidModeEnabled": snapshot.fluid_mode_enabled(), "fluidStrength": snapshot.fluid_strength(),
        }),
        expected["effects"],
        "{context}"
    );
    assert_eq!(
        json!({
            "enabled": snapshot.kaleidoscope_enabled(), "sectors": snapshot.kaleidoscope_sectors(), "mirror": snapshot.kaleidoscope_mirror(),
            "rotation": snapshot.kaleidoscope_rotation(), "mirrorMode": snapshot.kaleidoscope_mirror_mode(),
        }),
        expected["kaleidoscope"],
        "{context}"
    );
    assert_eq!(
        json!({
            "isMorphing": snapshot.is_morphing(), "previousModuleId": snapshot.previous_module_id(), "progress": snapshot.morph_progress(),
        }),
        expected["morph"],
        "{context}"
    );
    let status = match snapshot.number_wall_status() {
        None => Value::Null,
        Some(WallStatus::VerifiedPrime) => json!("verifiedPrime"),
        other => panic!("{context}: unexpected Number Walls status {other:?}"),
    };
    assert_eq!(
        json!({ "pending": snapshot.number_wall_pending().is_some(), "status": status }),
        expected["numberWall"],
        "{context}"
    );
}

#[test]
fn replays_every_burning_ship_oracle_scenario() {
    let oracle = oracle();
    let mut count = 0;
    for scenario in oracle["scenarios"].as_array().unwrap() {
        let id = scenario["id"].as_str().unwrap();
        if !id.starts_with("burning_ship/") {
            continue;
        }
        count += 1;
        let catalog = if id == "burning_ship/session" {
            session_oracle_catalog()
        } else {
            catalog()
        };
        let mut session = Session::new(catalog, 1, "mandelbrot").unwrap();
        for step in scenario["steps"].as_array().unwrap() {
            let context = format!("{id}/{} {}", step["seq"], step["op"]);
            assert_state(
                &execute(&mut session, step, &context),
                &step["state"],
                &context,
            );
        }
    }
    assert_eq!(count, 15, "canonical, Number Walls and 13 alias scenarios");
}

#[test]
fn aliases_are_ingress_only_and_rejected_batches_publish_nothing() {
    let oracle = oracle();
    let mut session = Session::new(catalog(), 1, "burning_ship").unwrap();
    let before = session.snapshot();
    for scenario in oracle["scenarios"].as_array().unwrap() {
        let Some(id) = scenario["id"]
            .as_str()
            .unwrap()
            .strip_prefix("burning_ship/alias/")
        else {
            continue;
        };
        assert_eq!(
            Session::new(catalog(), 1, id).unwrap_err(),
            SessionError::UnsupportedModule(id.into())
        );
        let select = Command::SelectModule {
            module_id: id.into(),
            reset_view: false,
            initial_params: RawParams::new(),
        };
        let rejected = Command::SelectModule {
            module_id: "burning_ship_julia".into(),
            reset_view: false,
            initial_params: RawParams::new(),
        };
        assert_eq!(
            session.apply_batch(1, before.revision(), &[select, rejected]),
            Err(SessionError::UnsupportedModule("burning_ship_julia".into())),
            "{id}"
        );
        assert_eq!(session.snapshot(), before, "{id}");
    }
}

#[test]
fn alias_selection_cancels_wall_work_and_only_starts_morph_on_module_change() {
    let mut session = Session::new(catalog(), 1, "mandelbrot").unwrap();
    let camera = view(
        &json!({"zoom": 3.0, "panX": 0.25, "panY": 0.375, "rotX": 0.1, "rotY": -0.2, "rotZ": 0.3}),
    )
    .into();
    session
        .apply_batch(1, 0, &[Command::Transparent(true)])
        .unwrap();
    let token = begin_wall(
        &mut session,
        &Command::Load {
            module_id: Some("number_wall".into()),
            params: params(&json!({ "prime": "97" })),
            camera,
            transparent: false,
        },
    );
    let select = Command::SelectModule {
        module_id: "burning_ship_power4".into(),
        reset_view: true,
        initial_params: params(&json!({ "power": 8.5, "iterations": 123 })),
    };
    let selected = session
        .apply_batch(
            1,
            session.snapshot().revision(),
            std::slice::from_ref(&select),
        )
        .unwrap();
    assert_eq!(selected.module_id(), "burning_ship");
    assert_eq!(json!(selected.params()["power"]), 8.5);
    assert_eq!(json!(selected.params()["iterations"]), 123);
    assert!(
        (selected.view().pan()[1] - (-0.06666666666666665)).abs() <= 1e-8,
        "ignore reset_view and flip alias default pan Y"
    );
    assert!(selected.transparent_background());
    assert!(selected.number_wall_pending().is_none());
    assert_eq!(
        session
            .advance_number_wall(1, selected.revision(), token, 1024)
            .unwrap(),
        RequestProgress::Finished(WallStatus::Cancelled)
    );
    assert_eq!(session.snapshot(), selected);
    assert_eq!(selected.previous_module_id(), Some("mandelbrot"));
    assert_eq!(selected.morph_progress(), 0.0);
    let morph = selected.morph_timeline_token().unwrap();
    let ticked = session
        .tick_morph_timeline(1, selected.revision(), morph)
        .unwrap();
    let same_module = session
        .apply_batch(1, ticked.revision(), &[select])
        .unwrap();
    assert_eq!(same_module.morph_timeline_token(), Some(morph));
    assert_eq!(same_module.morph_progress(), ticked.morph_progress());
}

#[test]
fn alias_preset_switches_modules_restores_effect_policy_and_keeps_saved_power() {
    let mut session = Session::new(catalog(), 1, "kaleidoscope_basic").unwrap();
    assert!(session.snapshot().kaleidoscope_enabled());
    let snapshot = session
        .apply_batch(
            1,
            0,
            &[Command::ApplyPreset {
                module_id: "burning_ship_power7".into(),
                params: params(&json!({ "power": 13.25 })),
                camera: ViewInput {
                    zoom: 3.0,
                    pan: [0.25, 0.375],
                    rotation: [0.1, -0.2, 0.3],
                }
                .into(),
            }],
        )
        .unwrap();
    assert_eq!(snapshot.module_id(), "burning_ship");
    assert_eq!(json!(snapshot.params()["power"]), 13.25);
    assert_eq!(snapshot.view().pan(), [0.25, -0.375]);
    assert!(!snapshot.kaleidoscope_enabled());
    assert_eq!(snapshot.kaleidoscope_sectors(), 8);
    assert!(!snapshot.is_morphing());
}
