import hashlib
import importlib.util
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock


class ReleaseEvidenceTest(unittest.TestCase):
    def test_artifact_selection_excludes_stale_release_archives(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts" / "generate_release_evidence.py"
        specification = importlib.util.spec_from_file_location(
            "release_evidence_artifact_selection_test", script
        )
        if specification is None or specification.loader is None:
            self.fail("could not load release evidence module")
        module = importlib.util.module_from_spec(specification)
        specification.loader.exec_module(module)

        with tempfile.TemporaryDirectory() as temp_dir:
            artifact_dir = Path(temp_dir)
            current = artifact_dir / "fractal-forge-android-v1.1.89.aab"
            stale = artifact_dir / "fractal-forge-web-v1.1.88.zip"
            for artifact, version, build, commit in (
                (current, "1.1.89", "89", "current-commit"),
                (stale, "1.1.88", "88", "old-commit"),
            ):
                artifact.write_bytes(version.encode())
                Path(f"{artifact}.provenance").write_text(
                    f"version={version}\n"
                    f"build_number={build}\n"
                    f"commit={commit}\n"
                    f"sha256={hashlib.sha256(artifact.read_bytes()).hexdigest()}\n"
                )

            selected = module.select_artifacts_for_identity(
                artifact_dir,
                version="1.1.89",
                build_number="89",
                commit="current-commit",
            )

            self.assertEqual(selected, [current.resolve()])

    def test_artifact_selection_rejects_symlink_escape(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts" / "generate_release_evidence.py"
        specification = importlib.util.spec_from_file_location(
            "release_evidence_symlink_selection_test", script
        )
        if specification is None or specification.loader is None:
            self.fail("could not load release evidence module")
        module = importlib.util.module_from_spec(specification)
        specification.loader.exec_module(module)

        with tempfile.TemporaryDirectory() as temp_dir:
            temp = Path(temp_dir)
            artifact_dir = temp / "artifacts"
            artifact_dir.mkdir()
            outside = temp / "outside.zip"
            outside.write_bytes(b"outside")
            linked = artifact_dir / "fractal-forge-windows-x64.zip"
            linked.symlink_to(outside)
            Path(f"{linked}.provenance").write_text(
                "version=1.1.89\nbuild_number=89\ncommit=current-commit\n"
            )

            with self.assertRaisesRegex(ValueError, "symbolic link"):
                module.select_artifacts_for_identity(
                    artifact_dir,
                    version="1.1.89",
                    build_number="89",
                    commit="current-commit",
                )

    def test_artifact_selection_requires_exact_expected_set(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts" / "generate_release_evidence.py"
        specification = importlib.util.spec_from_file_location(
            "release_evidence_required_selection_test", script
        )
        if specification is None or specification.loader is None:
            self.fail("could not load release evidence module")
        module = importlib.util.module_from_spec(specification)
        specification.loader.exec_module(module)

        with tempfile.TemporaryDirectory() as temp_dir:
            artifact_dir = Path(temp_dir)
            current = artifact_dir / "fractal-forge-linux-x64-v1.1.89.tar.gz"
            current.write_bytes(b"linux")
            Path(f"{current}.provenance").write_text(
                "version=1.1.89\nbuild_number=89\ncommit=current-commit\n"
            )

            with self.assertRaisesRegex(ValueError, "required artifact set mismatch"):
                module.select_artifacts_for_identity(
                    artifact_dir,
                    version="1.1.89",
                    build_number="89",
                    commit="current-commit",
                    required_names={
                        current.name,
                        "fractal-forge-windows-x64.zip",
                    },
                )

    def test_required_artifact_selection_ignores_other_current_artifacts(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts" / "generate_release_evidence.py"
        specification = importlib.util.spec_from_file_location(
            "release_evidence_required_filter_test", script
        )
        if specification is None or specification.loader is None:
            self.fail("could not load release evidence module")
        module = importlib.util.module_from_spec(specification)
        specification.loader.exec_module(module)

        with tempfile.TemporaryDirectory() as temp_dir:
            artifact_dir = Path(temp_dir)
            required = artifact_dir / "fractal-forge-android-v1.1.89.aab"
            unrelated = artifact_dir / "fractal-forge-windows-x64.zip"
            for artifact in (required, unrelated):
                artifact.write_bytes(artifact.name.encode())
                Path(f"{artifact}.provenance").write_text(
                    "version=1.1.89\nbuild_number=89\ncommit=current-commit\n"
                )

            selected = module.select_artifacts_for_identity(
                artifact_dir,
                version="1.1.89",
                build_number="89",
                commit="current-commit",
                required_names={required.name},
            )

            self.assertEqual(selected, [required.resolve()])

    def test_generation_rejects_symlinked_artifact(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts" / "generate_release_evidence.py"
        with tempfile.TemporaryDirectory() as temp_dir:
            temp = Path(temp_dir)
            outside = temp / "outside.zip"
            outside.write_bytes(b"outside")
            linked = temp / "linked.zip"
            linked.symlink_to(outside)

            result = subprocess.run(
                [
                    str(script),
                    "--project-root",
                    str(root),
                    "--artifact",
                    str(linked),
                    "--output-dir",
                    str(temp / "evidence"),
                    "--version",
                    "1.1.89",
                    "--build-number",
                    "89",
                ],
                capture_output=True,
                text=True,
            )

            self.assertNotEqual(result.returncode, 0)
            self.assertIn("symbolic link", result.stderr)

    def test_generation_rejects_symlinked_evidence(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts" / "generate_release_evidence.py"
        with tempfile.TemporaryDirectory() as temp_dir:
            temp = Path(temp_dir)
            artifact = temp / "app.zip"
            artifact.write_bytes(b"artifact")
            outside = temp / "outside.txt"
            outside.write_text("host-only")
            linked = temp / "device.txt"
            linked.symlink_to(outside)

            result = subprocess.run(
                [
                    str(script),
                    "--project-root",
                    str(root),
                    "--artifact",
                    str(artifact),
                    "--evidence",
                    f"device-gate={linked}",
                    "--output-dir",
                    str(temp / "evidence"),
                    "--version",
                    "1.1.89",
                    "--build-number",
                    "89",
                ],
                capture_output=True,
                text=True,
            )

            self.assertNotEqual(result.returncode, 0)
            self.assertIn("symbolic link", result.stderr)

    def test_generation_rejects_duplicate_evidence_names(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts" / "generate_release_evidence.py"
        with tempfile.TemporaryDirectory() as temp_dir:
            temp = Path(temp_dir)
            artifact = temp / "app.zip"
            artifact.write_bytes(b"artifact")
            first = temp / "a.json"
            first.write_text("{}")
            second = temp / "b.png"
            second.write_bytes(b"screenshot")
            output = temp / "evidence"

            result = subprocess.run(
                [
                    str(script),
                    "--project-root",
                    str(root),
                    "--artifact",
                    str(artifact),
                    "--evidence",
                    f"dup={first}",
                    "--evidence",
                    f"dup={second}",
                    "--output-dir",
                    str(output),
                    "--version",
                    "1.1.89",
                    "--build-number",
                    "89",
                ],
                capture_output=True,
                text=True,
                timeout=10,
            )

            self.assertIn("release-evidence: duplicate evidence name: 'dup'", result.stderr)
            self.assertEqual(result.returncode, 1, result.stderr)
            self.assertFalse((output / "release-manifest.json").exists())
            self.assertFalse((output / "dup.png").exists())

    def test_selector_cli_requires_canonical_artifact_names(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts" / "generate_release_evidence.py"
        with tempfile.TemporaryDirectory() as temp_dir:
            result = subprocess.run(
                [
                    str(script),
                    "--select-artifacts",
                    temp_dir,
                    "--version",
                    "1.1.89",
                    "--build-number",
                    "89",
                    "--commit",
                    "current-commit",
                ],
                capture_output=True,
                text=True,
            )

            self.assertNotEqual(result.returncode, 0)
            self.assertIn(
                "--select-artifacts requires --required-artifact", result.stderr
            )

    def test_release_pipeline_stages_and_attaches_evidence(self):
        root = Path(__file__).resolve().parents[2]
        release_script = (root / "scripts" / "release.sh").read_text()
        evidence_script = (
            root / "scripts" / "generate_release_evidence.py"
        ).read_text()
        self.assertIn("stage_evidence", release_script)
        self.assertIn("generate_release_evidence.py", release_script)
        self.assertIn(
            'ARTIFACT_DIR="$(cd "$ARTIFACT_DIR" && pwd -P)"', release_script
        )
        self.assertIn('--select-artifacts "$ARTIFACT_DIR"', release_script)
        self.assertIn('--required-artifact "fractal-forge-windows-x64.zip"', release_script)
        self.assertIn('if [[ ${#required_artifact_args[@]} -eq 0 ]]', release_script)
        self.assertIn('[[ ! -L "$evidence_file" ]] ||', release_script)
        self.assertIn('[[ -n "$artifacts_output" ]]', release_script)
        for target in (
            "armeabi-v7a:1",
            "arm64-v8a:2",
            "x86_64:3",
        ):
            self.assertIn(target, release_script)
        self.assertIn("build apk --release --split-per-abi", release_script)
        self.assertIn(
            '--build-number "$RESOLVED_ANDROID_BUILD_NUMBER"', release_script
        )
        android_build_stage = release_script.split(
            "stage_android_build() {", 1
        )[1].split("stage_play() {", 1)[0]
        play_stage = release_script.split("stage_play() {", 1)[1].split(
            "stage_android() {", 1
        )[0]
        self.assertLess(
            android_build_stage.index("build-play-console.sh"),
            android_build_stage.index("build apk --release --split-per-abi"),
        )
        self.assertIn("--verify", android_build_stage)
        self.assertNotIn("build-upload-playstore.sh", android_build_stage)
        self.assertIn('verify_android_aab "$staged_aab"', android_build_stage)
        bundletool_helper = (root / "scripts" / "ci" / "bundletool.sh").read_text()
        self.assertIn('. "$SCRIPT_DIR/ci/bundletool.sh"', release_script)
        self.assertIn('bundletool-all-${version}.jar', bundletool_helper)
        self.assertIn('validate --bundle="$aab"', release_script)
        self.assertIn('dump manifest --bundle="$aab"', release_script)
        self.assertIn('keytool -printcert -jarfile "$aab"', release_script)
        self.assertIn('jarsigner -verify "$aab"', release_script)
        self.assertIn('android/play-upload-cert-sha1.txt', release_script)
        self.assertIn('verify_android_apk "$artifact" "$abi"', android_build_stage)
        self.assertIn('app-${abi}-release.apk', android_build_stage)
        self.assertNotIn('--android-project-arg="release-abi=$abi"', android_build_stage)
        self.assertIn('dump badging "$apk"', release_script)
        self.assertIn('"$apksigner" verify --print-certs "$apk"', release_script)
        self.assertIn('native_abis', release_script)
        self.assertIn('Signer #1 certificate SHA-1 digest:', release_script)
        self.assertIn('--prebuilt-aab "$staged_aab"', play_stage)
        self.assertIn('--expected-version "$RESOLVED_ANDROID_VERSION"', play_stage)
        self.assertIn(
            '--expected-build-number "$RESOLVED_ANDROID_BUILD_NUMBER"', play_stage
        )
        github_stage = release_script.split("stage_github() {", 1)[1].split(
            "stage_website() {", 1
        )[0]
        self.assertIn('--snapshot-assets "$manifest"', github_stage)
        self.assertIn('--snapshot-dir "$snapshot_dir"', github_stage)
        self.assertIn('manifest_bytes = manifest_path.read_bytes()', evidence_script)
        self.assertIn('snapshot_manifest.write_bytes(manifest_bytes)', evidence_script)
        self.assertNotIn(
            'shutil.copyfile(manifest_path, snapshot_evidence / manifest_path.name)',
            evidence_script,
        )
        self.assertIn('mapfile -t assets', github_stage)
        self.assertNotIn('assets+=("$ARTIFACT_DIR"/*.aab', github_stage)
        self.assertIn('--log-dir "$FINAL_DEVICE_EVIDENCE_DIR"', release_script)
        self.assertIn('device-gate-${evidence_name}', release_script)
        upload_script = (root / "scripts" / "build-upload-playstore.sh").read_text()
        self.assertIn('--prebuilt-aab', upload_script)
        self.assertIn('--expected-version', upload_script)
        self.assertIn('--expected-build-number', upload_script)
        self.assertIn('VERSION_NAME" == "$EXPECTED_VERSION', upload_script)
        self.assertIn('BUILD_NUMBER" == "$EXPECTED_BUILD_NUMBER', upload_script)
        self.assertIn('VERSION_CODE" == "$EXPECTED_BUILD_NUMBER', upload_script)
        self.assertIn('UPLOAD_SNAPSHOT', upload_script)
        self.assertIn('--bundle="$AAB_PATH" --xpath', upload_script)
        self.assertIn('AAB_VERSION_NAME" == "$EXPECTED_VERSION', upload_script)
        self.assertIn('AAB_VERSION_CODE" == "$EXPECTED_BUILD_NUMBER', upload_script)
        self.assertIn('AAB_PACKAGE" == "$PACKAGE_NAME', upload_script)
        self.assertIn('actual_package" == "com.trebuchetdynamics.fractal.forge', release_script)
        self.assertIn("package: name='com.trebuchetdynamics.fractal.forge'", release_script)
        self.assertIn('ACCESS_TOKEN="$(play_access_token)"', upload_script)
        self.assertNotIn('Authorization: Bearer ' + '*' * 3, upload_script)
        self.assertIn('TRACK="${PLAY_TRACK:-production}"', upload_script)
        self.assertIn('RELEASE_STATUS="${PLAY_RELEASE_STATUS:-completed}"', upload_script)

    def test_all_release_can_resume_at_publication_stage_without_repeating_gates(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts/release.sh"

        with tempfile.TemporaryDirectory() as temp_dir:
            fake_wrangler = Path(temp_dir) / "wrangler"
            fake_wrangler.write_text("#!/usr/bin/env bash\nexit 0\n", encoding="utf-8")
            fake_wrangler.chmod(0o755)
            resumed = subprocess.run(
                ["bash", str(script), "all", "--resume-from=website", "--dry-run"],
                cwd=root,
                capture_output=True,
                text=True,
                env={**os.environ, "PATH": f"{temp_dir}:{os.environ['PATH']}"},
            )

        self.assertEqual(resumed.returncode, 0, resumed.stderr)
        self.assertIn("Resuming release from website: website play", resumed.stdout)
        self.assertIn("Done: website play", resumed.stdout)
        self.assertNotIn("mandatory release gates", resumed.stdout)
        self.assertNotIn("=== android-build", resumed.stdout)

        invalid = subprocess.run(
            ["bash", str(script), "all", "--resume-from=linux", "--dry-run"],
            cwd=root,
            capture_output=True,
            text=True,
        )
        self.assertNotEqual(invalid.returncode, 0)
        self.assertIn(
            "--resume-from accepts github, website, or play", invalid.stderr
        )

    def test_all_builds_and_evidence_before_any_publication(self):
        root = Path(__file__).resolve().parents[2]
        release_script = (root / "scripts" / "release.sh").read_text()

        self.assertIn(
            "all) ALL_SELECTED=1; STAGES+=(android_build fdroid linux windows apple evidence github website play)",
            release_script,
        )
        android_build_stage = release_script.split(
            "stage_android_build() {", 1
        )[1].split("stage_play() {", 1)[0]
        play_stage = release_script.split("stage_play() {", 1)[1].split(
            "stage_android() {", 1
        )[0]
        self.assertNotIn("build-upload-playstore.sh", android_build_stage)
        self.assertIn("release-manifest.json", play_stage)
        self.assertIn('generate_release_evidence.py" --verify', play_stage)
        self.assertIn("build-upload-playstore.sh", play_stage)

    def test_generates_and_verifies_bound_release_evidence(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts" / "generate_release_evidence.py"
        with tempfile.TemporaryDirectory() as temp_dir:
            temp = Path(temp_dir)
            (temp / "pubspec.yaml").write_text(
                "name: fixture\nversion: 2.3.4+56\n", encoding="utf-8"
            )
            (temp / "pubspec.lock").write_text(
                """packages:
  alpha:
    dependency: "direct main"
    description:
      name: alpha
      sha256: abc123
      url: "https://pub.dev"
    source: hosted
    version: "1.2.3"
  local_probe:
    dependency: "direct main"
    description:
      path: packages/local_probe
      relative: true
    source: path
    version: "0.1.0"
  flutter:
    dependency: "direct main"
    description: flutter
    source: sdk
    version: "0.0.0"
""",
                encoding="utf-8",
            )
            artifact = temp / "app-release.aab"
            artifact.write_bytes(b"verified-aab")
            empty_device_log = temp / "device-log.txt"
            empty_device_log.write_bytes(b"")
            output = temp / "evidence"
            cache = temp / "pub-cache"
            license_dir = cache / "hosted/pub.dev/alpha-1.2.3"
            license_dir.mkdir(parents=True)
            (license_dir / "LICENSE").write_text("Alpha fixture license\n")
            local = temp / "packages/local_probe"
            local.mkdir(parents=True)
            (local / "LICENSE").write_text("Local fixture license\n")
            (temp / ".dart_tool").mkdir()
            (temp / ".dart_tool/package_config.json").write_text(json.dumps({
                "configVersion": 2,
                "packages": [{"name": "local_probe", "rootUri": "../packages/local_probe"}],
            }))
            # Gradle creates this directory; inventory discovery must not try
            # to read a directory whose name happens to end in `.gradle`.
            (temp / "android/.gradle").mkdir(parents=True)

            subprocess.run(
                [
                    "python3",
                    str(script),
                    "--project-root",
                    str(temp),
                    "--artifact",
                    str(artifact),
                    "--evidence",
                    f"device-gate-empty={empty_device_log}",
                    "--output-dir",
                    str(output),
                    "--commit",
                    "deadbeef",
                    "--build-number",
                    "56",
                ],
                check=True,
                env={**os.environ, "HOME": str(temp / "home"), "PUB_CACHE": str(cache)},
            )

            manifest = json.loads((output / "release-manifest.json").read_text())
            sbom = json.loads((output / "sbom.cdx.json").read_text())
            expected_hash = hashlib.sha256(b"verified-aab").hexdigest()
            self.assertEqual(manifest["version"], "2.3.4+56")
            self.assertEqual(manifest["buildNumber"], "56")
            self.assertEqual(manifest["commit"], "deadbeef")
            self.assertEqual(manifest["artifacts"][0]["sha256"], expected_hash)
            self.assertFalse(Path(manifest["artifacts"][0]["path"]).is_absolute())
            self.assertEqual(sbom["bomFormat"], "CycloneDX")
            self.assertEqual(
                sbom["metadata"]["properties"][1],
                {
                    "name": "fractal-forge:sbom-scope",
                    "value": "Dart/Flutter packages from pubspec.lock; Android and native inventories are separate evidence files",
                },
            )
            self.assertEqual(sbom["components"][0]["name"], "alpha")
            notices = (output / "THIRD_PARTY_NOTICES.txt").read_text()
            self.assertIn("alpha 1.2.3", notices)
            self.assertIn("Alpha fixture license", notices)
            self.assertIn("Local fixture license", notices)
            checksums = (output / "SHA256SUMS").read_text()
            self.assertIn(expected_hash, checksums)
            self.assertIn("release-manifest.json", checksums)
            self.assertIn("sbom.cdx.json", checksums)
            self.assertTrue((output / "ANDROID_NATIVE_INVENTORY.txt").is_file())

            subprocess.run(
                [
                    "python3",
                    str(script),
                    "--verify",
                    str(output / "release-manifest.json"),
                ],
                cwd=Path(temp_dir).parent,
                check=True,
            )

            listed = subprocess.run(
                [
                    "python3",
                    str(script),
                    "--list-assets",
                    str(output / "release-manifest.json"),
                    "--version",
                    "2.3.4+56",
                    "--build-number",
                    "56",
                    "--commit",
                    "deadbeef",
                ],
                capture_output=True,
                text=True,
                check=True,
            )
            self.assertEqual(
                set(listed.stdout.splitlines()),
                {
                    str(artifact.resolve()),
                    str((output / "release-manifest.json").resolve()),
                    str((output / "sbom.cdx.json").resolve()),
                    str((output / "ANDROID_NATIVE_INVENTORY.txt").resolve()),
                    str((output / "THIRD_PARTY_NOTICES.txt").resolve()),
                    str((output / "SHA256SUMS").resolve()),
                    str((output / "device-gate-empty.txt").resolve()),
                },
            )
            snapshot = temp / "snapshot"
            snapped = subprocess.run(
                [
                    "python3",
                    str(script),
                    "--snapshot-assets",
                    str(output / "release-manifest.json"),
                    "--snapshot-dir",
                    str(snapshot),
                    "--version",
                    "2.3.4+56",
                    "--build-number",
                    "56",
                    "--commit",
                    "deadbeef",
                ],
                capture_output=True,
                text=True,
                check=True,
            )
            snapshot_assets = {Path(line) for line in snapped.stdout.splitlines()}
            self.assertTrue(snapshot_assets)
            self.assertTrue(
                all(path.is_relative_to(snapshot) for path in snapshot_assets)
            )
            snapshot_empty_log = snapshot / "evidence/device-gate-empty.txt"
            self.assertTrue(snapshot_empty_log.is_file())
            self.assertEqual(snapshot_empty_log.stat().st_size, 0)
            self.assertNotIn(snapshot_empty_log, snapshot_assets)
            snapshot_artifact = snapshot / artifact.name
            self.assertEqual(snapshot_artifact.read_bytes(), b"verified-aab")
            artifact.write_bytes(b"changed-after-snapshot")
            self.assertEqual(snapshot_artifact.read_bytes(), b"verified-aab")
            artifact.write_bytes(b"verified-aab")

            wrong_identity = subprocess.run(
                [
                    "python3",
                    str(script),
                    "--list-assets",
                    str(output / "release-manifest.json"),
                    "--version",
                    "9.9.9",
                    "--build-number",
                    "56",
                    "--commit",
                    "deadbeef",
                ],
                capture_output=True,
                text=True,
            )
            self.assertNotEqual(wrong_identity.returncode, 0)

            for evidence_name in (
                "release-manifest.json",
                "sbom.cdx.json",
                "THIRD_PARTY_NOTICES.txt",
            ):
                evidence_path = output / evidence_name
                original = evidence_path.read_bytes()
                evidence_path.write_bytes(original + b"tampered\n")
                tampered = subprocess.run(
                    [
                        "python3",
                        str(script),
                        "--verify",
                        str(output / "release-manifest.json"),
                    ],
                    capture_output=True,
                    text=True,
                )
                self.assertNotEqual(
                    tampered.returncode, 0, f"tampering {evidence_name} must fail"
                )
                evidence_path.write_bytes(original)

    def test_snapshot_uses_the_single_manifest_read_even_if_source_changes(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts" / "generate_release_evidence.py"
        with tempfile.TemporaryDirectory() as temp_dir:
            temp = Path(temp_dir)
            (temp / "pubspec.yaml").write_text(
                "name: fixture\nversion: 2.3.4+56\n"
            )
            (temp / "pubspec.lock").write_text(
                """packages:
  alpha:
    dependency: "direct main"
    description:
      name: alpha
      sha256: abc123
      url: "https://pub.dev"
    source: hosted
    version: "1.2.3"
"""
            )
            (temp / "LICENSE").write_text("fixture license\n")
            license_dir = temp / ".pub-cache/hosted/pub.dev/alpha-1.2.3"
            license_dir.mkdir(parents=True)
            (license_dir / "LICENSE").write_text("Alpha fixture license\n")
            for name in ("a.bin", "b.bin"):
                (temp / name).write_bytes(name.encode())
            output = temp / "evidence"
            subprocess.run(
                [
                    "python3",
                    str(script),
                    "--project-root",
                    str(temp),
                    "--output-dir",
                    str(output),
                    "--version",
                    "2.3.4+56",
                    "--build-number",
                    "56",
                    "--commit",
                    "deadbeef",
                    "--artifact",
                    str(temp / "a.bin"),
                    "--artifact",
                    str(temp / "b.bin"),
                ],
                check=True,
                env={**os.environ, "HOME": str(temp), "PUB_CACHE": ""},
            )
            specification = importlib.util.spec_from_file_location(
                "release_evidence_under_test", script
            )
            if specification is None or specification.loader is None:
                self.fail("could not load release evidence module")
            module = importlib.util.module_from_spec(specification)
            specification.loader.exec_module(module)
            manifest = output / "release-manifest.json"
            real_copyfile = module.shutil.copyfile
            changed = False

            def racing_copyfile(source, destination):
                nonlocal changed
                if not changed:
                    changed = True
                    replacement = json.loads(manifest.read_text())
                    replacement["artifacts"] = replacement["artifacts"][:1]
                    manifest.write_text(json.dumps(replacement))
                return real_copyfile(source, destination)

            with mock.patch.object(module.shutil, "copyfile", side_effect=racing_copyfile):
                assets = module.snapshot_asset_paths(
                    manifest,
                    temp / "snapshot",
                    expected_version="2.3.4+56",
                    expected_build_number="56",
                    expected_commit="deadbeef",
                )
            self.assertEqual(
                {"a.bin", "b.bin"},
                {path.name for path in assets if path.suffix == ".bin"},
            )

    def test_asset_selection_rejects_duplicate_remote_basenames(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts" / "generate_release_evidence.py"
        specification = importlib.util.spec_from_file_location(
            "release_evidence_duplicate_name_test", script
        )
        if specification is None or specification.loader is None:
            self.fail("could not load release evidence module")
        module = importlib.util.module_from_spec(specification)
        specification.loader.exec_module(module)

        with tempfile.TemporaryDirectory() as temp_dir:
            temp = Path(temp_dir)
            evidence = temp / "evidence"
            evidence.mkdir()
            for parent in (temp / "first", temp / "second"):
                parent.mkdir()
                (parent / "same.zip").write_bytes(b"fixture")
            manifest = {
                "artifacts": [
                    {"path": "../first/same.zip"},
                    {"path": "../second/same.zip"},
                ],
                "evidence": {},
            }
            with self.assertRaisesRegex(ValueError, "duplicate GitHub asset basename"):
                module._asset_paths_for_manifest(
                    evidence / "release-manifest.json", manifest
                )

    def test_missing_dependency_license_blocks_evidence_generation(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts" / "generate_release_evidence.py"
        with tempfile.TemporaryDirectory() as temp_dir:
            temp = Path(temp_dir)
            (temp / "pubspec.yaml").write_text("name: fixture\nversion: 1.0.0+1\n")
            (temp / "pubspec.lock").write_text(
                """packages:
  definitely_missing_license_fixture:
    dependency: "direct main"
    source: hosted
    version: "9.9.9"
"""
            )
            artifact = temp / "artifact.zip"
            artifact.write_bytes(b"artifact")
            generated = subprocess.run(
                ["python3", str(script), "--project-root", str(temp),
                 "--artifact", str(artifact), "--output-dir", str(temp / "out"),
                 "--commit", "deadbeef"],
                capture_output=True,
                text=True,
            )
            self.assertNotEqual(generated.returncode, 0)
            self.assertIn("Missing license text", generated.stderr)

    def test_verification_rejects_empty_semantically_invalid_evidence(self):
        root = Path(__file__).resolve().parents[2]
        script = root / "scripts" / "generate_release_evidence.py"
        with tempfile.TemporaryDirectory() as temp_dir:
            output = Path(temp_dir)
            manifest = {
                "version": "1.0.0",
                "buildNumber": "1",
                "commit": "deadbeef",
                "generatedAt": "2026-08-09T00:00:00Z",
                "artifacts": [],
                "evidence": {
                    "sbom": "sbom.cdx.json",
                    "androidNativeInventory": "ANDROID_NATIVE_INVENTORY.txt",
                    "thirdPartyNotices": "THIRD_PARTY_NOTICES.txt",
                    "checksums": "SHA256SUMS",
                },
            }
            (output / "release-manifest.json").write_text(json.dumps(manifest))
            (output / "sbom.cdx.json").write_text("{}")
            (output / "THIRD_PARTY_NOTICES.txt").write_text("none\n")
            (output / "ANDROID_NATIVE_INVENTORY.txt").write_text("none\n")
            checksums = []
            for name in (
                "release-manifest.json",
                "sbom.cdx.json",
                "THIRD_PARTY_NOTICES.txt",
                "ANDROID_NATIVE_INVENTORY.txt",
            ):
                checksums.append(
                    f"{hashlib.sha256((output / name).read_bytes()).hexdigest()}  {name}"
                )
            (output / "SHA256SUMS").write_text("\n".join(checksums) + "\n")

            verified = subprocess.run(
                ["python3", str(script), "--verify", str(output / "release-manifest.json")],
                capture_output=True,
                text=True,
            )
            self.assertNotEqual(verified.returncode, 0)
            self.assertIn("at least one artifact", verified.stderr)


if __name__ == "__main__":
    unittest.main()
