#!/usr/bin/env bash
set -euo pipefail

cmd_build_agency() {
  local dest_dir="${1:-./dist/agency-v1}"
  local default_theme="${2:-emerald-studio}"
  local ws_dir="${3:-}"
  local cleanup_ws="no"

  case "$default_theme" in
    core|emerald-studio|mono-ink) ;;
    *)
      echo "Unsupported theme: $default_theme" >&2
      exit 1
      ;;
  esac

  if [[ -z "$ws_dir" ]]; then
    ws_dir="$(mktemp -d)"
    cleanup_ws="yes"
    if [[ -d "${ROOT_DIR}/xyz-bootstrap/node_modules" ]]; then
      ln -s "${ROOT_DIR}/xyz-bootstrap/node_modules" "${ws_dir}/node_modules"
    fi
    cmd_init "$ws_dir" >/dev/null
  fi

  rm -rf "$dest_dir"
  mkdir -p "${dest_dir}/assets"

  cp "${ws_dir}/dist/release/current/main.css" "${dest_dir}/assets/core.css"
  cp "${ws_dir}/dist/release/current/themes/emerald-studio.css" "${dest_dir}/assets/emerald-studio.css"
  cp "${ws_dir}/dist/release/current/themes/mono-ink.css" "${dest_dir}/assets/mono-ink.css"
  cp "${ws_dir}/presets/${default_theme}.json" "${dest_dir}/theme.preset.json"

  sed -e "s/{{DEFAULT_THEME}}/${default_theme}/g" \
      -e "s/{{RELEASE_VERSION}}/v2.0/g" \
      "${ROOT_DIR}/templates/agency/index.html" > "${dest_dir}/index.html"

  if [[ "$cleanup_ws" == "yes" ]]; then
    rm -rf "$ws_dir"
  fi

  echo "Built agency site at: ${dest_dir} (theme: ${default_theme})"
}
