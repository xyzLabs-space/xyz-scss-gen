#!/usr/bin/env bash
# Single Responsibility: Export a standalone, zero-dependency starter kit for any compiled theme.

cmd_export_kit() {
  local theme="${1:-core}"
  local workspace_dir="${2:-./xyz-bootstrap}"
  local dest_dir="${3:-${workspace_dir}/dist/exports/${theme}-kit}"

  local release_dir="${workspace_dir}/dist/release/current"
  [[ -d "$release_dir" ]] || {
    echo "❌ No compiled release found at ${release_dir}. Run 'init' or 'build' first." >&2
    exit 1
  }

  local src_css
  if [[ "$theme" == "core" ]]; then
    src_css="${release_dir}/main.css"
  else
    validate_slug "theme name" "$theme"
    src_css="${release_dir}/themes/${theme}.css"
  fi

  [[ -f "$src_css" ]] || {
    echo "❌ Compiled stylesheet not found for theme '${theme}': ${src_css}" >&2
    exit 1
  }

  mkdir -p "${dest_dir}/assets"
  cp "$src_css" "${dest_dir}/assets/main.css"

  if [[ -f "${workspace_dir}/presets/${theme}.json" ]]; then
    cp "${workspace_dir}/presets/${theme}.json" "${dest_dir}/theme.preset.json"
  fi

  # Render starter index.html with theme name injected
  node - "${ROOT_DIR}/templates/kit/index.html" "${dest_dir}/index.html" "$theme" << 'NODE'
const fs = require('node:fs');
const [src, dest, theme] = process.argv.slice(2);
const html = fs.readFileSync(src, 'utf8').replaceAll('{{THEME_NAME}}', theme);
fs.writeFileSync(dest, html);
NODE

  local size_kb
  size_kb="$(node -e "const fs=require('node:fs'); console.log((fs.statSync(process.argv[1]).size / 1024).toFixed(2));" "${dest_dir}/assets/main.css")"

  echo "📦 Exported '${theme}' starter kit to: ${dest_dir}"
  echo "   ├── index.html"
  echo "   ├── assets/main.css (${size_kb} KB minified)"
  echo "   └── theme.preset.json"
}
