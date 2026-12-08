#!/usr/bin/env bash
# Single Responsibility: Build a self-contained static site for GitHub Pages / Vercel.

cmd_build_site() {
  local out_dir="${1:-./site}"
  local ws_dir="${2:-}"
  local cleanup_ws="no"

  if [[ -z "$ws_dir" ]]; then
    ws_dir="$(mktemp -d)"
    cleanup_ws="yes"
    if [[ -d "${ROOT_DIR}/xyz-bootstrap/node_modules" ]]; then
      ln -s "${ROOT_DIR}/xyz-bootstrap/node_modules" "${ws_dir}/node_modules"
    fi
    cmd_init "$ws_dir" >/dev/null
  fi

  rm -rf "$out_dir"
  mkdir -p "${out_dir}/dist/release/current" "${out_dir}/presets"

  cp -RL "${ws_dir}/dist/release/current/." "${out_dir}/dist/release/current/"
  cp -R "${ws_dir}/presets/." "${out_dir}/presets/"
  cp "${ws_dir}/index.html" "${out_dir}/index.html"
  cp "${ws_dir}/static-export.js" "${out_dir}/static-export.js"

  if [[ -f "${ROOT_DIR}/examples/xyz-agency/index.html" ]]; then
    mkdir -p "${out_dir}/examples/xyz-agency/assets"
    cp "${ROOT_DIR}/examples/xyz-agency/index.html" "${out_dir}/examples/xyz-agency/index.html"
    cp "${out_dir}/dist/release/current/main.css" "${out_dir}/examples/xyz-agency/assets/core.css"
    cp "${out_dir}/dist/release/current/themes/emerald-studio.css" "${out_dir}/examples/xyz-agency/assets/emerald-studio.css"
    cp "${out_dir}/dist/release/current/themes/mono-ink.css" "${out_dir}/examples/xyz-agency/assets/mono-ink.css"
  fi

  node "${ROOT_DIR}/lib/static-state.mjs" "$ws_dir" "$out_dir"
  touch "${out_dir}/.nojekyll"

  if [[ "$cleanup_ws" == "yes" ]]; then
    rm -rf "$ws_dir"
  fi

  echo "🌐 Static Theme Studio built at: ${out_dir}"
}
