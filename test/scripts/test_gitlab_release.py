"""Release dispatch regressions: no publication or network calls in tests."""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('gitlab_release', ROOT / 'scripts/gitlab_release.py')
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)


class GitLabReleaseTest(unittest.TestCase):
    def test_play_only_dispatch_preserves_gates_and_explicit_track(self):
        marker = dict(line.split('=', 1) for line in (ROOT / 'fdroid/version.properties').read_text().splitlines()
                      if line and not line.startswith('#'))
        sha = 'a' * 40
        def fake_git(*args):
            return {('rev-parse', 'HEAD'): sha, ('status', '--porcelain'): '',
                    ('symbolic-ref', '--quiet', '--short', 'HEAD'): 'main'}[args]
        with patch.object(release, 'git', side_effect=fake_git), \
             patch.dict(release.os.environ, {'PLAY_TRACK': 'production', 'PLAY_RELEASE_STATUS': 'completed'}), \
             patch.object(release, 'api', side_effect=[{'commit': {'id': sha}, 'protected': True},
                              {'sha': sha, 'id': 42, 'web_url': 'url'}]) as api:
            release.main(['--target', 'play', '--publish=' + marker['versionName'], '--no-wait'])
            variables = {v['key']: v['value'] for v in api.call_args.args[1]['variables']}
            self.assertEqual(variables['RELEASE_TARGET'], 'play')
            self.assertEqual(variables['PLAY_TRACK'], 'production')
            self.assertEqual(variables['PLAY_RELEASE_STATUS'], 'completed')
            self.assertEqual(variables['RELEASE_COMMIT'], sha)

    def test_play_only_ci_keeps_all_gates_but_excludes_other_publishers(self):
        import re
        ci = (ROOT / '.gitlab-ci.yml').read_text()
        def block(name):
            match = re.search(r'^' + re.escape(name) + r':\n(.*?)(?=^\S|\Z)', ci, re.M | re.S)
            assert match is not None, name
            return match.group(1)
        self.assertIn('RELEASE_TARGET: "all"', block('variables'))
        for job in ['publish', 'deploy-web']:
            self.assertIn('extends: .publish-all', block(job))
        self.assertIn('extends: .publish', block('deploy-play'))
        self.assertIn('$RELEASE_TARGET == "all"', block('.publish-all'))
        self.assertIn('$CI_COMMIT_REF_PROTECTED == "true"', block('.publish-all'))
        for gate in ['validate', 'research', 'android', 'device-gate', 'linux', 'web',
                     'fdroid', 'windows', 'apple', 'fdroid-scan', 'evidence']:
            self.assertNotIn('RELEASE_TARGET', block(gate))
        self.assertNotIn('needs:', block('evidence'))
        self.assertNotIn('needs:', block('deploy-play'))

    def test_play_only_preflight_does_not_require_other_publishers_credentials(self):
        import re
        ci = (ROOT / '.gitlab-ci.yml').read_text()
        match = re.search(r'    - \|\n(.*?)\n\nandroid:', ci, re.S)
        assert match is not None
        script = '\n'.join(line[6:] for line in match.group(1).splitlines())
        with tempfile.TemporaryDirectory() as tmp:
            account = Path(tmp) / 'service-account.json'
            account.touch()
            environment = {'RELEASE_MODE': 'publish', 'RELEASE_TARGET': 'play',
                           'PLAY_SERVICE_ACCOUNT_JSON': str(account)}
            result = subprocess.run(['bash', '-ec', script], env=environment)
            self.assertEqual(result.returncode, 0)
            environment['RELEASE_TARGET'] = 'all'
            result = subprocess.run(['bash', '-ec', script], env=environment)
            self.assertNotEqual(result.returncode, 0)

    def test_dry_run_never_uses_api(self):
        with patch.object(release, 'api', side_effect=AssertionError('network forbidden')):
            release.main(['all', '--publish=1.1.105', '--dry-run'])

    def test_default_prepares_and_dispatches_full_release(self):
        sha = 'a' * 40
        # Metadata is prepared by the helper; use the current marker for this
        # dispatch-only test so it does not edit the user's checkout.
        marker = dict(line.split('=', 1) for line in (ROOT / 'fdroid/version.properties').read_text().splitlines()
                      if line and not line.startswith('#'))
        version = marker['versionName']
        def fake_git(*args):
            return {('rev-parse', 'HEAD'): sha, ('status', '--porcelain'): '',
                    ('symbolic-ref', '--quiet', '--short', 'HEAD'): 'main'}[args]
        with patch.object(release, 'git', side_effect=fake_git), \
             patch.object(release, 'automatic_release', return_value=version) as prepare, \
             patch.object(release, 'api', side_effect=[{'commit': {'id': sha}, 'protected': True},
                               {'sha': sha, 'id': 42, 'web_url': 'url'}]) as api, \
             patch.object(release, 'watch') as watch:
            release.main([])
            prepare.assert_called_once()
            payload = api.call_args.args[1]
            self.assertIn({'key': 'RELEASE_MODE', 'value': 'publish'}, payload['variables'])
            watch.assert_called_once()

    def test_release_targets_default_to_production_and_allow_explicit_test_override(self):
        marker = dict(line.split('=', 1) for line in (ROOT / 'fdroid/version.properties').read_text().splitlines()
                      if line and not line.startswith('#'))
        sha = 'a' * 40
        def fake_git(*args):
            return {('rev-parse', 'HEAD'): sha, ('status', '--porcelain'): '',
                    ('symbolic-ref', '--quiet', '--short', 'HEAD'): 'main'}[args]
        for target in ['all', 'play']:
            for environment, expected in [({}, ('production', 'completed')),
                                          ({'PLAY_TRACK': '', 'PLAY_RELEASE_STATUS': ''}, ('production', 'completed')),
                                          ({'PLAY_TRACK': 'internal', 'PLAY_RELEASE_STATUS': 'draft'}, ('internal', 'draft'))]:
                with self.subTest(target=target, environment=environment), \
                     patch.dict(release.os.environ, environment, clear=True), \
                     patch.object(release, 'git', side_effect=fake_git), \
                     patch.object(release, 'api', side_effect=[{'commit': {'id': sha}, 'protected': True},
                                      {'sha': sha, 'id': 42, 'web_url': 'url'}]) as api:
                    release.main(['--target', target, '--publish=' + marker['versionName'], '--no-wait'])
                    variables = {v['key']: v['value'] for v in api.call_args.args[1]['variables']}
                    self.assertEqual((variables['PLAY_TRACK'], variables['PLAY_RELEASE_STATUS']), expected)

    def test_shell_and_ci_defaults_are_production(self):
        for name in ['scripts/release.sh', 'scripts/build-upload-playstore.sh']:
            source = (ROOT / name).read_text()
            self.assertIn('${PLAY_TRACK:-production}', source)
            self.assertIn('${PLAY_RELEASE_STATUS:-completed}', source)
        ci = (ROOT / '.gitlab-ci.yml').read_text()
        self.assertIn('PLAY_TRACK: "production"', ci)
        self.assertIn('PLAY_RELEASE_STATUS: "completed"', ci)
        source = (ROOT / 'scripts/release.sh').read_text()
        self.assertIn('--draft="${GITHUB_RELEASE_DRAFT:-false}"', source)

    def test_next_patch_uses_numeric_tags_and_reuses_prepared_version(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / 'fdroid').mkdir()
            (root / 'fdroid/version.properties').write_text('versionName=1.1.104\nversionCode=104\n')
            with patch.object(release, 'ROOT', root), patch.object(release, 'git', return_value='v1.1.99\nv1.1.104\nv9.9.9-beta'):
                self.assertEqual(release.next_version(), ('1.1.105', 'v1.1.104'))
                (root / 'fdroid/version.properties').write_text('versionName=1.1.105\nversionCode=105\n')
                self.assertEqual(release.next_version(), ('1.1.105', 'v1.1.104'))

    def test_metadata_is_committed_and_retry_does_not_increment(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / 'fdroid').mkdir()
            (root / 'fdroid/version.properties').write_text('versionName=1.1.104\nversionCode=104\n')
            (root / 'CHANGELOG.md').write_text('# Changelog\n\n## [Unreleased]\n\n## [1.1.104]\n')
            with patch.object(release, 'ROOT', root):
                release.git('init', '-q')
                release.git('config', 'user.name', 'Release test')
                release.git('config', 'user.email', 'test@example.com')
                release.git('add', '.')
                release.git('commit', '-qm', 'Initial release')
                release.git('tag', 'v1.1.104')
                (root / 'app.txt').write_text('change')
                release.git('add', 'app.txt')
                release.git('commit', '-qm', 'Improve catalog scrolling')
                release.prepare_metadata('1.1.105', 'v1.1.104')
                head = release.git('rev-parse', 'HEAD')
                notes = root / 'fastlane/metadata/android/en-US/changelogs/105.txt'
                self.assertIn('Improve catalog scrolling', notes.read_text())
                self.assertLessEqual(len(notes.read_text()), 500)
                self.assertEqual(release.git('status', '--porcelain'), '')
                self.assertEqual(release.next_version()[0], '1.1.105')
                release.prepare_metadata('1.1.105', 'v1.1.104')
                self.assertEqual(release.git('rev-parse', 'HEAD'), head)

    def test_automatic_flow_fetches_before_preparing_and_pushes_both_hosts(self):
        calls = []
        def fake_git(*args):
            calls.append(args)
            if args[:3] == ('remote', 'get-url', 'gitlab'):
                return 'https://gitlab.com/TrebuchetDynamics/flutter-fractal-forge.git'
            return ''
        with patch.object(release, 'api', return_value={'protected': True}), \
             patch.object(release, 'git', side_effect=fake_git), \
             patch.object(release, 'glab_binary', return_value='/tmp/glab'), \
             patch.object(release, 'next_version', return_value=('1.1.105', 'v1.1.104')), \
             patch.object(release, 'prepare_metadata', side_effect=lambda *args: calls.append(('metadata', *args))):
            self.assertEqual(release.automatic_release('TrebuchetDynamics%2Fflutter-fractal-forge', 'main'), '1.1.105')
        metadata_index = next(i for i, call in enumerate(calls) if call[0] == 'metadata')
        self.assertEqual(sum('fetch' in call for call in calls[:metadata_index]), 2)
        pushes = [call for call in calls[metadata_index:] if 'push' in call]
        self.assertEqual(len(pushes), 2)
        self.assertIn('origin', pushes[0])
        self.assertIn('gitlab', pushes[1])
        self.assertIn('ci.skip', pushes[1])
        self.assertFalse(any('--force' in call for call in calls))

    def test_behind_remote_stops_before_metadata_or_push(self):
        def fake_git(*args):
            if args[:2] == ('remote', 'get-url'):
                return 'https://gitlab.com/TrebuchetDynamics/flutter-fractal-forge.git'
            if args[0] == 'merge-base':
                raise subprocess.CalledProcessError(1, ['git', *args])
            return ''
        with patch.object(release, 'api', return_value={'protected': True}), \
             patch.object(release, 'git', side_effect=fake_git) as git, \
             patch.object(release, 'glab_binary', return_value='/tmp/glab'), \
             patch.object(release, 'prepare_metadata') as metadata:
            with self.assertRaisesRegex(RuntimeError, 'synchronize the branch'):
                release.automatic_release('TrebuchetDynamics%2Fflutter-fractal-forge', 'main')
            metadata.assert_not_called()
            self.assertFalse(any('push' in call.args for call in git.call_args_list))

    def test_invalid_identity_fails_before_network(self):
        with patch.object(release, 'api', side_effect=AssertionError('network forbidden')):
            for args in [['--publish=1.1.105', '--build-number=104'], ['--publish=../105']]:
                with self.assertRaises(SystemExit):
                    release.main(args)

    def test_watcher_recovers_from_transient_failures(self):
        with patch.object(release, 'api', side_effect=[RuntimeError(), RuntimeError(),
                          {'sha': 'abc', 'status': 'success'}]) as api:
            release.watch('project', 12, 'abc', 1, interval=0)
            self.assertEqual(api.call_count, 3)

    def test_watcher_stops_after_four_api_failures(self):
        with patch.object(release, 'api', side_effect=RuntimeError()) as api:
            with self.assertRaisesRegex(RuntimeError, 'after 4 attempts'):
                release.watch('project', 12, 'abc', 1, interval=0)
            self.assertEqual(api.call_count, 4)

    def test_watcher_rejects_wrong_commit(self):
        with patch.object(release, 'api', return_value={'sha': 'other', 'status': 'success'}):
            with self.assertRaisesRegex(RuntimeError, 'commit mismatch'):
                release.watch('project', 12, 'abc', 1, interval=0)

    def test_failed_or_manual_pipeline_is_not_success(self):
        for status in ['failed', 'canceled', 'manual', 'skipped']:
            with patch.object(release, 'api', return_value={'sha': 'abc', 'status': status, 'web_url': 'url'}):
                with self.assertRaisesRegex(RuntimeError, status):
                    release.watch('project', 12, 'abc', 1, interval=0)

    def test_dispatch_binds_exact_commit_and_never_retries_post(self):
        marker = dict(line.split('=', 1) for line in (ROOT / 'fdroid/version.properties').read_text().splitlines()
                      if line and not line.startswith('#'))
        version = marker['versionName']
        sha = 'a' * 40
        def fake_git(*args):
            return {('rev-parse', 'HEAD'): sha, ('status', '--porcelain'): '',
                    ('symbolic-ref', '--quiet', '--short', 'HEAD'): 'main'}[args]
        with patch.object(release, 'git', side_effect=fake_git):
            with patch.object(release, 'api', side_effect=[{'commit': {'id': sha}, 'protected': True},
                              {'sha': sha, 'id': 42, 'web_url': 'https://gitlab.com/pipeline/42'}]) as api:
                release.main(['--prepare=' + version, '--no-wait'])
                self.assertEqual(api.call_count, 2)
                payload = api.call_args.args[1]
                self.assertEqual(payload['ref'], 'main')
                self.assertIn({'key': 'RELEASE_COMMIT', 'value': sha}, payload['variables'])
                self.assertIn({'key': 'RELEASE_MODE', 'value': 'prepare'}, payload['variables'])
            for remote in [{'commit': {'id': 'b' * 40}, 'protected': True},
                           {'commit': {'id': sha}, 'protected': False}]:
                with patch.object(release, 'api', return_value=remote) as api:
                    with self.assertRaises(RuntimeError):
                        release.main(['--publish=' + version, '--no-wait'])
                    self.assertEqual(api.call_count, 1)

    def test_identity_rejects_local_execution(self):
        result = subprocess.run(['env', '-u', 'GITLAB_CI', 'bash', 'scripts/ci/identity.sh'],
                                cwd=ROOT, capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('protected GitLab ref', result.stderr)


class ReleaseWorkerTest(unittest.TestCase):
    """Run the CI job commands in a scratch checkout without Play or Android."""

    def setUp(self):
        self.root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        for name in ('scripts/release.sh', 'scripts/ci/build.sh', 'scripts/ci/identity.sh',
                     'scripts/ci/android-signing.sh', 'scripts/ci/bundletool.sh',
                     'docs/play-store-localized-listings.json',
                     'assets/icon/ic_launcher_512.png', 'android/play-upload-cert-sha1.txt'):
            self.copy(name)
        self.write('fdroid/version.properties', 'versionName=1.2.3\nversionCode=3\n')
        self.write('key.properties', 'keyAlias=fixture\n')
        sha = 'a' * 40
        self.stub('bin/git', f'''case "$*" in
    'rev-parse HEAD'|'rev-parse origin/main') echo {sha} ;;
    'rev-parse --verify refs/tags/v1.2.3') exit 1 ;;
    'tag --list '*|'status --porcelain'|'fetch --quiet origin main') ;;
    'symbolic-ref --quiet --short HEAD') echo main ;;
    *) exit 99 ;;
esac
''')
        self.stub('bin/flutter', ':\n')
        for command in ('curl', 'adb'):
            self.stub(f'bin/{command}', f'echo "Unexpected {command} invocation" >&2; exit 99\n')
        self.env = dict(PATH=f'{self.root / "bin"}:{os.defpath}', HOME=str(self.root),
                        TMPDIR=str(self.root), GITLAB_CI='true', CI_COMMIT_REF_PROTECTED='true',
                        CI_COMMIT_SHA=sha, RELEASE_COMMIT=sha, RELEASE_VERSION='1.2.3',
                        RELEASE_BUILD_NUMBER='3', RELEASE_MODE='publish',
                        ANDROID_KEYSTORE_BASE64='Zml4dHVyZQ==',
                        ANDROID_KEY_PROPERTIES_FILE=str(self.root / 'key.properties'),
                        ANDROID_DEVICE='emulator-5554', ANDROID_DISPOSABLE_DEVICE='emulator-5554')

    def write(self, name, content):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content)
        return path

    def copy(self, name):
        (self.root / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(ROOT / name, self.root / name)

    def stub(self, name, body):
        self.write(name, '#!/usr/bin/env bash\nset -euo pipefail\n' + body).chmod(0o755)

    def run_worker(self, *args):
        return subprocess.run(args, cwd=self.root, env=self.env, text=True,
                              capture_output=True, timeout=10)

    def test_device_job_forwards_explicit_selection_and_consent(self):
        self.stub('scripts/pre-release-gate.sh', 'printf "%s\\n" "$@"\n')
        result = self.run_worker('bash', 'scripts/ci/build.sh', 'device')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.splitlines(), [
            '--build-name=1.2.3', '--build-number=3', '--log-dir',
            'release-artifacts/final-device-gate', '--skip-host',
            '--device', 'emulator-5554', '--disposable-device', 'emulator-5554',
        ])

        self.copy('scripts/pre-release-gate.sh')
        self.env['ANDROID_DISPOSABLE_DEVICE'] = 'emulator-5556'
        result = self.run_worker('bash', 'scripts/ci/build.sh', 'device')
        self.assertEqual(result.returncode, 2, result.stderr)
        self.assertIn('confirm --disposable-device ID with the same ID', result.stderr)
        self.assertFalse((self.root / 'release-artifacts/final-device-gate').exists())

        del self.env['ANDROID_DISPOSABLE_DEVICE']
        result = self.run_worker('bash', 'scripts/ci/build.sh', 'device')
        self.assertEqual(result.returncode, 2, result.stderr)
        self.assertIn('--disposable-device requires a nonempty device ID', result.stderr)
        self.assertFalse((self.root / 'release-artifacts/final-device-gate').exists())

    def test_play_stage_forwards_listing_metadata(self):
        self.write('release-artifacts/evidence/release-manifest.json', '{}')
        aab = self.write('release-artifacts/fractal-forge-android-v1.2.3.aab', 'fixture')
        self.write(f'{aab.relative_to(self.root)}.provenance',
                   f'version=1.2.3\nbuild_number=3\ncommit={self.env["RELEASE_COMMIT"]}\n'
                   f'sha256={hashlib.sha256(aab.read_bytes()).hexdigest()}\n')
        self.stub('scripts/generate_release_evidence.py', ':\n')
        self.env['BUNDLETOOL_JAR'] = str(self.write('bundletool.jar', 'fixture'))
        self.stub('bin/sha256sum', '''if [[ "$1" == "$BUNDLETOOL_JAR" ]]; then
    echo "a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29  $1"
else
    exec /usr/bin/sha256sum "$@"
fi
''')
        self.stub('bin/java', '''case "${*: -1}" in
    --xpath=/manifest/@android:versionName) echo 1.2.3 ;;
    --xpath=/manifest/@android:versionCode) echo 3 ;;
    --xpath=/manifest/@package) echo com.trebuchetdynamics.fractal.forge ;;
    --bundle=*) ;;
    *) exit 99 ;;
esac
''')
        self.stub('bin/jarsigner', ':\n')
        self.stub('bin/keytool', 'printf "SHA1: %s\\n" "$(cat android/play-upload-cert-sha1.txt)"\n')
        self.stub('scripts/build-upload-playstore.sh', '''python3 - <<'PY'
import json, os
with open(os.environ['PLAY_RECEIPT_PATH'], 'w') as receipt:
    json.dump({k: v for k, v in os.environ.items() if k.startswith('PLAY_LISTING')}, receipt)
PY
''')
        self.stub('scripts/pre-release-gate.sh', 'printf "gate %s\\n" "$*"\n')
        receipt = self.root / 'release-artifacts/play-publication-receipt.json'
        listings = self.root / 'docs/play-store-localized-listings.json'
        icon = self.root / 'assets/icon/ic_launcher_512.png'
        for mode in ('gitlab', 'local'):
            with self.subTest(mode=mode):
                if mode == 'local':
                    self.env.update(GITLAB_CI='false', RELEASE_LOCAL_STAGE='1')
                result = self.run_worker('scripts/release.sh', 'play', '--publish=1.2.3', '--build-number=3')
                self.assertEqual(result.returncode, 0, result.stderr)
                if mode == 'local':
                    self.assertIn('--device emulator-5554 --disposable-device emulator-5554', result.stdout)
                self.assertEqual(json.loads(receipt.read_text()), {
                    'PLAY_LISTING_TITLE': json.loads(listings.read_text())['locales']['en-US']['title'],
                    'PLAY_LISTINGS_JSON': str(listings),
                    'PLAY_LISTING_ICON': str(icon),
                    'PLAY_LISTING_ICON_SHA256': hashlib.sha256(icon.read_bytes()).hexdigest(),
                })
                receipt.unlink()


if __name__ == '__main__':
    unittest.main()
