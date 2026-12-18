#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if git config --get core.hooksPath >/dev/null; then
  echo "Custom core.hooksPath already configured. Add scripts/pre-push to your existing hooks." >&2
  exit 1
fi
hook=$(git rev-parse --git-path hooks/pre-push)
mkdir -p "$(dirname "$hook")"
if [[ -e "$hook" || -L "$hook" ]]; then
  echo "Existing $hook left unchanged."
  exit 0
fi
cat > "$hook" <<'HOOK'
#!/bin/bash
set -eu
exec bash "$(git rev-parse --show-toplevel)/scripts/pre-push" "$@"
HOOK
chmod +x "$hook"
echo "Enabled Marsul pre-push checks."
