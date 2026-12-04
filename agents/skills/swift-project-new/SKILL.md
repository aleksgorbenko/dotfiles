---
name: swift-project-new
description: Create a new macOS app from an XcodeGen project.yml template with the full day-1 toolchain (Make targets, App Store and Direct release pipelines, release gate, lint and vocabulary rules, scans, CI, AGENTS.md) and its storefront, brand-assets, website and GitHub entries. Use when the user says "new Xcode project", "start a new macOS app", "scaffold an app", "bootstrap an app", "create project.yml", or "set up XcodeGen for a new app". Not for migrating an existing project (follow rules/swift/xcode.md) or for APP.md/DOMAIN.md docs (use swift-project-docs).
---

# New Xcode project

1. Ask for the app name (UpperCamelCase) and minimum macOS version.
2. First time on this Mac: copy `owner.env.example` to `~/.config/swift-project-new/owner.env` (0600) and fill it; it never goes into a repo.
3. Once per Mac: `asc web auth login --apple-id EMAIL`.
4. Run `~/.claude/skills/swift-project-new/new-project.sh <dir> <AppName> [macos]`: it writes the project, runs `make install-hooks` and `make check-release`, makes the first commit, then runs `make setup-ci` when the GitHub repo exists.
5. Run every `todo:` line it prints, in order; the last is `make setup-ci`.
6. `make setup-ci` stops once for the only Apple step without an API: in the Xcode window it opens on `<App>.xcodeproj`, choose Integrate > Create Workflow and grant the private SwiftKit repo; it waits, then applies `appstore/xcode-cloud.json` and fails unless the first Xcode Cloud run passes.
7. Run `swift-project-docs` for APP.md and DOMAIN.md; add each enforced word to `.swiftlint.yml` `custom_rules` and `scripts/check_strings.py` `BANNED`.
8. Propose ADRs for the project's decisions; write each only after the owner agrees.

## What the script makes

| Part | Holds |
|---|---|
| `project.yml`, `xcconfigs/Config.xcconfig` | App Store and Direct targets (`APPSTORE`/`DIRECT` flags, `Distribution` value), `Debug`, `Release-AppStore`, `Release-TestFlight` and `Release-Direct` configurations (`ENVIRONMENT` Xcode, Production, Sandbox), Info.plist and entitlements generated from `project.yml`, SwiftKit 6 products per channel (Sparkle in Direct only, Sentry alerting in both), unit, UI and Direct UI test targets, `__APP__-Demo` scheme, `marketing/demo` resources left out of release builds, settings from the owner profile |
| Test plans | full, unit, UI and Direct UI plans written from the generated target IDs; demo variable `<APP>_DEMO=1`; `UITestSupport` accessibility audit helper |
| `Makefile`, `scripts/` | build, run, install, tests, coverage, TSan, profiles, release gate, strict SwiftLint (every rule on, house custom rules), duplicate scan (PMD CPD), dead-code scan, Sentry dSYM upload on every publish, and every `package-*`, `preflight-*`, `setup-*`, `publish-*`, `submit-*` and `unpublish-direct` step, with script tests |
| `homebrew/` | cask source; `make publish-direct` renders it into the owner's `homebrew-tap` repo |
| `appstore/` | asc metadata, `app.json`, trial and activation in-app purchases, offer-code message, privacy answers (crash and diagnostic data, not linked) |
| `.env.op` | 1Password reference for the Sentry upload token |
| `<slug>-cli`, `Packages/<App>CLI` | command-line tool in `Contents/Helpers` with `--version` and a test; new commands go in the package |
| `.github/`, `ci_scripts/` | Linux scans, macOS jobs behind `MACOS_CI`, release workflow, CodeQL, Xcode Cloud scripts |
| `AGENTS.md`, `CLAUDE.md` | start-of-session steps and never-break rules; `CLAUDE.md` is `@AGENTS.md` |
| `docs/adr/README.md` | empty index; no template ADRs |
| Other repos | `storefronts` `new-product`, `brand-assets-kit` `new-product`, website `new-app`, `infra-github` `new-repo` |

- Set `SPARKLE_PUBLIC_ED_KEY`, `APP_STORE_APP_ID`, `CREEM_CHECKOUT_URL` and `SENTRY_DSN` once they exist.
- After a change to Bukku's tooling, diff every template file against Bukku (`__APP__` filled with `Bukku`) and port each generic difference in the same change.
- Add a package under `Packages/<Name>` and its products in `project.yml` (`excludeFromProject: true`), then `make generate-project`: it rewrites the workspace, and `ANALYZE_PACKAGES` and Xcode Cloud (which builds the workspace) pick the package up.
- Reusable code lives in SwiftKit (`https://github.com/aleksgorbenko/SwiftKit`): `SystemKit`, `FuzzyRank`, `WindowKit`, `SettingsKit` (Settings tabs, sections, rows, pickers, badges; `LicenceSettingsTabView` lives in `LicenceKitUI`), `CLIKit`, `ShortcutKit`, `UpdaterInterface`, `SparkleUpdater`, `LicenceKit`, `LicenceKitAppStore`, `LicenceKitDirect`, `LicenceKitUI`, `AlertingKit`, `AlertingKitSentry`.
