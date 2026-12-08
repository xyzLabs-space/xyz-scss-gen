#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "🔍 1/4 Checking Bash syntax (bin/, lib/, xyz-scss-gen.sh)..."
bash -n "${ROOT_DIR}/bin/xyz-scss"
bash -n "${ROOT_DIR}/xyz-scss-gen.sh"
for f in "${ROOT_DIR}"/lib/*.sh; do
  bash -n "$f"
done
echo "✅ Bash syntax clean."

echo "🔍 2/4 Checking Node ESM syntax (lib/, templates/studio/, tests/)..."
node --check "${ROOT_DIR}/lib/presets.mjs"
node --check "${ROOT_DIR}/lib/static-state.mjs"
node --check "${ROOT_DIR}/templates/studio/static-export.js"
node --check "${ROOT_DIR}/templates/studio/studio-server.mjs"
node --check "${ROOT_DIR}/tests/test-framework.mjs"
echo "✅ Node syntax clean."

echo "🔍 3/4 Running end-to-end sandboxed init + test..."
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# Reuse local node_modules if present to keep verification fast
if [[ -d "${ROOT_DIR}/xyz-bootstrap/node_modules" ]]; then
  ln -s "${ROOT_DIR}/xyz-bootstrap/node_modules" "${TMP_DIR}/node_modules"
fi

bash "${ROOT_DIR}/bin/xyz-scss" init "$TMP_DIR" >/dev/null
bash "${ROOT_DIR}/xyz-scss-gen.sh" test "$TMP_DIR"
bash "${ROOT_DIR}/bin/xyz-scss" export-kit emerald-studio "$TMP_DIR" "${TMP_DIR}/kit-out"
test -f "${TMP_DIR}/kit-out/index.html" && test -f "${TMP_DIR}/kit-out/assets/main.css" && test -f "${TMP_DIR}/kit-out/theme.preset.json"
echo "✅ export-kit verified (index.html + assets/main.css + theme.preset.json)."
bash "${ROOT_DIR}/bin/xyz-scss" build-site "${TMP_DIR}/site-out" "$TMP_DIR"
test -f "${TMP_DIR}/site-out/index.html" && test -f "${TMP_DIR}/site-out/state.json" && test -f "${TMP_DIR}/site-out/static-export.js" && test -f "${TMP_DIR}/site-out/dist/release/current/main.css"
echo "✅ build-site verified (static index.html + state.json + static-export.js + CSS)."

echo "🔍 4/4 Linting source templates/scss/ directly..."
(cd "$TMP_DIR" && npx stylelint "${ROOT_DIR}/templates/scss/**/*.scss" --config "${ROOT_DIR}/templates/config/.stylelintrc.json")
echo "✅ Source templates/scss/ lint clean."

echo ""
echo "🎉 v2.0 REPOSITORY VERIFICATION PASSED!"
