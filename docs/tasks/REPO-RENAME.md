# REPO-RENAME — flutter-fractal-forge to fractal-forge

Owner direction, 2026-12-06: rename the GitHub repository
`TrebuchetDynamics/flutter-fractal-forge` to `TrebuchetDynamics/fractal-forge`
and update live references. Nothing else is authorized. The Android
applicationId and namespace, the Dart package `flutter_fractals`, the Rust crate
names, the `fractalforge://` scheme and `fractal.trebuchetdynamics.com` host,
`assetlinks.json`, signing, version and build number do not change.

## Preconditions (checked 2026-12-06)

1. `gh api repos/TrebuchetDynamics/fractal-forge` returned HTTP 404: the name is free.
2. F-Droid fdroiddata merge request !46920 ("New app: Fractal Forge") is
   **merged** (updated 2026-12-06T18:18:26Z), so it is not open under review.
3. No `release.sh`, `release_next`, `release_platform_lanes` or `fdroid`
   process was running.
4. **Failed, then repaired separately.** The common offline gate on unchanged
   `main` at `aadd226b` passed six stages and failed `python-tests` (2 failed,
   795 passed, 1 skipped); both failures still occurred at `855059da` and are
   unrelated to the rename. The owner chose to fix `main` first through issue
   #397; this branch waits for that fix and a green gate before merging.

## Inventory

`git grep -n -I -F "flutter-fractal-forge"` at `855059da`: 443 matching lines
in 155 files. 25 files are updated (bucket A). Every hit is in exactly one bucket.

### A. Live reference, updated

Only the repository slug, URL or the clone directory that the new URL
creates (`cd fractal-forge`) changed.

| File | What |
| --- | --- |
| .github/ISSUE_TEMPLATE/config.yml, feature_request.yml | contributing and issues links |
| README.md | release badge and links, clone command, issue links |
| CONTRIBUTING.md | fork and upstream clone commands |
| PRD.md | issue #8 link |
| docs/README.md | issues link (queue section) |
| docs/engineering/performance/PERFORMANCE.md | issue #12 comment link |
| docs/engineering/release/FDROID.md | Repo URL instruction |
| docs/engineering/testing/waydroid-headless.md | issue #3 and #4 comment links |
| docs/store_listing/PRIVACY_POLICY.md | issues link |
| docs/deployment/WEB_PREVIEW_GITHUB_PAGES.md | GitHub Pages base href `/fractal-forge/` |
| lib/features/settings/settings_screen.dart | source link shown to users |
| scripts/build-fdroid.sh | SourceCode, IssueTracker, Changelog, Repo, binary URLs |
| scripts/build-web-preview.sh | default Pages base href and landing-link check |
| scripts/release_fdroid_mr.py | release link in the MR comment text |
| scripts/release_next.py | default `GITHUB_RELEASE_REPO` |
| web/landing.html, web/privacy-policy.html | GitHub links |
| package.json, package-lock.json | npm package name `fractal-forge-web-smoke` |
| test/screens/settings_screen_a11y_test.dart | expected source link |
| test/modules/readme_catalog_claims_test.dart | expected README release link |
| test/scripts/fdroid_pipeline.bats | expected F-Droid metadata URLs |
| test/scripts/test_docs_entry_points.py | expected issues link |
| test/scripts/test_release_platform_lanes.py | landing fixture link |

No l10n string contains the URL (the lib/l10n hits are local paths in AGENTS.md).

### B. Historical or evidence, untouched

- Local directory paths such as `workspace-sidon/trebuchet-dynamics/flutter-fractal-forge`
  and `flutter-fractal-forge/opensource/...` in AGENTS.md files, docs/analysis,
  docs/opensource_audits and task records: local checkout names, not the repository URL.
- All 20 hits in tasks/items: done records; the hits are local paths.
- docs/tasks/**, docs/qa/** (including docs/qa/fdroid-kifs/README.md and
  evidence logs), docs/planning/** (historical snapshots per docs/README.md),
  docs/engineering/release/ALL_PLATFORMS_1.1.119.md, ALL_PLATFORMS_1.1.120.md,
  PLAY_1.1.127.md, docs/engineering/third-party-audit-2026-12.md,
  research/**, todo.archive.md. Old GitHub URLs there redirect.
- The Orbi branch name in docs/tasks/RUST-M2-LINUX-SESSION.md.

### C. Identifiers that only look like the repository name, kept

| Identifier | Decision |
| --- | --- |
| Cloudflare Pages project `flutter-fractal-forge` (scripts/release.sh, scripts/release_platform_lanes.py, release docs) | Kept. It names an external Cloudflare project; renaming it would break deploys. |
| GitLab mirror URLs (docs/engineering/release/MULTIPLATFORM.md, test/scripts/fdroid_pipeline.bats negative check) | Kept. GitLab is not renamed and was dropped on 2026-12-02. |
| Skill `.claude/skills/run-flutter-fractal-forge` (and its .gitignore and docs/catalog mentions) | Kept. Agents and sessions invoke it by this name; renaming breaks those invocations for no user benefit. |
| `~/.android-upload-keys/flutter-fractal-forge/` | Kept. Local key directory on the release host. |
| CLAUDE.md heading and Karpathy localization path | Kept. Names the local checkout directory. |

## After the rename

External follow-ups and their status are in the PR report and in the
owner's rename receipt.
