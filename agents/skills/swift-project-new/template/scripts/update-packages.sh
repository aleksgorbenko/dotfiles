#!/usr/bin/env bash
set -euo pipefail

swiftkit="${1:-}"
if [ -n "$swiftkit" ]; then
  [[ "$swiftkit" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "error: SWIFTKIT must be X.Y.Z" >&2; exit 1; }
  sed -i '' -E "/aleksgorbenko\/SwiftKit/{n;s/majorVersion: .*/majorVersion: $swiftkit/;}" project.yml
  for manifest in Packages/*/Package.swift; do
    sed -i '' -E "s#(github.com/aleksgorbenko/SwiftKit\", from: \")[0-9.]+#\1$swiftkit#" "$manifest"
  done
  grep -q "majorVersion: $swiftkit" project.yml || { echo "error: project.yml SwiftKit version not set" >&2; exit 1; }
  echo "== SwiftKit $swiftkit in project.yml and Packages/*/Package.swift"
fi
rm -f __APP__.xcworkspace/xcshareddata/swiftpm/Package.resolved __APP__.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved
echo "== workspace and project locks removed; xcodebuild resolves them again"
