# __APP__

## Setup

- `make install-hooks`: pre-commit lint, format check, project check, staged-secret scan.
- App Store Connect API key in the Keychain (`asc:key-id`, `asc:issuer-id`, `asc:key-p8`).
- Notarisation: `xcrun notarytool store-credentials notary --key AuthKey_XXXX.p8 --key-id <id> --issuer <issuer>`.
- Sparkle: build `__APP__-Direct` once, run Sparkle's `generate_keys -p`, put the key in `SPARKLE_PUBLIC_ED_KEY`.
- Sentry: project `__SLUG__` in `__SENTRY_ORG__`; its DSN in `SENTRY_DSN`; `.env.op` holds the 1Password reference for the upload token.
- Dependabot is configured but off (`open-pull-requests-limit: 0` in `.github/dependabot.yml`); remove those lines to turn version-update PRs back on.
- `make run` builds and opens the app; `make help` lists every target.

## Checks

| Check | Command | State |
|---|---|---|
| Release gate | `make check-release` | Before every package |
| Coverage floor 80% (views excluded) | `make test-coverage` | Xcode Cloud, release gate |
| No warnings | `make check-warnings XCODEBUILD_LOG=…` | Release gate |
| Analyzer rules | `make lint-analyze` | Release gate |
| Lint, prose, spelling, vocabulary | `make lint` | Pre-commit |
| Dead code (outskirts; code only tests use counts as unused) | `make scan-dead-code` | macOS CI, release gate |
| Duplicate code (PMD CPD, 50 tokens) | `make scan-duplicates` | macOS CI, release gate |
| Package locks match Xcode Cloud | `make check-packages-resolved` | Release gate |
| Entitlements match source | `make verify-direct`, `make verify-appstore` | Part of packaging |
| Archive environment matches configuration | `make verify-appstore` | Part of packaging |
| Secret and dependency scans | `make scan-secrets`, `make scan-dependencies` | Every pull request (Linux) |
| Thread Sanitizer | `make test-unit-tsan` | Pull requests on macOS CI |
| xcbeautify | `XCBEAUTIFY=xcbeautify` on test targets | On in CI, off locally |
| UI tests + accessibility audit | `make test-ui` | Manual |
| Direct-only UI tests | `make test-ui-direct` | Manual |
| Memory, CPU, launch profiles | `make profile-memory`, `make profile-cpu`, `make profile-launch` | Manual |
| CodeQL | Actions ▸ CodeQL ▸ Run workflow | Manual; paid on private repos |
| Licence acknowledgements | `make generate-licences` | Manual |
| macOS CI on GitHub | `gh variable set MACOS_CI --body true` | Off |

## Targets, configurations, schemes

| | `__APP__` | `__APP__-Direct` |
|---|---|---|
| Distribution | Mac App Store, TestFlight | Direct, Developer ID |
| Sandboxed | Yes | No |
| Compilation condition | `APPSTORE` | `DIRECT` |
| Sparkle | Not linked | `SparkleUpdater` |
| Info.plist, entitlements | Generated from `project.yml` | Generated from `project.yml` |

- Two targets, not one target with `#if`: a package dependency links into every configuration of a target, so only a second target keeps Sparkle out of the App Store build.
- Configurations: `Debug`, `Release-AppStore`, `Release-TestFlight` (`ENVIRONMENT = Sandbox`), `Release-Direct`; `xcconfigs/Config.xcconfig` holds every shared value.
- Schemes: `__APP__`, `__APP__-Direct`, `__APP__-Demo` (runs with `__DEMO_VARIABLE__=1`).
- Packages read the channel from the `Distribution` Info.plist value, never from `APPSTORE`.

## Command line

- `__SLUG__` sits in `__APP__.app/Contents/Helpers`; target `__SLUG__-cli`, commands in `Packages/__APP__CLI`.
- `__SLUG__ --version` prints `MARKETING_VERSION` from the tool's embedded Info.plist.
- Add a command as a `ParsableCommand` in `Packages/__APP__CLI` with a test; the Shortcuts action and the command share one service.

## Auto-update (Direct only)

- Signing key: Ed25519 from Sparkle's `generate_keys`, in the login Keychain.
- Public key: `SPARKLE_PUBLIC_ED_KEY`, not secret.
- Feed: `https://__FEED_HOST__/apps/__SLUG__/appcast.xml`, from the releases repo.
- DMGs: GitHub Releases on the releases repo; `https://__FEED_HOST__/apps/__SLUG__/download/vX.Y.Z/__APP__-X.Y.Z.dmg` redirects to them.

## Release

| Step | Direct | App Store | TestFlight |
|---|---|---|---|
| version | `make bump NEW_VERSION=X.Y.Z` | | |
| setup | | `make setup-appstore` | `make setup-testflight` |
| publish | `make publish-direct` | `make publish-appstore` | `make publish-testflight` |
| submit | | `make submit-appstore` | `make submit-testflight` |
| rollback | `make unpublish-direct` | | |
| check | `make status-distribution` | `make validate-appstore` | `make status-appstore` |

- Every step takes `DRY_RUN=1`; publish steps take `SKIP_BUILD=1`.
- Every publish step uploads the archive's dSYMs to Sentry (`make upload-sentry-symbols`).
- Each `publish-direct` step is its own target (`make publish-creem`); Gumroad runs only with `make publish-gumroad`.
- Homebrew: `make publish-direct` pushes the cask to `<owner>/homebrew-tap` after `check-homebrew`; users install with `brew install --cask <owner>/tap/__SLUG__`.

### Release notes

`release-notes/X.Y.Z.md` is the only source for GitHub, Sparkle, the blog, Gumroad and the App Store; `python3 scripts/release-notes.py check` (run by preflight) enforces:

- Semver `X.Y.Z` everywhere.
- Sections in this order, empty ones left out: `### New`, `### Improved`, `### Fixed`.
- Only `- ` bullets; one user-facing change per bullet.
- A bullet ending in ` †` is Direct only.
- By convention each bullet opens with an emoji (the App Store and TestFlight drop it), and the first release is the single line `Initial release.`

| Channel | Rendering |
|---|---|
| GitHub Releases | Markdown as is |
| Sparkle | `<h3>` + `<ul>` |
| Blog, Gumroad | `## X.Y.Z`, the date as plain text, then the sections |
| App Store, TestFlight | Plain text, `•` bullets; skipped for 1.0.0 |
