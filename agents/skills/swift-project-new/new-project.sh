#!/bin/bash
set -euo pipefail

usage() { echo "usage: new-project.sh <dir> <AppName> [macos-version]" >&2; exit 1; }
[ $# -ge 2 ] || usage

profile="${SWIFT_PROJECT_OWNER:-$HOME/.config/swift-project-new/owner.env}"
[ -f "$profile" ] || { echo "error: missing $profile (copy owner.env.example from this skill)" >&2; exit 1; }
# shellcheck source=/dev/null
. "$profile"
for key in $(sed -n 's/^\([A-Z_]*\)=.*/\1/p' "$(dirname "$0")/owner.env.example"); do
  [ -n "${!key:-}" ] || { echo "error: $key is empty in $profile (see owner.env.example)" >&2; exit 1; }
done

dir=$1 app=$2 macos=${3:-15.5}
slug=$(printf '%s' "$app" | tr '[:upper:]' '[:lower:]')
bundle="$BUNDLE_ID_PREFIX.$app"
demo_variable="$(printf '%s' "$app" | tr '[:lower:]' '[:upper:]')_DEMO"
skill="$(cd "$(dirname "$0")" && pwd)"
template="$skill/template"
[[ "$app" =~ ^[A-Z][A-Za-z0-9]+$ ]] || { echo "error: AppName must be UpperCamelCase letters and digits" >&2; exit 1; }
[ ! -e "$dir/project.yml" ] || { echo "error: $dir/project.yml already exists" >&2; exit 1; }

fill() {
  sed -e "s|__APP__|$app|g" -e "s|__SLUG__|$slug|g" -e "s|__BUNDLE_ID__|$bundle|g" \
    -e "s|__TEAM_ID__|$TEAM_ID|g" -e "s|__OWNER__|$OWNER|g" -e "s|__MACOS__|$macos|g" \
    -e "s|__DEVELOPER_ID_CERTIFICATE__|$DEVELOPER_ID_CERTIFICATE|g" \
    -e "s|__RELEASES_OWNER__|$RELEASES_OWNER|g" -e "s|__FEED_HOST__|$FEED_HOST|g" -e "s|__FEED_REPO__|$FEED_REPO|g" \
    -e "s|__BASE_TERRITORY__|$BASE_TERRITORY|g" \
    -e "s|__LOCALE__|$LOCALE|g" -e "s|__CONTACT_EMAIL__|$CONTACT_EMAIL|g" \
    -e "s|__CONTACT_FIRST_NAME__|$CONTACT_FIRST_NAME|g" -e "s|__CONTACT_LAST_NAME__|$CONTACT_LAST_NAME|g" \
    -e "s|__CONTACT_PHONE__|$CONTACT_PHONE|g" -e "s|__YEAR__|$(date +%Y)|g" \
    -e "s|__DEMO_VARIABLE__|$demo_variable|g" -e "s|__SENTRY_ORG__|$SENTRY_ORG|g" \
    -e "s|__SENTRY_TOKEN_ITEM__|$SENTRY_TOKEN_ITEM|g" "$1" > "$2"
}

destination() {
  case "$1" in
    gitignore) echo .gitignore ;;
    vale.ini) echo .vale.ini ;;
    yamllint.yaml) echo .yamllint.yaml ;;
    vale/*) echo ".$1" ;;
    PrivacyInfo.xcprivacy) echo "$app/PrivacyInfo.xcprivacy" ;;
    homebrew/cask.rb) echo "homebrew/$slug.rb" ;;
    *) printf '%s' "$1" | sed -e "s|__LOCALE__|$LOCALE|g" -e "s|__APP__|$app|g" -e "s|__SLUG__|$slug|g" ;;
  esac
}

mkdir -p "$dir"
(cd "$template" && find . -type f ! -name .DS_Store ! -path '*/__pycache__/*' | sed 's|^\./||') | while read -r relative; do
  target="$dir/$(destination "$relative")"
  mkdir -p "$(dirname "$target")"
  fill "$template/$relative" "$target"
done
chmod +x "$dir"/scripts/*.py "$dir"/scripts/*.sh "$dir"/ci_scripts/*.sh

mkdir -p "$dir/$app/Assets.xcassets/AppIcon.appiconset" "$dir/$app/Assets.xcassets/AccentColor.colorset" \
  "$dir/${app}Tests" "$dir/${app}UITests" "$dir/${app}DirectUITests"
printf '{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n' > "$dir/$app/Assets.xcassets/Contents.json"
printf '{\n  "images" : [],\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n' > "$dir/$app/Assets.xcassets/AppIcon.appiconset/Contents.json"
printf '{\n  "colors" : [],\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n' > "$dir/$app/Assets.xcassets/AccentColor.colorset/Contents.json"

cat > "$dir/$app/${app}App.swift" <<EOF
import SwiftUI

@main
internal struct ${app}App: App {
    internal var body: some Scene {
        WindowGroup {
            Text("$app")
                .padding()
        }
    }
}
EOF

cat > "$dir/${app}Tests/${app}Tests.swift" <<EOF
import Testing

@testable import $app

@Suite
internal struct ${app}Tests {
    @Test
    internal func launches() {
        #expect(Bool(true))
    }
}
EOF

cat > "$dir/${app}UITests/${app}UITests.swift" <<EOF
import XCTest

nonisolated internal final class ${app}UITests: XCTestCase {
    @MainActor
    internal func testLaunches() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertEqual(app.state, .runningForeground)
    }
}
EOF

cat > "$dir/${app}DirectUITests/${app}DirectUITests.swift" <<EOF
import XCTest

nonisolated internal final class ${app}DirectUITests: XCTestCase {
    @MainActor
    internal func testLaunches() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertEqual(app.state, .runningForeground)
    }
}
EOF

(cd "$dir" && swiftlint lint --fix --only-rule sorted_imports --quiet)
(cd "$dir" && python3 scripts/storekit_config.py --products appstore/in-app-purchases.json \
  --app-config appstore/app.json --output "$app.storekit")
for plan in "$app" "$app-Unit" "$app-UI" "$app-Direct-UI"; do echo "{}" > "$dir/$plan.xctestplan"; done
(cd "$dir" && xcodegen generate --spec project.yml --quiet)
python3 "$skill/write-test-plans.py" "$dir" "$app" "$demo_variable"
(cd "$dir" && xcodegen generate --spec project.yml --quiet)


scaffold() {
  local repo=$1 target=$2
  shift 2
  if [ -d "$repo" ] && make -C "$repo" -n "$target" "$@" > /dev/null 2>&1; then
    make -C "$repo" "$target" "$@"
  else
    echo "todo: make -C $repo $target $*"
  fi
}
scaffold "$STOREFRONTS_DIR" new-product APP="$app" SLUG="$slug"
scaffold "$BRAND_ASSETS_DIR" new-product PRODUCT="$(cd "$dir" && pwd)" APP="$app" BUNDLE_ID="$bundle"
scaffold "$SITE_DIR" new-app APP="$app" SLUG="$slug"
scaffold "$INFRA_GITHUB_DIR" new-repo NAME="$app" DESCRIPTION="$app for macOS"

(
  cd "$dir"
  command git init -q -b main
  scripts/workspace.py write
  make install-hooks
  make resolve-packages
  command git add -A
  make check-release
  command git add -A
  command git commit -q -m "chore: new $app project"
)

if (cd "$dir" && command git ls-remote "git@github.com:$RELEASES_OWNER/$app.git" > /dev/null 2>&1); then
  make -C "$dir" setup-ci
else
  echo "todo: make -C $INFRA_GITHUB_DIR plan-repos apply"
  echo "todo: make -C $dir setup-ci"
fi

echo "todo: create Sentry project $slug in $SENTRY_ORG; put its DSN in SENTRY_DSN (xcconfigs/Config.xcconfig)"
echo "created $dir; open $dir/$app.xcworkspace"
