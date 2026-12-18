#!/bin/bash
# Run only after reviewing this checkout, including the hook and test inputs.
set -euo pipefail
cd "$(dirname "$0")/.."
if git config --get core.hooksPath >/dev/null; then
  echo "Custom core.hooksPath already configured. No hooks changed." >&2
  exit 1
fi
hook=$(git rev-parse --git-path hooks/pre-push)
mkdir -p "$(dirname "$hook")"
if [[ -L "$hook" || -L "$hook.sha256" ]]; then
  echo "Refusing to overwrite a symlink." >&2
  exit 1
fi
if [[ -e "$hook" ]] && ! grep -Fxq '# Installed as a standalone copy. Never delegate to a working-tree hook.' "$hook" &&
   ! grep -Fxq 'exec bash "$(git rev-parse --show-toplevel)/scripts/pre-push" "$@"' "$hook"; then
  echo "Existing custom hook left unchanged." >&2
  exit 1
fi
tmp=$(mktemp -d "$(dirname "$hook")/install.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
install -m 755 scripts/pre-push "$tmp/pre-push"
"$tmp/pre-push" --manifest > "$tmp/pre-push.sha256"
mv "$tmp/pre-push" "$hook"
mv "$tmp/pre-push.sha256" "$hook.sha256"
echo "Installed Marsul checks for the reviewed files in this checkout."
