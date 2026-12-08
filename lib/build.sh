#!/usr/bin/env bash
# Single Responsibility: Compilation, dist/release/<current, old> rotation, rollback, serve, and test.

cmd_build() {
  local dir="${1:-./xyz-bootstrap}"
  local stage_dir
  stage_dir="$(mktemp -d)"

  local sass_args=(
    "scss/main.scss:${stage_dir}/main.css"
    "scss/styleguide.scss:${stage_dir}/styleguide.css"
  )

  if [[ -f "${dir}/themes.manifest" ]]; then
    while IFS= read -r theme; do
      [[ -z "$theme" || "$theme" =~ ^# ]] && continue
      mkdir -p "${stage_dir}/themes"
      sass_args+=("scss/themes/${theme}.scss:${stage_dir}/themes/${theme}.css")
    done < "${dir}/themes.manifest"
  fi

  (cd "${dir}" && npx sass "${sass_args[@]}" --style=compressed --source-map)

  local rel_hash
  rel_hash="$(node -e "
    const c = require('node:crypto'), f = require('node:fs');
    process.stdout.write(c.createHash('sha256').update(f.readFileSync(process.argv[1])).digest('hex').slice(0, 8));
  " "${stage_dir}/main.css")"

  local rel_id
  rel_id="$(date +%Y%m%d-%H%M%S)-${rel_hash}"

  local rel_dir="${dir}/dist/release/builds/${rel_id}"
  mkdir -p "$rel_dir"
  cp -R "${stage_dir}"/. "$rel_dir/"
  rm -rf "$stage_dir"

  local cur="${dir}/dist/release/current"
  local old="${dir}/dist/release/old"
  if [[ -L "$cur" ]]; then
    ln -sfn "$(readlink "$cur")" "$old"
  fi
  ln -sfn "builds/${rel_id}" "$cur"
  echo "📦 Published release: dist/release/current -> builds/${rel_id}"
}

cmd_rollback() {
  local dir="${1:-./xyz-bootstrap}"
  local cur="${dir}/dist/release/current"
  local old="${dir}/dist/release/old"
  [[ -L "$old" ]] || { echo "❌ No dist/release/old pointer found." >&2; exit 1; }

  local prev_t cur_t
  prev_t="$(readlink "$old")"
  cur_t="$(readlink "$cur")"
  ln -sfn "$prev_t" "$cur"
  ln -sfn "$cur_t" "$old"
  echo "⏪ Rolled back dist/release/current -> ${prev_t}"
}

cmd_serve() {
  local dir="${1:-./xyz-bootstrap}"
  local port="${2:-8080}"
  (cd "${dir}" && PORT="$port" XYZ_GENERATOR_SCRIPT="${CLI_ENTRYPOINT}" node scripts/studio-server.mjs)
}

cmd_test() {
  local dir="${1:-./xyz-bootstrap}"
  (cd "${dir}" && XYZ_GENERATOR_SCRIPT="${CLI_ENTRYPOINT}" node scripts/test-framework.mjs)
}
