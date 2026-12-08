#!/usr/bin/env bash
# Single Responsibility: Manifest management and deterministic scss/main.scss rendering.

ensure_manifest_entry() {
  local manifest_file="$1"
  local entry="$2"
  if [[ ! -f "$manifest_file" ]] || ! grep -qx "$entry" "$manifest_file"; then
    printf '%s\n' "$entry" >> "$manifest_file"
  fi
}

render_main_scss() {
  local manifest_file="$1"
  cat << 'SCSS'
// AUTO-GENERATED from components.manifest.
// 01-settings & 02-tools are output-free and loaded locally via @use.

@use '03-generic/reboot';
@use '04-elements/root';
@use '04-elements/typography';
@use '05-objects/containers';
@use '05-objects/grid';
SCSS

  while IFS= read -r comp; do
    [[ -z "$comp" || "$comp" =~ ^# ]] && continue
    printf "@use '06-components/%s';\n" "$comp"
  done < "$manifest_file"

  cat << 'SCSS'
@use '07-utilities/utilities';
SCSS
}
