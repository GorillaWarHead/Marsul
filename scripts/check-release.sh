#!/bin/bash
# Run in a clean checkout (GitHub Actions) or a temporary git archive (pre-push).
set -euo pipefail
cd "$(dirname "$0")/.."
if ! command -v node >/dev/null; then
  echo "Marsul needs Node.js. Run git push from a terminal where node is available." >&2
  exit 1
fi
scratch=$(mktemp -d "${TMPDIR:-/tmp}/marsul-check.XXXXXXXX")
trap 'rm -rf "$scratch"' EXIT
node test.cjs
xcrun swiftc BadgeGate.swift GateTests.swift -o "$scratch/MarsulGateTests"
"$scratch/MarsulGateTests"
bash build.sh
xcrun lipo Marsul.app/Contents/MacOS/Marsul -verify_arch arm64
version=$(plutil -extract CFBundleShortVersionString raw Marsul.app/Contents/Info.plist)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid version: $version" >&2; exit 1; }
archive="Marsul-Mac-$version.zip"
ditto -c -k --keepParent Marsul.app "$archive"
ditto -x -k "$archive" "$scratch/verify"
codesign --verify --strict "$scratch/verify/Marsul.app"
shasum -a 256 "$archive" > "$archive.sha256"
shasum -a 256 -c "$archive.sha256"
