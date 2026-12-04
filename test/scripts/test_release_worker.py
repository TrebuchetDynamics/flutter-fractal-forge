"""Release worker regressions: no publication or network calls in tests."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class ReleaseDefaultsTest(unittest.TestCase):
    def test_shell_defaults_are_production(self):
        for name in ['scripts/release.sh', 'scripts/build-upload-playstore.sh']:
            source = (ROOT / name).read_text()
            self.assertIn('${PLAY_TRACK:-production}', source)
            self.assertIn('${PLAY_RELEASE_STATUS:-completed}', source)
        source = (ROOT / 'scripts/release.sh').read_text()
        self.assertIn('--draft="${GITHUB_RELEASE_DRAFT:-false}"', source)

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
    'log -1 --pretty=%s') echo 'Fixture release' ;;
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

    def test_web_job_produces_the_release_archive_layout(self):
        self.stub('scripts/build-web-preview.sh', '''out="${WEB_OUTPUT_DIR:-build/web}"
mkdir -p "$out"
echo index > "$out/index.html"
echo main > "$out/main.dart.js"
''')
        result = self.run_worker('bash', 'scripts/ci/build.sh', 'web')
        self.assertEqual(result.returncode, 0, result.stderr)
        archive = self.root / 'release-artifacts/fractal-forge-web-v1.2.3.tar.gz'
        with tarfile.open(archive) as bundle:
            names = {name.removeprefix('./') for name in bundle.getnames()}
            self.assertIn('web/index.html', names)
            self.assertIn('web/main.dart.js', names)
            self.assertIn('web/release-identity.json', names)
            self.assertNotIn('index.html', names)
            identity = json.load(bundle.extractfile('web/release-identity.json'))
            index_sha256 = hashlib.sha256(bundle.extractfile('web/index.html').read()).hexdigest()
        self.assertEqual(identity['version'], '1.2.3')
        self.assertEqual(identity['build_number'], '3')
        self.assertEqual(identity['commit'], self.env['RELEASE_COMMIT'])
        self.assertEqual(identity['files']['index.html'], index_sha256)
        provenance = dict(line.split('=', 1) for line in
                          Path(f'{archive}.provenance').read_text().splitlines())
        self.assertEqual(provenance['sha256'], hashlib.sha256(archive.read_bytes()).hexdigest())

    def test_website_stage_deploys_the_site_root(self):
        self.copy('web/privacy-policy.html')
        site = self.write('release-artifacts/web/index.html', 'index\n').parent
        archive = self.root / 'release-artifacts/fractal-forge-web-v1.2.3.tar.gz'
        with tarfile.open(archive, 'w:gz') as bundle:
            bundle.add(site, arcname='web')
        self.write(f'{archive.relative_to(self.root)}.provenance',
                   f'version=1.2.3\nbuild_number=3\ncommit={self.env["RELEASE_COMMIT"]}\n'
                   f'sha256={hashlib.sha256(archive.read_bytes()).hexdigest()}\n')
        self.write('build/web/web/index.html', 'stale\n')
        self.stub('scripts/generate_release_evidence.py',
                  f'realpath "{archive.relative_to(self.root)}"\n')
        self.stub('bin/wrangler', '''[[ "$1 $2 $3" == 'pages deploy build/web' ]]
[[ -f build/web/index.html && ! -e build/web/web ]]
''')
        self.env['CLOUDFLARE_API_TOKEN'] = 'fixture'
        result = self.run_worker('scripts/release.sh', 'website', '--publish=1.2.3', '--build-number=3')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.root / 'build/web/index.html').read_text(), 'index\n')
        self.assertIn('website stage complete', result.stdout)

    def test_website_stage_requires_verified_manifest_to_list_archive(self):
        self.copy('web/privacy-policy.html')
        index = self.write('web/index.html', 'fixture')
        self.write('release-artifacts/evidence/release-manifest.json', '{}')
        archive = self.root / 'release-artifacts/fractal-forge-web-v1.2.3.tar.gz'
        with tarfile.open(archive, 'w:gz') as bundle:
            bundle.add(index, arcname='web/index.html')
        self.write(f'{archive.relative_to(self.root)}.provenance',
                   f'version=1.2.3\nbuild_number=3\ncommit={self.env["RELEASE_COMMIT"]}\n'
                   f'sha256={hashlib.sha256(archive.read_bytes()).hexdigest()}\n')
        self.stub('scripts/generate_release_evidence.py',
                  '[[ "$1" == --list-assets ]]\nprintf "%s\\n" "$LISTED_ASSET"\nexit "$LIST_ASSETS_EXIT"\n')
        self.stub('bin/wrangler', 'touch wrangler-called\n')
        self.env['CLOUDFLARE_API_TOKEN'] = 'fixture'
        marker = self.root / 'wrangler-called'
        command = ('scripts/release.sh', 'website', '--publish=1.2.3', '--build-number=3')
        archive_path = str(archive.resolve())

        for listed_asset, status, error in (
            (f'{archive_path}.bak', '0', f'Web archive is not listed in the release manifest: {archive_path}'),
            (archive_path, '1', 'Could not verify release manifest for website deployment'),
        ):
            with self.subTest(listed_asset=listed_asset, status=status):
                self.env.update(LISTED_ASSET=listed_asset, LIST_ASSETS_EXIT=status)
                result = self.run_worker(*command)
                self.assertNotEqual(result.returncode, 0, result.stdout)
                self.assertIn(error, result.stderr)
                self.assertFalse((self.root / 'build/web').exists())
                self.assertFalse(marker.exists())

        self.env.update(LISTED_ASSET=archive_path, LIST_ASSETS_EXIT='0')
        result = self.run_worker(*command)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(marker.exists())
        self.assertIn('website stage complete', result.stdout)


if __name__ == '__main__':
    unittest.main()
