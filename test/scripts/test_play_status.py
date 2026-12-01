"""Play status and publisher auth against a hermetic API double."""

import base64
import json
import os
from pathlib import Path
import subprocess
import textwrap

import pytest

ROOT = Path(__file__).resolve().parents[2]
NL = "\n"


def fake_api(temp):
    """Fake curl/openssl pair that records argv and the auth files curl receives."""
    bin_dir = temp / "bin"
    bin_dir.mkdir()
    calls = temp / "curl.calls"
    curl = bin_dir / "curl"
    curl.write_text(NL.join([
        "#!/usr/bin/env python3",
        "import json, os, stat, sys",
        "from pathlib import Path",
        "args = sys.argv[1:]",
        "url = next(arg for arg in reversed(args) if arg.startswith('https://'))",
        "method = args[args.index('-X') + 1] if '-X' in args else 'GET'",
        "auth_files = {}",
        "for option, value in zip(args, args[1:]):",
        "    prefix = {'-H': '@', '--data-urlencode': 'assertion@'}.get(option)",
        "    if not prefix or not value.startswith(prefix):",
        "        continue",
        "    if option == '--data-urlencode' and '=' in value:",
        "        continue  # curl parses name=content before name@filename",
        "    path = Path(value[len(prefix):]).resolve()",
        "    auth_files[option] = {'path': str(path), 'mode': stat.S_IMODE(path.stat().st_mode),",
        "                          'content': path.read_text()}",
        "call = dict(method=method, url=url, args=args, auth_files=auth_files)",
        "with open(os.environ['FAKE_CURL_CALLS'], 'a') as calls:",
        "    calls.write(json.dumps(call) + '\\n')",
        "if 'oauth2.googleapis.com/token' in url:",
        "    if os.environ.get('FAKE_OAUTH_REJECT') == '1':",
        "        sys.exit(22)",
        "    response = {'access_token': 'test-token'}",
        "elif url.endswith('/edits') and method == 'POST':",
        "    response = {'id': 'draft-edit'}",
        "elif url.endswith('/bundles?uploadType=media'):",
        "    response = {'versionCode': 119}",
        "elif '/tracks/production' in url:",
        "    response = {'track': 'production', 'releases': [",
        "        {'name': 'Fractal Forge 1.1.119 (119)', 'versionCodes': ['119'], 'status': 'completed'}]}",
        "elif url.endswith('/bundles'):",
        "    response = {'bundles': [",
        "        {'versionCode': 118, 'sha256': 'aa'}, {'versionCode': 119, 'sha256': 'bb'}]}",
        "else:",
        "    response = {}",
        "if '-o' in args:",
        "    Path(args[args.index('-o') + 1]).write_text(json.dumps(response))",
        "    if '-w' in args:",
        "        print('200', end='')",
        "else:",
        "    print(json.dumps(response))",
        "",
    ]))
    curl.chmod(0o755)
    openssl = bin_dir / "openssl"
    openssl.write_text(NL.join([
        "#!/bin/sh",
        "if [ \"$1\" = dgst ]; then cat >/dev/null; printf signature; else exec /usr/bin/openssl \"$@\"; fi",
        "",
    ]))
    openssl.chmod(0o755)
    credentials = temp / "service-account.json"
    credentials.write_text(json.dumps({"client_email": "release@example.invalid",
                                       "private_key": "test-key"}))
    # A valid TMPDIR that would make curl misparse a literal assertion@<path>.
    scratch = temp / "scratch=private"
    scratch.mkdir()
    environment = os.environ.copy()
    environment.update(PATH=str(bin_dir) + os.pathsep + environment.get("PATH", ""),
                       TMPDIR=str(scratch), PLAY_SERVICE_ACCOUNT_JSON=str(credentials),
                       FAKE_CURL_CALLS=str(calls), FAKE_OAUTH_REJECT="0", PLAY_TRACK="production")
    return environment, calls


def run_status(temp, *arguments, environment=None):
    environment = environment or fake_api(temp)[0]
    return subprocess.run(["bash", str(ROOT / "scripts/ci/play-status.sh"), *arguments],
                          cwd=ROOT, env=environment, text=True, capture_output=True, timeout=30)


def test_status_reports_the_live_track_without_publishing(tmp_path):
    environment, calls = fake_api(tmp_path)
    result = run_status(tmp_path, environment=environment)
    assert result.returncode == 0, result.stderr
    status = json.loads(result.stdout)
    assert status["track"] == "production"
    assert status["trackVersionCodes"] == ["119"]
    assert status["latestVersionCode"] == 119
    assert status["uploadedVersionCodes"] == [118, 119]
    assert status["bundleSha256"]["119"] == "bb"
    assert status["releases"][0]["status"] == "completed"

    requests = [f"{call['method']} {call['url']}" for call in read_calls(calls)]
    edit_posts = [line for line in requests if line.startswith("POST ") and line.endswith("/edits")]
    deletes = [line for line in requests if line.startswith("DELETE ")]
    assert len(edit_posts) == 1, requests
    assert len(deletes) == 1, requests
    forbidden = [line for line in requests if "upload" in line or ":commit" in line]
    assert forbidden == []


def read_calls(path):
    return [json.loads(line) for line in path.read_text().splitlines()]


def run_upload(temp, environment, *, valid_bundletool=True):
    # The uploader binds relative build metadata to its own project root.
    project = temp / "project"
    (project / "scripts/ci").mkdir(parents=True)
    for relative in ("scripts/build-upload-playstore.sh", "scripts/ci/play-api.sh",
                     "scripts/ci/bundletool.sh"):
        (project / relative).write_bytes((ROOT / relative).read_bytes())
    (project / "play-console-upload").mkdir()
    (project / "play-console-upload/LATEST_BUILD_INFO.txt").write_text(
        "versionName=1.1.119\nbuildNumber=119\n"
    )
    aab = temp / "app.aab"
    aab.write_bytes(b"test bundle")
    jar = temp / "bundletool.jar"
    jar.write_bytes(b"" if valid_bundletool else b"corrupt cache")
    for name, script in {
        "java": '''
            [ "$1" = -jar ] && [ "$2" = "$BUNDLETOOL_JAR" ] || exit 99
            case "$*" in
              *versionName*) echo 1.1.119 ;;
              *versionCode*) echo 119 ;;
              *@package*) echo com.trebuchetdynamics.fractal.forge ;;
            esac
        ''',
        "sha256sum": '''
            if [ "$1" = "$BUNDLETOOL_JAR" ] && [ ! -s "$1" ]; then
              echo a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29
            else
              exec /usr/bin/sha256sum "$@"
            fi
        ''',
    }.items():
        stub = temp / "bin" / name
        stub.write_text("#!/bin/sh\n" + textwrap.dedent(script))
        stub.chmod(0o755)
    return subprocess.run(
        ["bash", str(project / "scripts/build-upload-playstore.sh"), "--prebuilt-aab", str(aab),
         "--expected-version", "1.1.119", "--expected-build-number", "119"],
        cwd=project, text=True, capture_output=True, timeout=30,
        env={**environment, "BUNDLETOOL_JAR": str(jar), "PLAY_RELEASE_STATUS": "completed",
             "PLAY_PACKAGE_NAME": "com.trebuchetdynamics.fractal.forge",
             "PLAY_LISTINGS_JSON": "", "PLAY_LISTING_TITLE": "", "PLAY_LISTING_ICON": "",
             "PLAY_RECEIPT_PATH": str(temp / "receipt.json")},
    )


@pytest.mark.parametrize("entrypoint", ["status", "upload", "upload_oauth_rejected"])
def test_play_credentials_stay_off_curl_argv(tmp_path, entrypoint):
    environment, trace = fake_api(tmp_path)
    if entrypoint == "upload_oauth_rejected":
        environment["FAKE_OAUTH_REJECT"] = "1"
    if entrypoint == "status":
        result = run_status(tmp_path, environment=environment)
    else:
        result = run_upload(tmp_path, environment)
    receipt = tmp_path / "receipt.json"
    if entrypoint == "upload_oauth_rejected":
        assert result.returncode != 0
        assert "could not exchange the Play service-account assertion for a token" in result.stderr
        assert not receipt.exists()
    else:
        assert result.returncode == 0, result.stderr
    if entrypoint == "upload":
        assert "Upload complete:" in result.stdout
        assert json.loads(receipt.read_text())["postCommitVerified"] is True

    oauth, *publisher = read_calls(trace)
    assert oauth["url"] == "https://oauth2.googleapis.com/token"
    assert not any(arg.startswith("assertion=") for arg in oauth["args"])
    assertion_file = oauth["auth_files"]["--data-urlencode"]
    header, claims, signature = assertion_file["content"].split(".")
    assert base64.urlsafe_b64decode(header + "==") == b'{"alg":"RS256","typ":"JWT"}'
    assert json.loads(base64.urlsafe_b64decode(claims + "=="))["aud"] == oauth["url"]
    assert signature == "c2lnbmF0dXJl"  # base64url of the openssl stub's signature, no newline
    assert bool(publisher) == (entrypoint != "upload_oauth_rejected")
    for call in [oauth, *publisher]:
        assert not any("test-token" in arg or assertion_file["content"] in arg for arg in call["args"])
    for call in publisher:
        assert call["auth_files"]["-H"]["content"] == "Authorization: Bearer test-token\n"
    for call in [oauth, *publisher]:
        for auth_file in call["auth_files"].values():
            assert auth_file["mode"] == 0o600
            assert not Path(auth_file["path"]).exists()


def test_upload_rejects_bad_bundletool_download_before_contacting_play(tmp_path):
    environment, trace = fake_api(tmp_path)
    result = run_upload(tmp_path, environment, valid_bundletool=False)

    assert result.returncode == 1, result.stderr
    assert "[build-upload-playstore] ERROR: bundletool checksum verification failed" in result.stderr
    (download,) = read_calls(trace)
    assert download["url"].startswith("https://github.com/google/bundletool/releases/download/")
    assert not (tmp_path / "bundletool.jar.download").exists()
    assert not (tmp_path / "receipt.json").exists()


def test_pretty_output_is_human_readable(tmp_path):
    result = run_status(tmp_path, "--pretty")
    assert result.returncode == 0, result.stderr
    assert "latest consumed version code: 119" in result.stdout
    assert "completed" in result.stdout


def test_missing_credentials_are_a_setup_refusal(tmp_path):
    environment, _ = fake_api(tmp_path)
    environment["PLAY_SERVICE_ACCOUNT_JSON"] = str(tmp_path / "absent.json")
    result = run_status(tmp_path, environment=environment)
    assert result.returncode == 2
    assert "unavailable" in result.stderr.lower()


def test_readback_keeps_its_read_only_contract_after_the_helper_refactor():
    source = (ROOT / "scripts/ci/play-readback.sh").read_text(encoding="utf-8")
    assert '. "$SCRIPT_DIR/play-api.sh"' in source
    assert "play_discard_edit" in source
    assert "upload" not in source
    assert ":commit" not in source


def test_the_shared_helper_never_publishes():
    source = (ROOT / "scripts/ci/play-api.sh").read_text(encoding="utf-8")
    assert "uploadType" not in source
    assert ":commit" not in source
    assert "-X DELETE" in source
