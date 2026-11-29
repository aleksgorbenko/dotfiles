#!/bin/bash
set -euo pipefail

XCCONFIG="xcconfigs/Config.xcconfig"
REMOTE="git@github.com:__RELEASES_OWNER__/__APP__.git"
WORKFLOW="$(jq -r '.workflows[0].attributes.name' appstore/xcode-cloud.json)"
ONBOARDING_TIMEOUT_SECONDS=1800
POLL_SECONDS=15

log() { printf '== %s\n' "$*"; }
fail() { printf 'error: %s\n' "$*" >&2; exit 1; }

app_id() { sed -n 's/^APP_STORE_APP_ID *= *\([0-9][0-9]*\).*/\1/p' "$XCCONFIG"; }

commit_and_push() {
  local message=$1
  shift
  [ -n "$(command git status --porcelain -- "$@")" ] || return 0
  command git add -- "$@"
  command git commit -q -m "$message" -- "$@"
  command git push -q origin main
}

xcode_cloud_products() { asc xcode-cloud products list --app "$1" --output json | jq '.data | length'; }

command git rev-parse --verify -q HEAD > /dev/null || fail "no commit yet: run make check-release and commit"
[ "$(command git branch --show-current)" = main ] || fail "run make setup-ci on main"
[ -z "$(command git status --porcelain)" ] || fail "commit or stash your changes first"

log "GitHub remote"
command git remote get-url origin > /dev/null 2>&1 || command git remote add origin "$REMOTE"
command git ls-remote origin > /dev/null 2>&1 || fail "no GitHub repo at $REMOTE: in infra-github run make plan-repos, then make apply"
command git push -q -u origin main

log "App Store app"
make create-appstore
[ -n "$(app_id)" ] || fail "no APP_STORE_APP_ID in $XCCONFIG after make create-appstore"
commit_and_push "chore(appstore): App Store app ID" "$XCCONFIG"

log "Xcode Cloud product"
if [ "$(xcode_cloud_products "$(app_id)")" = 0 ]; then
  printf 'In Xcode choose Integrate > Create Workflow, then grant the private SwiftKit repo in App Store Connect.\n'
  waited=0
  until [ "$(xcode_cloud_products "$(app_id)")" != 0 ]; do
    [ "$waited" -lt "$ONBOARDING_TIMEOUT_SECONDS" ] || fail "no Xcode Cloud product after $ONBOARDING_TIMEOUT_SECONDS seconds: run make setup-ci again once it exists"
    sleep "$POLL_SECONDS"
    waited=$((waited + POLL_SECONDS))
  done
fi
commit_and_push "chore(ci): Xcode Cloud manifest" "__APP__.xcodeproj/xcshareddata/xcodecloud"

log "Xcode Cloud workflow $WORKFLOW"
make setup-xcode-cloud

log "First Xcode Cloud run"
report="$(asc xcode-cloud run --app "$(app_id)" --workflow "$WORKFLOW" --branch main --wait --doctor --output markdown)"
printf '%s\n' "$report"
printf '%s\n' "$report" | grep -Eq '^\| completionStatus +\| SUCCEEDED +\|' || fail "the first Xcode Cloud run did not succeed"
log "CI is green"
