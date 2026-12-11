use fractal_core::{
    catalog_baseline::{CatalogBaseline, ParameterValue},
    normalization::{RawScalar, ViewInput},
    number_wall_prime::NumberWallPrimeStatus,
    session::{Command, RawParams, RequestGuard, RequestProgress, Session, Snapshot},
};
use serde_json::{Value, json};
use std::sync::Arc;

const SESSION_ID: u64 = 7;

fn scalar(value: &Value) -> RawScalar {
    serde_json::from_value::<ParameterValue>(value.clone())
        .unwrap()
        .into()
}

fn params(values: &Value) -> RawParams {
    values
        .as_object()
        .unwrap()
        .iter()
        .map(|(id, value)| (id.clone(), scalar(value)))
        .collect()
}

fn view(value: &Value) -> ViewInput {
    let number = |key: &str| value[key].as_f64().unwrap();
    ViewInput {
        zoom: number("zoom"),
        pan: [number("panX"), number("panY")],
        rotation: [number("rotX"), number("rotY"), number("rotZ")],
    }
}

fn replay_step(session: &mut Session, step: &Value, label: &str) -> Snapshot {
    let before = session.snapshot();
    let input = &step["input"];
    let flag = |key: &str| input[key].as_bool().unwrap();
    let text = |key: &str| input[key].as_str().unwrap().to_owned();
    let op = step["op"].as_str().unwrap();
    let mut animate = None;
    let command = match op {
        "loadState" => {
            assert_eq!(step["result"], true, "{label}");
            let module_id = input["moduleId"].as_str().or(input["module"].as_str());
            animate = Some(flag("animateModule"));
            Command::Load {
                module_id: Some(module_id.unwrap().to_owned()),
                params: params(&input["params"]),
                camera: view(&input["view"]).into(),
                transparent: flag("transparentBackground"),
            }
        }
        "selectModule" => {
            animate = Some(flag("animate"));
            Command::SelectModule {
                module_id: text("moduleId"),
                reset_view: flag("resetView"),
                initial_params: params(&input["initialParams"]),
            }
        }
        "applyPreset" => Command::ApplyPreset {
            module_id: text("moduleId"),
            params: params(&input["params"]),
            camera: view(&input["view"]).into(),
        },
        "updateParam" => Command::Param {
            id: text("id"),
            value: scalar(&input["value"]),
        },
        "updateZoom" => Command::Zoom(input["zoom"].as_f64().unwrap()),
        "resetParams" => Command::ResetParams,
        "resetView" => Command::ResetView,
        "resetSession" => Command::ResetSession,
        "setTransparentBackground" => Command::Transparent(flag("value")),
        "setRotationLocked" => Command::RotationLocked(flag("value")),
        "setGlowEnabled" => Command::GlowEnabled(flag("value")),
        "setFluidModeEnabled" => Command::FluidModeEnabled(flag("value")),
        "setKaleidoscopeEnabled" => Command::KaleidoscopeEnabled(flag("value")),
        "randomizeParams" => {
            assert!(!flag("animate"), "{label}");
            return session
                .randomize_params(
                    SESSION_ID,
                    before.revision(),
                    input["seed"].as_i64().unwrap(),
                )
                .unwrap_or_else(|err| panic!("{label}: {err}"));
        }
        _ => panic!("{label}: unknown operation {op}"),
    };
    if matches!(&command, Command::Load { module_id: Some(id), .. } if id == "number_wall") {
        let token = session
            .begin_number_wall(
                SESSION_ID,
                before.revision(),
                &command,
                RequestGuard::new(true),
                100_000,
            )
            .unwrap_or_else(|err| panic!("{label}: {err}"))
            .expect("Number Wall load should stage a request");
        for _ in 0..100 {
            if let RequestProgress::Finished(status) = session
                .advance_number_wall(SESSION_ID, session.snapshot().revision(), token, 1024)
                .unwrap_or_else(|err| panic!("{label}: {err}"))
            {
                assert_eq!(status, NumberWallPrimeStatus::VerifiedPrime, "{label}");
                return session.snapshot();
            }
        }
        panic!("{label}: Number Wall load did not finish");
    }

    let mut after = match animate {
        Some(animate) => session.apply_batch_with_module_animation(
            SESSION_ID,
            before.revision(),
            &[command],
            animate,
        ),
        None => session.apply_batch(SESSION_ID, before.revision(), &[command]),
    }
    .unwrap_or_else(|err| panic!("{label}: {err}"));
    let starts_morph = animate == Some(true) && before.module_id() != after.module_id();
    assert_eq!(after.is_morphing(), starts_morph, "{label}");
    if starts_morph {
        assert_eq!(
            after.previous_module_id(),
            Some(before.module_id()),
            "{label}"
        );
        assert_eq!(after.morph_progress(), 0.0, "{label}");
        let token = after.morph_timeline_token().unwrap();
        // The Flutter test VM skips timers. Exercise the live transition above,
        // then compare its settled state to the timer-disabled oracle.
        for _ in 0..36 {
            after = session
                .tick_morph_timeline(SESSION_ID, after.revision(), token)
                .unwrap_or_else(|err| panic!("{label}: {err}"));
        }
    }
    after
}

fn assert_state(actual: &Snapshot, expected: &Value, label: &str) {
    assert_eq!(
        actual.module_id(),
        expected["module"].as_str().unwrap(),
        "{label}"
    );
    assert_eq!(json!(actual.params()), expected["params"], "{label}/params");

    let expected_view = view(&expected["view"]);
    let actual_view = actual.view();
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
            (a - b).abs() < 1e-8,
            "{label}: {actual_view:?} != {expected_view:?}"
        );
    }

    let fields = json!({
        "transparentBackground": actual.transparent_background(),
        "rotationLocked": actual.rotation_locked(),
        "effects": {
            "glowEnabled": actual.glow_enabled(),
            "glowSigma": actual.glow_sigma(),
            "glowIntensity": actual.glow_intensity(),
            "fluidModeEnabled": actual.fluid_mode_enabled(),
            "fluidStrength": actual.fluid_strength(),
        },
        "kaleidoscope": {
            "enabled": actual.kaleidoscope_enabled(),
            "sectors": actual.kaleidoscope_sectors(),
            "mirror": actual.kaleidoscope_mirror(),
            "mirrorMode": actual.kaleidoscope_mirror_mode(),
            "rotation": actual.kaleidoscope_rotation(),
        },
        "morph": {
            "previousModuleId": actual.previous_module_id(),
            "isMorphing": actual.is_morphing(),
            "progress": actual.morph_progress(),
        },
        "numberWall": {
            "pending": actual.number_wall_pending().is_some(),
            "status": actual.number_wall_status().map(|status| match status {
                NumberWallPrimeStatus::VerifiedPrime => "verifiedPrime",
                other => panic!("{label}: unexpected Number Wall status {other:?}"),
            }),
        },
    });
    for (key, actual) in fields.as_object().unwrap() {
        assert_eq!(*actual, expected[key], "{label}/{key}");
    }
}

fn session_oracle_catalog() -> Arc<CatalogBaseline> {
    // _RetainedRegistry in module_semantics_oracle.dart uses the live
    // Mandelbrot selection default (core_escape_time_family.dart:11-14).
    // As in session_semantics_burning_ship.rs, mirror that caller's setup only
    // here; the explicitly loaded retained presets and engine defaults are unchanged.
    let mut presets: Value =
        serde_json::from_str(include_str!("../../../../migration/baseline/presets.json")).unwrap();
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
    Arc::new(
        CatalogBaseline::from_jsons(
            include_str!("../../../../migration/baseline/modules.json"),
            include_str!("../../../../migration/baseline/parameters.json"),
            &presets.to_string(),
            include_str!("../../../../migration/baseline/capabilities.json"),
        )
        .unwrap(),
    )
}

#[test]
fn gaussian_scenarios_at_public_session_seams() {
    let catalog = session_oracle_catalog();
    let oracle: Value = serde_json::from_str(include_str!(
        "../../../../migration/oracles/module-semantics.json"
    ))
    .unwrap();
    let mut scenarios = 0;
    for scenario in oracle["scenarios"].as_array().unwrap() {
        let id = scenario["id"].as_str().unwrap();
        if !id.starts_with("gaussian_prime_lattice/") {
            continue;
        }
        scenarios += 1;
        let mut session = Session::new(catalog.clone(), SESSION_ID, "mandelbrot").unwrap();
        for step in scenario["steps"].as_array().unwrap() {
            let label = format!("{id} step {} {}", step["seq"], step["op"]);
            let after = replay_step(&mut session, step, &label);
            assert_state(&after, &step["state"], &label);
            if after.module_id() == "mandelbrot" {
                let (scheme, pan, zoom) = match step["op"].as_str().unwrap() {
                    "selectModule" => (1, [-0.747, 0.1], 8.0),
                    "loadState" => (0, [-0.5, 0.0], 0.35),
                    other => panic!("{label}: unexpected Mandelbrot operation {other}"),
                };
                assert_eq!(
                    json!(after.params()["colorScheme"]),
                    json!(scheme),
                    "{label}"
                );
                assert_eq!(after.view().pan(), pan, "{label}");
                assert_eq!(after.view().zoom(), zoom, "{label}");
            }
        }
    }
    assert_eq!(scenarios, 2);
}
