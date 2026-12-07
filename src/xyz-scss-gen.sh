#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# XYZ Labs Classless SCSS Framework Generator & BSFD Compliance Runner
# Philosophy: Write clean semantic HTML, get a polished responsive UI + Dark Mode.
#
# Commands:
#   ./xyz-scss-gen.sh init [target_dir] [--dry-run]
#   ./xyz-scss-gen.sh add-component <name> [target_dir] [--dry-run]
#   ./xyz-scss-gen.sh add-theme <name> [target_dir] [--primary=#hex] [--accent-bg=#hex] [--radius=5px] [--dry-run]
#   ./xyz-scss-gen.sh build [target_dir] [--dry-run]
#   ./xyz-scss-gen.sh test [target_dir]
#   ./xyz-scss-gen.sh fetch-upstream [target_dir] [--dry-run]
# ==============================================================================

SCRIPT_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"

# --- LAW 2: Explicit Finite State Machine (No loose booleans) -----------------
PIPELINE_STATE="IDLE"
STAGE_DIR=""

transition_state() {
  local next_state="$1"
  echo "🚦 [STATE] ${PIPELINE_STATE} -> ${next_state}"
  PIPELINE_STATE="$next_state"
}

# --- FAILURE & RECOVERY (BSFD-F): EXIT trap cleans staging & reverts ----------
on_exit() {
  local exit_code=$?
  if [[ -n "${STAGE_DIR}" && -d "${STAGE_DIR}" ]]; then
    rm -rf "${STAGE_DIR}"
  fi
  if [[ $exit_code -ne 0 && "${PIPELINE_STATE}" != "IDLE" && "${PIPELINE_STATE}" != "COMMITTED" ]]; then
    transition_state "ROLLED_BACK"
    echo "🚨 Pipeline aborted cleanly (exit ${exit_code}). No partial state committed." >&2
  fi
}
trap on_exit EXIT

# --- LAW 4: Atomic & Idempotent File / Symlink Primitives ---------------------
atomic_write() {
  local dest="$1"
  local content="$2"
  local dir
  dir="$(dirname "$dest")"
  mkdir -p "$dir"

  local tmp="${dest}.tmp.$$"
  printf '%s\n' "$content" > "$tmp"

  if [[ -f "$dest" ]] && cmp -s "$tmp" "$dest"; then
    rm -f "$tmp"
    return 0
  fi

  mv -f "$tmp" "$dest"
}

atomic_swap_symlink() {
  local target_rel="$1"
  local link_path="$2"
  local prev_link="${link_path%/*}/prev"

  if [[ -L "$link_path" ]]; then
    local old_target
    old_target="$(readlink "$link_path")"
    if [[ "$old_target" != "$target_rel" ]]; then
      ln -sfn "$old_target" "$prev_link"
    fi
  fi

  local tmp_link="${link_path}.tmp.$$"
  ln -s "$target_rel" "$tmp_link"
  if mv -Tf "$tmp_link" "$link_path" 2>/dev/null; then
    return 0
  else
    rm -f "$tmp_link"
    ln -sfn "$target_rel" "$link_path"
  fi
}

# --- LAW 3: Pure Boundary Validation (Before any disk mutation) ---------------
require_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "❌ Boundary Check Failed: required command '$1' not found." >&2
    exit 1
  }
}

validate_slug() {
  local label="$1"
  local name="$2"
  if [[ ! "$name" =~ ^[a-z][a-z0-9-]{1,30}$ ]]; then
    echo "❌ Boundary Check Failed: ${label} '${name}' must match ^[a-z][a-z0-9-]{1,30}$." >&2
    exit 1
  fi
}

validate_theme_name() {
  local name="$1"
  validate_slug "theme name" "$name"
  if [[ "$name" == "main" || "$name" == "styleguide" ]]; then
    echo "❌ Boundary Check Failed: theme name '${name}' is reserved." >&2
    exit 1
  fi
}

validate_hex_color() {
  local label="$1"
  local value="$2"
  if [[ ! "$value" =~ ^#[0-9a-fA-F]{6}$ ]]; then
    echo "❌ Boundary Check Failed: ${label} '${value}' must be a 6-digit hex color (e.g. #0f766e)." >&2
    exit 1
  fi
}

validate_radius() {
  local value="$1"
  if [[ ! "$value" =~ ^[0-9]+(\.[0-9]+)?(rem|px|em)$ ]]; then
    echo "❌ Boundary Check Failed: radius '${value}' must use rem, px, or em (e.g. 5px or 0.5rem)." >&2
    exit 1
  fi
}

validate_target_path() {
  local dir="$1"
  if [[ -z "$dir" || "$dir" == "/" ]]; then
    echo "❌ Boundary Check Failed: unsafe target directory '${dir}'." >&2
    exit 1
  fi
}

# --- LAW 1: Single Source of Truth Renderer for scss/main.scss ----------------
render_main_scss() {
  local manifest_file="$1"
  cat << 'EOF'
// AUTO-GENERATED from components.manifest (Law 1: Single Source of Truth).
// 01-settings & 02-tools are output-free and loaded locally via @use.

// 03 - Generic
@use '03-generic/box-sizing';

// 04 - Elements (Classless Semantic Defaults + Auto Dark Mode)
@use '04-elements/root';
@use '04-elements/layout';
@use '04-elements/typography';
@use '04-elements/interactive';

// 06 - Optional Components (Manifest-Driven)
EOF

  while IFS= read -r comp; do
    [[ -z "$comp" || "$comp" =~ ^# ]] && continue
    printf "@use '06-components/%s';\n" "$comp"
  done < "$manifest_file"

  cat << 'EOF'

// 07 - Utilities
@use '07-utilities/accessibility';
EOF
}

# ==============================================================================
# COMMAND: init [target_dir] [--dry-run]
# ==============================================================================
cmd_init() {
  local target_dir="${1:-./xyz-classless}"
  local dry_run="${2:-no}"

  transition_state "VALIDATING"
  require_cmd node
  require_cmd npm
  validate_target_path "$target_dir"

  if [[ "$dry_run" == "yes" ]]; then
    echo "🧼 [DRY-RUN] Pure decision checks passed."
    echo "   Would scaffold Classless SCSS framework at: ${target_dir}"
    echo "   Would initialize light/dark token maps, semantic HTML defaults, theme engine, and 6-gate BSFD test suite."
    PIPELINE_STATE="IDLE"
    exit 0
  fi

  transition_state "STAGING"
  mkdir -p "${target_dir}"/{scss/{01-settings,02-tools,03-generic,04-elements,06-components,07-utilities,themes},dist/releases,scripts}

  # 1. Single Source of Truth Manifests
  if [[ ! -f "${target_dir}/components.manifest" ]]; then
    atomic_write "${target_dir}/components.manifest" "$(cat << 'EOF'
# Single Source of Truth for Optional Layer 06 Components
notice
EOF
)"
  fi

  if [[ ! -f "${target_dir}/themes.manifest" ]]; then
    atomic_write "${target_dir}/themes.manifest" "$(cat << 'EOF'
# Single Source of Truth for Client Brand Themes (one theme name per line)
EOF
)"
  fi

  # 2. Layer 01: Settings (Output-Free Light & Dark Maps with !default Overrides)
  atomic_write "${target_dir}/scss/01-settings/_colors.scss" "$(cat << 'EOF'
@use 'sass:map';

/// Default Light Mode palette (Law 1: Single Source of Truth).
/// @type Map
$_default-light-colors: (
  'bg': #ffffff,
  'accent-bg': #f5f7ff,
  'text': #212121,
  'text-light': #585858,
  'border': #898ea4,
  'accent': #0d47a1,
  'accent-hover': #1266e2,
  'accent-text': #ffffff,
  'code': #d81b60,
  'preformatted': #444444,
  'marked': #ffdd33,
  'disabled': #efefef,
);

/// Default Dark Mode palette (auto-applied via prefers-color-scheme: dark).
/// @type Map
$_default-dark-colors: (
  'bg': #212121,
  'accent-bg': #2b2b2b,
  'text': #dcdcdc,
  'text-light': #ababab,
  'border': #666666,
  'accent': #ffb300,
  'accent-hover': #ffe099,
  'accent-text': #212121,
  'code': #f06292,
  'preformatted': #cccccc,
  'marked': #ffdd33,
  'disabled': #111111,
);

/// Partial light color overrides for client themes.
/// @type Map
$light-overrides: () !default;

/// Partial dark color overrides for client themes.
/// @type Map
$dark-overrides: () !default;

/// Resolved light palette.
/// @type Map
$light-colors: map.merge($_default-light-colors, $light-overrides) !default;

/// Resolved dark palette.
/// @type Map
$dark-colors: map.merge($_default-dark-colors, $dark-overrides) !default;
EOF
)"

  atomic_write "${target_dir}/scss/01-settings/_typography.scss" "$(cat << 'EOF'
/// Clean system font stacks (zero webfont network latency).
/// @type Map
$font-families: (
  'sans': (-apple-system, BlinkMacSystemFont, 'Avenir Next', 'Avenir', 'Nimbus Sans L', 'Roboto', 'Noto Sans', 'Segoe UI', 'Arial', 'Helvetica', 'Helvetica Neue', sans-serif),
  'mono': ('Consolas', 'Menlo', 'Monaco', 'Andale Mono', 'Ubuntu Mono', monospace),
) !default;

/// Modular heading scale.
/// @type Map
$type-scale: (
  'h1': 3rem,
  'h2': 2.6rem,
  'h3': 2rem,
  'h4': 1.44rem,
  'h5': 1.15rem,
  'h6': 0.96rem,
  'base': 1.15rem,
  'sm': 0.9rem,
) !default;
EOF
)"

  atomic_write "${target_dir}/scss/01-settings/_layout.scss" "$(cat << 'EOF'
@use 'sass:map';

/// Default classless geometry tokens.
/// @type Map
$_default-layout: (
  'content-width': 45rem,
  'border-radius': 5px,
  'mobile-bp': 720px,
);

/// Partial layout overrides for client themes.
/// @type Map
$layout-overrides: () !default;

/// Resolved layout map.
/// @type Map
$layout: map.merge($_default-layout, $layout-overrides) !default;
EOF
)"

  atomic_write "${target_dir}/scss/01-settings/_index.scss" "$(cat << 'EOF'
@forward 'colors';
@forward 'typography';
@forward 'layout';
EOF
)"

  # 3. Layer 02: Tools (Output-Free Functions, Mixins, & Fail-Loud Validation)
  atomic_write "${target_dir}/scss/02-tools/_validation.scss" "$(cat << 'EOF'
@use 'sass:map';

/// Internal boundary check (Law 3): fail loudly via @error on unknown keys.
@function assert-map-key($map, $key, $map-name) {
  @if not map.has-key($map, $key) {
    @error 'XYZ Labs SCSS Boundary Error: Key "#{$key}" not found in $#{$map-name}. Valid keys: #{map.keys($map)}';
  }

  @return map.get($map, $key);
}
EOF
)"

  atomic_write "${target_dir}/scss/02-tools/_functions.scss" "$(cat << 'EOF'
@use '../01-settings' as s;
@use 'validation' as v;

@function light-color($key) {
  @return v.assert-map-key(s.$light-colors, $key, 'light-colors');
}

@function dark-color($key) {
  @return v.assert-map-key(s.$dark-colors, $key, 'dark-colors');
}

@function layout($key) {
  @return v.assert-map-key(s.$layout, $key, 'layout');
}

@function type-size($key) {
  @return v.assert-map-key(s.$type-scale, $key, 'type-scale');
}
EOF
)"

  atomic_write "${target_dir}/scss/02-tools/_mixins.scss" "$(cat << 'EOF'
@use '../01-settings' as s;
@use 'validation' as v;

/// Mobile max-width helper matching classless single-column collapse.
@mixin mobile {
  $bp: v.assert-map-key(s.$layout, 'mobile-bp', 'layout');

  @media only screen and (max-width: #{$bp}) {
    @content;
  }
}

/// Accessible focus ring.
@mixin focus-ring {
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
}

/// Visually hidden for screen readers.
@mixin visually-hidden {
  position: absolute;
  width: 1px;
  height: 1px;
  padding: 0;
  margin: -1px;
  overflow: hidden;
  clip: rect(0, 0, 0, 0);
  white-space: nowrap;
  border: 0;
}
EOF
)"

  atomic_write "${target_dir}/scss/02-tools/_index.scss" "$(cat << 'EOF'
@forward 'functions';
@forward 'mixins';
EOF
)"

  # 4. Layer 03: Generic
  atomic_write "${target_dir}/scss/03-generic/_box-sizing.scss" "$(cat << 'EOF'
*,
*::before,
*::after {
  box-sizing: border-box;
}

textarea,
select,
input,
progress {
  appearance: none;
}

html {
  font-family: var(--sans-font);
  scroll-behavior: smooth;
}
EOF
)"

  # 5. Layer 04: Elements (Classless Semantic Defaults + Auto Dark Mode)
  atomic_write "${target_dir}/scss/04-elements/_root.scss" "$(cat << 'EOF'
@use 'sass:map';
@use '../01-settings' as s;

/// One-way bridge from Sass maps (Law 1 owner) to CSS custom properties.
:root {
  --sans-font: #{map.get(s.$font-families, 'sans')};
  --mono-font: #{map.get(s.$font-families, 'mono')};
  --standard-border-radius: #{map.get(s.$layout, 'border-radius')};
  --content-width: #{map.get(s.$layout, 'content-width')};

  @each $name, $value in s.$light-colors {
    --#{$name}: #{$value};
  }
}

/// Automatic Dark Mode via OS preference.
@media (prefers-color-scheme: dark) {
  :root {
    color-scheme: dark;

    @each $name, $value in s.$dark-colors {
      --#{$name}: #{$value};
    }
  }

  img,
  video {
    opacity: 0.85;
  }
}

/// Explicit theme override hook (Law 2: data-color-scheme="light|dark").
:root[data-color-scheme='light'] {
  color-scheme: light;

  @each $name, $value in s.$light-colors {
    --#{$name}: #{$value};
  }
}

:root[data-color-scheme='dark'] {
  color-scheme: dark;

  @each $name, $value in s.$dark-colors {
    --#{$name}: #{$value};
  }
}
EOF
)"

  atomic_write "${target_dir}/scss/04-elements/_layout.scss" "$(cat << 'EOF'
@use '../02-tools' as t;

/// Centered 3-column CSS Grid: full-bleed header/footer, 45rem reading column.
body {
  color: var(--text);
  background-color: var(--bg);
  font-size: t.type-size('base');
  line-height: 1.5;
  display: grid;
  grid-template-columns: 1fr min(var(--content-width), 90%) 1fr;
  margin: 0;
}

body > * {
  grid-column: 2;
}

body > header {
  background-color: var(--accent-bg);
  border-bottom: 1px solid var(--border);
  text-align: center;
  padding: 0 0.5rem 2rem;
  grid-column: 1 / -1;
}

body > header > :only-child {
  margin-block-start: 2rem;
}

body > header h1 {
  max-width: 1200px;
  margin: 1rem auto;
}

body > header p {
  max-width: 40rem;
  margin: 1rem auto;
}

main {
  padding-top: 1.5rem;
}

body > footer {
  margin-top: 4rem;
  padding: 2rem 1rem 1.5rem;
  color: var(--text-light);
  font-size: t.type-size('sm');
  text-align: center;
  border-top: 1px solid var(--border);
}

header > nav {
  font-size: 1rem;
  line-height: 2;
  padding: 1rem 0 0;
}

header nav ul,
header nav ol {
  align-content: space-around;
  align-items: center;
  display: flex;
  flex-direction: row;
  flex-wrap: wrap;
  justify-content: center;
  list-style-type: none;
  margin: 0;
  padding: 0;
}

header nav li {
  display: inline-block;
}

header nav a,
header nav a:visited {
  margin: 0 0.5rem 1rem;
  border: 1px solid var(--border);
  border-radius: var(--standard-border-radius);
  color: var(--text);
  display: inline-block;
  padding: 0.1rem 1rem;
  text-decoration: none;

  &:hover,
  &[aria-current='page'] {
    border-color: var(--accent);
    color: var(--accent);
    cursor: pointer;
  }
}

article,
fieldset,
dialog {
  border: 1px solid var(--border);
  padding: 1rem;
  border-radius: var(--standard-border-radius);
  margin-bottom: 1rem;
}

article h2:first-child,
section h2:first-child,
article h3:first-child,
section h3:first-child {
  margin-top: 1rem;
}

section {
  border-top: 1px solid var(--border);
  border-bottom: 1px solid var(--border);
  padding: 2rem 1rem;
  margin: 3rem 0;
}

section + section,
section:first-child {
  border-top: 0;
  padding-top: 0;
}

section + section {
  margin-top: 0;
}

section:last-child {
  border-bottom: 0;
  padding-bottom: 0;
}

aside {
  font-size: 1rem;
  width: 30%;
  padding: 0 15px;
  margin-inline-start: 15px;
  float: right;
  background-color: var(--accent-bg);
  border: 1px solid var(--border);
  border-radius: var(--standard-border-radius);
}

@include t.mobile {
  header > nav a {
    border: none;
    padding: 0;
    text-decoration: underline;
    line-height: 1;
  }

  aside {
    width: 100%;
    float: none;
    margin-inline-start: 0;
  }
}
EOF
)"

  atomic_write "${target_dir}/scss/04-elements/_typography.scss" "$(cat << 'EOF'
@use '../02-tools' as t;

h1 {
  font-size: t.type-size('h1');
}

h2 {
  font-size: t.type-size('h2');
  margin-top: 3rem;
}

h3 {
  font-size: t.type-size('h3');
  margin-top: 3rem;
}

h4 {
  font-size: t.type-size('h4');
}

h5 {
  font-size: t.type-size('h5');
}

h6 {
  font-size: t.type-size('h6');
}

p {
  margin: 1.5rem 0;
}

p,
h1,
h2,
h3,
h4,
h5,
h6 {
  overflow-wrap: break-word;
}

h1,
h2,
h3 {
  line-height: 1.1;
}

a,
a:visited {
  color: var(--accent);

  @include t.focus-ring;

  &:hover {
    text-decoration: none;
  }
}

abbr[title] {
  cursor: help;
  text-decoration-line: underline;
  text-decoration-style: dotted;
}

blockquote {
  margin-inline-start: 2rem;
  margin-inline-end: 0;
  margin-block: 2rem;
  padding: 0.4rem 0.8rem;
  border-inline-start: 0.35rem solid var(--accent);
  color: var(--text-light);
  font-style: italic;
}

cite {
  font-size: t.type-size('sm');
  color: var(--text-light);
  font-style: normal;
}

dt {
  color: var(--text-light);
}

mark {
  padding: 2px 5px;
  border-radius: var(--standard-border-radius);
  background-color: var(--marked);
  color: #000000;
}

hr {
  border: none;
  height: 1px;
  background: var(--border);
  margin: 1rem auto;
}

code,
pre,
pre span,
kbd,
samp {
  font-family: var(--mono-font);
  color: var(--code);
}

kbd {
  color: var(--preformatted);
  border: 1px solid var(--preformatted);
  border-bottom: 3px solid var(--preformatted);
  border-radius: var(--standard-border-radius);
  padding: 0.1rem 0.4rem;
}

pre {
  padding: 1rem 1.4rem;
  max-width: 100%;
  overflow: auto;
  color: var(--preformatted);
  background-color: var(--accent-bg);
  border: 1px solid var(--border);
  border-radius: var(--standard-border-radius);
}

pre code {
  color: var(--preformatted);
  background: none;
  margin: 0;
  padding: 0;
}

@include t.mobile {
  h1 {
    font-size: 2.5rem;
  }

  h2 {
    font-size: 2.1rem;
  }

  h3 {
    font-size: 1.75rem;
  }

  h4 {
    font-size: 1.25rem;
  }
}
EOF
)"

  atomic_write "${target_dir}/scss/04-elements/_interactive.scss" "$(cat << 'EOF'
@use '../02-tools' as t;

/// Classless buttons, forms, details, tables, figures, and media.
button,
.button,
a.button,
input[type='submit'],
input[type='reset'],
input[type='button'] {
  border: 1px solid var(--accent);
  background-color: var(--accent);
  color: var(--accent-text);
  padding: 0.5rem 0.9rem;
  text-decoration: none;
  line-height: normal;
  border-radius: var(--standard-border-radius);
  font-size: inherit;
  font-family: inherit;
  display: inline-block;

  @include t.focus-ring;

  &:hover:not(:disabled, [aria-disabled='true']) {
    background-color: var(--accent-hover);
    border-color: var(--accent-hover);
    cursor: pointer;
  }
}

button:disabled,
.button[aria-disabled='true'],
input:disabled,
textarea:disabled,
select:disabled {
  cursor: not-allowed;
  background-color: var(--disabled);
  border-color: var(--disabled);
  color: var(--text-light);
}

input[type='file'] {
  border: 0;
}

textarea,
select,
input:not([type='submit'], [type='reset'], [type='button']) {
  font-size: inherit;
  font-family: inherit;
  padding: 0.5rem;
  margin-bottom: 0.5rem;
  color: var(--text);
  background-color: var(--bg);
  border: 1px solid var(--border);
  border-radius: var(--standard-border-radius);
  box-shadow: none;
  max-width: 100%;
  display: inline-block;

  @include t.focus-ring;
}

label {
  display: block;
}

textarea:not([cols]) {
  width: 100%;
}

select:not([multiple]) {
  background-image:
    linear-gradient(45deg, transparent 49%, var(--text) 51%),
    linear-gradient(135deg, var(--text) 51%, transparent 49%);
  background-position: calc(100% - 15px), calc(100% - 10px);
  background-size: 5px 5px, 5px 5px;
  background-repeat: no-repeat;
  padding-inline-end: 25px;
}

input[type='checkbox'],
input[type='radio'] {
  vertical-align: middle;
  position: relative;
  width: min-content;
}

input[type='checkbox'] + label,
input[type='radio'] + label {
  display: inline-block;
}

input[type='radio'] {
  border-radius: 100%;
}

input[type='checkbox']:checked,
input[type='radio']:checked {
  background-color: var(--accent);
  border-color: var(--accent);
}

input[type='checkbox']:checked::after {
  content: ' ';
  width: 0.18em;
  height: 0.32em;
  border-radius: 0;
  position: absolute;
  top: 0.05em;
  left: 0.17em;
  background-color: transparent;
  border-right: solid var(--bg) 0.08em;
  border-bottom: solid var(--bg) 0.08em;
  font-size: 1.8em;
  transform: rotate(45deg);
}

input[type='radio']:checked::after {
  content: ' ';
  width: 0.25em;
  height: 0.25em;
  border-radius: 100%;
  position: absolute;
  top: 0.125em;
  background-color: var(--bg);
  left: 0.125em;
  font-size: 32px;
}

input[type='range'] {
  vertical-align: middle;
  padding: 0;
  border: 0;
}

input[type='color'] {
  height: 2.5rem;
  padding: 0.2rem;
}

details {
  padding: 0.7rem 1rem;
  background-color: var(--accent-bg);
  border: 1px solid var(--border);
  border-radius: var(--standard-border-radius);
  margin-bottom: 1rem;
}

summary {
  cursor: pointer;
  font-weight: bold;
  padding: 0.7rem 1rem;
  margin: -0.7rem -1rem;
  word-break: break-all;
}

details[open] > summary {
  margin-bottom: 0.5rem;
}

details[open] > :last-child {
  margin-bottom: 0;
}

table {
  border-collapse: collapse;
  margin: 1.5rem 0;
}

figure > table {
  width: max-content;
  margin: 0;
}

td,
th {
  border: 1px solid var(--border);
  text-align: start;
  padding: 0.5rem;
}

th {
  background-color: var(--accent-bg);
  font-weight: bold;
}

tr:nth-child(even) {
  background-color: var(--accent-bg);
}

table caption {
  font-weight: bold;
  margin-bottom: 0.5rem;
}

img,
video {
  max-width: 100%;
  height: auto;
  border-radius: var(--standard-border-radius);
}

figure {
  margin: 0;
  display: block;
  overflow-x: auto;
}

figure > img,
figure > picture > img {
  display: block;
  margin-inline: auto;
}

figcaption {
  text-align: center;
  font-size: t.type-size('sm');
  color: var(--text-light);
  margin-block: 1rem;
}

progress {
  width: 100%;
  height: 0.75rem;
  border: 1px solid var(--border);
  border-radius: var(--standard-border-radius);
  overflow: hidden;
}

dialog {
  background-color: var(--bg);
  color: var(--text);
  max-width: 40rem;
  margin: auto;
}

dialog::backdrop {
  background-color: var(--bg);
  opacity: 0.8;
}

/// Law 2: Explicit data-state feedback on forms/fields
[data-state='error'] input {
  border-color: var(--code);
}

[data-state='success'] input {
  border-color: var(--accent);
}

@include t.mobile {
  textarea,
  select,
  input:not([type='checkbox'], [type='radio']) {
    width: 100%;
  }

  dialog {
    max-width: 100%;
    margin: auto 1em;
  }
}
EOF
)"

  # 6. Layer 06: Optional Components (Manifest-Driven)
  atomic_write "${target_dir}/scss/06-components/_notice.scss" "$(cat << 'EOF'
/// Optional callout notice box (matches classless aesthetic).
.notice {
  background: var(--accent-bg);
  border: 2px solid var(--border);
  border-radius: var(--standard-border-radius);
  padding: 1.5rem;
  margin: 2rem 0;
}

.notice[data-state='active'] {
  border-color: var(--accent);
}
EOF
)"

  # 7. Layer 07: Utilities
  atomic_write "${target_dir}/scss/07-utilities/_accessibility.scss" "$(cat << 'EOF'
@use '../02-tools' as t;

.u-sr-only {
  @include t.visually-hidden;
}

.u-skip-link {
  @include t.visually-hidden;

  &:focus {
    position: fixed;
    top: 0.5rem;
    left: 0.5rem;
    width: auto;
    height: auto;
    clip: auto;
    z-index: 999;
    padding: 0.5rem 1rem;
    background-color: var(--accent);
    color: var(--accent-text);
    border-radius: var(--standard-border-radius);
  }
}
EOF
)"

  # 8. Entry Points
  atomic_write "${target_dir}/scss/main.scss" "$(render_main_scss "${target_dir}/components.manifest")"

  atomic_write "${target_dir}/scss/styleguide.scss" "$(cat << 'EOF'
.sg-toolbar {
  grid-column: 1 / -1;
  position: sticky;
  top: 0;
  z-index: 200;
  padding: 0.5rem 1rem;
  background-color: var(--text);
  color: var(--bg);
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: center;
  gap: 0.75rem;
  font-size: 0.85rem;
}

.sg-toolbar label {
  display: inline-flex;
  align-items: center;
  gap: 0.35rem;
  margin: 0;
}

.sg-toolbar input {
  margin: 0;
  padding: 0;
  width: auto;
}
EOF
)"

  # 9. Stylelint Config (Enforces Notebook Sass Standards)
  atomic_write "${target_dir}/.stylelintrc.json" "$(cat << 'EOF'
{
  "extends": ["stylelint-config-standard-scss"],
  "rules": {
    "max-nesting-depth": [2, { "ignore": ["pseudo-classes", "blockless-at-rules"] }],
    "selector-max-id": 0,
    "selector-max-compound-selectors": 3,
    "at-rule-disallowed-list": ["extend", "import"],
    "no-descending-specificity": null,
    "color-hex-length": "long",
    "media-feature-range-notation": "prefix",
    "value-keyword-case": ["lower", { "ignoreKeywords": ["BlinkMacSystemFont"] }],
    "scss/at-function-pattern": "^[a-z][a-z0-9-]*$",
    "scss/dollar-variable-pattern": "^_?[a-z][a-z0-9-]*$",
    "selector-class-pattern": "^[a-z][a-z0-9-_]*$"
  }
}
EOF
)"

  # 10. Classless HTML5 Kitchen Sink (Zero-Class Defaults + Live Theme/Dark Toggle)
  atomic_write "${target_dir}/index.html" "$(cat << 'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>XYZ Labs — Classless SCSS Kitchen Sink</title>
  <link id="theme-stylesheet" rel="stylesheet" href="dist/current/main.css" />
  <link rel="stylesheet" href="dist/current/styleguide.css" />
</head>
<body>
  <a href="#main-content" class="u-skip-link">Skip to main content</a>

  <!-- Live Token Lab (Only place using a styleguide class) -->
  <div class="sg-toolbar" role="region" aria-label="Live token tweaker">
    <strong>XYZ Classless Lab:</strong>
    <label>Accent <input type="color" value="#0d47a1" oninput="setToken('--accent', this.value)" /></label>
    <label>Surface <input type="color" value="#f5f7ff" oninput="setToken('--accent-bg', this.value)" /></label>
    <label>Radius <input type="range" min="0" max="16" step="1" value="5" oninput="setToken('--standard-border-radius', this.value + 'px')" /></label>
    <button type="button" onclick="toggleScheme()">Toggle Light/Dark</button>
    <span id="active-theme-label">Theme: <code>core</code></span>
  </div>

  <!-- Pure Classless Semantic Header & Navigation -->
  <header>
    <nav aria-label="Primary">
      <a href="#typography" aria-current="page">Typography</a>
      <a href="#layout">Layout</a>
      <a href="#tables">Tables</a>
      <a href="#forms">Forms</a>
      <a href="#interactive">Interactive</a>
    </nav>
    <h1>XYZ Labs Classless UI</h1>
    <p>Write clean, semantic HTML with zero class clutter. Automatic dark mode, centered reading measure, and client themes built in.</p>
  </header>

  <main id="main-content">

    <section id="typography">
      <h2>Typography &amp; Inline Elements</h2>
      <aside>
        <p><strong>Aside Note:</strong> Floats right on desktop and stacks cleanly at 100% width below <code>720px</code>.</p>
      </aside>
      <p>
        Plain semantic paragraphs look great immediately. Mix in <a href="#forms">links</a>,
        <strong>strong text</strong>, <em>emphasis</em>, <mark>highlighted marks</mark>,
        <abbr title="Single Source of Truth">SSOT</abbr> abbreviations, inline <code>--accent</code> tokens,
        and <kbd>Ctrl</kbd> + <kbd>K</kbd> shortcuts.
      </p>
      <h3>Heading 3</h3>
      <h4>Heading 4</h4>
      <h5>Heading 5</h5>
      <h6>Heading 6</h6>
      <blockquote>
        <p>“Simplicity is about subtracting the obvious and adding the meaningful.”</p>
        <p><cite>— XYZ Labs Design Principles</cite></p>
      </blockquote>
      <pre><code>./xyz-scss-gen.sh add-theme emerald-studio ./xyz-classless --primary=#0f766e</code></pre>
      <dl>
        <dt>Law 1</dt>
        <dd>One owner per piece of state (Single Source of Truth).</dd>
        <dt>Law 4</dt>
        <dd>Atomic &amp; idempotent builds via <code>dist/current</code> symlink swap.</dd>
      </dl>
    </section>

    <section id="layout">
      <h2>Articles, Figures &amp; Notice Box</h2>
      <article>
        <h3>Classless &lt;article&gt; Card</h3>
        <p>Drop content inside an <code>&lt;article&gt;</code> tag and it automatically receives crisp borders, padding, and radius.</p>
        <a class="button" href="#forms">Anchor .button</a>
      </article>
      <div class="notice">
        <strong>.notice Callout:</strong> One optional helper class for highlighting key messages or status updates.
      </div>
      <figure>
        <img alt="Fluid placeholder"
             src="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='720' height='160'%3E%3Crect width='100%25' height='100%25' fill='%230d47a1'/%3E%3Ctext x='50%25' y='54%25' font-family='sans-serif' font-size='20' fill='%23ffffff' text-anchor='middle'%3EResponsive &lt;figure&gt; + &lt;img&gt;%3C/text%3E%3C/svg%3E" />
        <figcaption>Centered &lt;figcaption&gt; with automatic rounded corners.</figcaption>
      </figure>
    </section>

    <section id="tables">
      <h2>Classless Tables</h2>
      <figure>
        <table>
          <caption>Automatically Striped &amp; Bordered Table</caption>
          <thead>
            <tr><th>Theme</th><th>Primary</th><th>Radius</th><th>Mode</th></tr>
          </thead>
          <tbody>
            <tr><td>Core</td><td><code>#0d47a1</code></td><td>5px</td><td>Auto Light/Dark</td></tr>
            <tr><td>Emerald Studio</td><td><code>#0f766e</code></td><td>8px</td><td>Auto Light/Dark</td></tr>
            <tr><td>Mono Ink</td><td><code>#18181b</code></td><td>2px</td><td>Auto Light/Dark</td></tr>
          </tbody>
        </table>
      </figure>
    </section>

    <section id="forms">
      <h2>Classless Forms (with Law 2 Explicit State)</h2>
      <form id="demo-form" novalidate>
        <fieldset>
          <legend>Project Inquiry</legend>
          <p id="fsm-wrap" data-state="idle">
            <label for="client-name">Client Name</label>
            <input type="text" id="client-name" placeholder="e.g. Acme Studio" />
            <small id="fsm-msg">State: <code>idle</code> (min 3 characters)</small>
          </p>
          <p>
            <label for="client-email">Email</label>
            <input type="email" id="client-email" placeholder="hello@acme.dev" />
          </p>
          <p>
            <label for="client-tier">Package</label>
            <select id="client-tier">
              <option>Starter Site</option>
              <option>Agency Brand System</option>
              <option>Custom Shopify Theme</option>
            </select>
          </p>
          <p>
            <label for="client-brief">Brief</label>
            <textarea id="client-brief" rows="3" placeholder="Tell us what you are building..."></textarea>
          </p>
          <p>
            <input type="checkbox" id="chk-1" checked />
            <label for="chk-1">Include automatic dark mode</label>
          </p>
          <p>
            <input type="radio" name="r" id="rad-1" checked />
            <label for="rad-1">Minimalist</label>
            <input type="radio" name="r" id="rad-2" />
            <label for="rad-2">Editorial</label>
          </p>
          <p>
            <button type="submit">Validate &amp; Submit</button>
            <button type="reset">Reset</button>
            <button type="button" disabled>Disabled</button>
          </p>
        </fieldset>
      </form>
    </section>

    <section id="interactive">
      <h2>Details, Progress &amp; Dialog</h2>
      <details>
        <summary>Click to expand &lt;details&gt; accordion</summary>
        <p>Zero JavaScript required. Styled purely through semantic HTML elements.</p>
      </details>
      <p>Build Progress: <progress value="80" max="100">80%</progress></p>
      <button type="button" onclick="document.getElementById('demo-dialog').showModal()">Open Native &lt;dialog&gt;</button>
      <dialog id="demo-dialog">
        <h3>Native HTML5 Dialog</h3>
        <p>Styled automatically with matching surface, border, and backdrop tokens.</p>
        <form method="dialog"><button type="submit">Close</button></form>
      </dialog>
    </section>

  </main>

  <footer>
    <p>Built with the XYZ Labs Classless SCSS Framework. Zero class bloat.</p>
  </footer>

  <script>
    const params = new URLSearchParams(window.location.search);
    const requestedTheme = params.get('theme');
    if (requestedTheme && /^[a-z][a-z0-9-]{1,30}$/.test(requestedTheme)) {
      document.getElementById('theme-stylesheet').href = 'dist/current/themes/' + requestedTheme + '.css';
      document.getElementById('active-theme-label').innerHTML = 'Theme: <code>' + requestedTheme + '</code>';
    }

    function setToken(name, value) {
      document.documentElement.style.setProperty(name, value);
    }

    function toggleScheme() {
      const root = document.documentElement;
      const current = root.getAttribute('data-color-scheme');
      const prefersDark = window.matchMedia('(prefers-color-scheme: dark)').matches;
      const next = current ? (current === 'dark' ? 'light' : 'dark') : (prefersDark ? 'light' : 'dark');
      root.setAttribute('data-color-scheme', next);
    }

    const fsmWrap = document.getElementById('fsm-wrap');
    const fsmInput = document.getElementById('client-name');
    const fsmMsg = document.getElementById('fsm-msg');
    document.getElementById('demo-form').addEventListener('submit', (e) => {
      e.preventDefault();
      if (fsmInput.value.trim().length < 3) {
        fsmWrap.setAttribute('data-state', 'error');
        fsmMsg.innerHTML = 'State: <code>error</code> — Must be at least 3 characters.';
        return;
      }
      fsmWrap.setAttribute('data-state', 'success');
      fsmMsg.innerHTML = 'State: <code>success</code> — Boundary check passed.';
    });
  </script>
</body>
</html>
EOF
)"

  # 11. Automated 6-Gate Compliance, Classless Core, Component & Theme Suite
  atomic_write "${target_dir}/scripts/test-framework.mjs" "$(cat << 'EOF'
import { execSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { cpSync, mkdirSync, mkdtempSync, readFileSync, rmSync, existsSync, symlinkSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import * as sass from 'sass';

const projectRoot = resolve(process.cwd());
const generatorScript = process.env.XYZ_GENERATOR_SCRIPT;

console.log('🛡️  Running XYZ Labs Classless SCSS 6-Gate BSFD Compliance Suite...\n');

// GATE 1: Law 1 — Settings & Tools emit 0 bytes of CSS
for (const file of ['scss/01-settings/_index.scss', 'scss/02-tools/_index.scss']) {
  const res = sass.compile(join(projectRoot, file));
  if (res.css.trim().length !== 0) {
    throw new Error(`GATE 1 FAILED (Law 1): ${file} emitted CSS output.`);
  }
}
console.log('✅ Gate 1 PASSED: 01-settings & 02-tools emit 0 bytes (pure single-source config).');

// GATE 2: Notebook Sass Standards — Stylelint
execSync('npx stylelint "scss/**/*.scss"', { cwd: projectRoot, stdio: 'inherit' });
console.log('✅ Gate 2 PASSED: Stylelint clean (no @import, no @extend, shallow selectors).');

// GATE 3: Law 3 — Fail-Loud Pure Boundary Check (@error on unknown token)
let failedLoudly = false;
try {
  sass.compileString(`@use 'scss/02-tools' as t; .x { color: t.light-color('does-not-exist'); }`, {
    loadPaths: [projectRoot],
  });
} catch (err) {
  if (String(err.message).includes('XYZ Labs SCSS Boundary Error')) {
    failedLoudly = true;
  }
}
if (!failedLoudly) {
  throw new Error('GATE 3 FAILED (Law 3): Invalid token key did not trigger @error boundary guard.');
}
console.log('✅ Gate 3 PASSED: Invalid token triggers compile-time @error before any CSS mutation.');

// GATE 4: Law 4 — Deterministic & Atomic Build + Classless Core Verification
const hashFile = (p) => createHash('sha256').update(readFileSync(p)).digest('hex');
execSync(`bash "${generatorScript}" build "${projectRoot}"`, { stdio: 'pipe' });
const cssPath = join(projectRoot, 'dist/current/main.css');
if (!existsSync(cssPath)) {
  throw new Error('GATE 4 FAILED: dist/current/main.css missing after atomic swap.');
}
const compiledMain = readFileSync(cssPath, 'utf8');
for (const expected of ['prefers-color-scheme:dark', 'grid-template-columns', 'blockquote', 'details', '.notice']) {
  if (!compiledMain.includes(expected)) {
    throw new Error(`GATE 4 FAILED: Expected classless rule "${expected}" missing from main.css.`);
  }
}
const hash1 = hashFile(cssPath);
execSync(`bash "${generatorScript}" build "${projectRoot}"`, { stdio: 'pipe' });
const hash2 = hashFile(cssPath);
if (hash1 !== hash2) {
  throw new Error(`GATE 4 FAILED (Determinism): Build hashes drifted (${hash1} vs ${hash2}).`);
}
console.log(`✅ Gate 4 PASSED: Classless core verified, atomic dist/current swap deterministic (sha256:${hash1.slice(0, 12)}).`);

// GATES 5 & 6: Isolated Sandbox Proof for Component + Client Theme Extensibility
const sandbox = mkdtempSync(join(tmpdir(), 'xyz-classless-proof-'));
try {
  cpSync(projectRoot, sandbox, {
    recursive: true,
    filter: (src) => !src.includes('node_modules') && !src.includes('/dist'),
  });
  symlinkSync(join(projectRoot, 'node_modules'), join(sandbox, 'node_modules'));
  mkdirSync(join(sandbox, 'dist/releases'), { recursive: true });

  // GATE 5: Component Extensibility ("badge")
  execSync(`bash "${generatorScript}" add-component badge "${sandbox}" --dry-run`, { stdio: 'pipe' });
  if (existsSync(join(sandbox, 'scss/06-components/_badge.scss'))) {
    throw new Error('GATE 5a FAILED (Law 3): add-component --dry-run mutated disk!');
  }

  execSync(`bash "${generatorScript}" add-component badge "${sandbox}"`, { stdio: 'pipe' });
  const mainAfterFirst = readFileSync(join(sandbox, 'scss/main.scss'), 'utf8');
  if (!mainAfterFirst.includes("@use '06-components/badge';")) {
    throw new Error('GATE 5b FAILED: badge was not registered in scss/main.scss.');
  }
  execSync('npx stylelint "scss/**/*.scss"', { cwd: sandbox, stdio: 'pipe' });
  execSync(`bash "${generatorScript}" build "${sandbox}"`, { stdio: 'pipe' });
  if (!readFileSync(join(sandbox, 'dist/current/main.css'), 'utf8').includes('.badge')) {
    throw new Error('GATE 5b FAILED: .badge missing from compiled dist/current/main.css.');
  }

  execSync(`bash "${generatorScript}" add-component badge "${sandbox}"`, { stdio: 'pipe' });
  if (readFileSync(join(sandbox, 'scss/main.scss'), 'utf8') !== mainAfterFirst) {
    throw new Error('GATE 5c FAILED (Law 4): Re-running add-component was not idempotent.');
  }
  console.log('✅ Gate 5 PASSED: Component extensibility proven — add-component "badge" all GREEN!');

  // GATE 6: Client Theme Override Extensibility ("acme")
  let badHexRejected = false;
  try {
    execSync(`bash "${generatorScript}" add-theme acme "${sandbox}" --primary=not-a-hex`, { stdio: 'pipe' });
  } catch {
    badHexRejected = true;
  }
  if (!badHexRejected) {
    throw new Error('GATE 6a FAILED (Law 3): Invalid hex color was not rejected at boundary check.');
  }

  execSync(`bash "${generatorScript}" add-theme acme "${sandbox}" --primary=#0f766e --accent-bg=#f0fdfa --dry-run`, { stdio: 'pipe' });
  if (existsSync(join(sandbox, 'scss/themes/acme.scss'))) {
    throw new Error('GATE 6b FAILED (Law 3): add-theme --dry-run mutated disk!');
  }

  execSync(`bash "${generatorScript}" add-theme acme "${sandbox}" --primary=#0f766e --accent-bg=#f0fdfa --radius=8px`, { stdio: 'pipe' });
  execSync('npx stylelint "scss/**/*.scss"', { cwd: sandbox, stdio: 'pipe' });
  execSync(`bash "${generatorScript}" build "${sandbox}"`, { stdio: 'pipe' });

  const themeCssPath = join(sandbox, 'dist/current/themes/acme.css');
  if (!existsSync(themeCssPath)) {
    throw new Error('GATE 6c FAILED: dist/current/themes/acme.css was not compiled.');
  }
  const themeCss = readFileSync(themeCssPath, 'utf8');
  if (!/--accent:\s*#0f766e/i.test(themeCss) || !/--code:\s*#d81b60/i.test(themeCss)) {
    throw new Error('GATE 6c FAILED: Theme CSS did not merge client overrides with untouched core defaults.');
  }

  const manifestBefore = readFileSync(join(sandbox, 'themes.manifest'), 'utf8');
  execSync(`bash "${generatorScript}" add-theme acme "${sandbox}" --primary=#0f766e`, { stdio: 'pipe' });
  if (readFileSync(join(sandbox, 'themes.manifest'), 'utf8') !== manifestBefore) {
    throw new Error('GATE 6d FAILED (Law 4): Re-running add-theme was not idempotent.');
  }
  console.log('✅ Gate 6 PASSED: Client theme engine proven — add-theme "acme" all GREEN!');
} finally {
  rmSync(sandbox, { recursive: true, force: true });
}

console.log('\n🎉 ALL 6 GATES GREEN — Classless SCSS framework & theme engine verified.');
EOF
)"

  # 12. Deterministic package.json & Node 20+ pinned dependencies
  if [[ ! -f "${target_dir}/package.json" ]]; then
    atomic_write "${target_dir}/package.json" "$(cat << 'EOF'
{
  "name": "xyz-labs-classless-scss",
  "version": "1.0.0",
  "private": true,
  "scripts": {
    "lint": "stylelint \"scss/**/*.scss\""
  }
}
EOF
)"
  fi

  if [[ ! -d "${target_dir}/node_modules/sass" ]]; then
    echo "📦 Installing Node 20+ compatible pinned devDependencies (sass, stylelint@^16, stylelint-config-standard-scss@^14)..."
    (cd "${target_dir}" && npm install --save-dev --save-exact sass stylelint@^16 stylelint-config-standard-scss@^14 >/dev/null)
  fi

  transition_state "TESTING"
  (cd "${target_dir}" && XYZ_GENERATOR_SCRIPT="${SCRIPT_PATH}" node scripts/test-framework.mjs)

  transition_state "COMMITTED"
  echo "✨ XYZ Labs Classless SCSS Framework ready at: ${target_dir}"
  echo "   Open ${target_dir}/index.html (or ?theme=<name>) to inspect every bare HTML element."
}

# ==============================================================================
# COMMAND: build [target_dir] [--dry-run]
# ==============================================================================
cmd_build() {
  local target_dir="${1:-./xyz-classless}"
  local dry_run="${2:-no}"

  transition_state "VALIDATING"
  validate_target_path "$target_dir"
  [[ -f "${target_dir}/scss/main.scss" ]] || { echo "❌ Missing ${target_dir}/scss/main.scss" >&2; exit 1; }

  if [[ "$dry_run" == "yes" ]]; then
    echo "🧼 [DRY-RUN] Would compile main.scss, styleguide.scss, and all themes in themes.manifest into dist/releases/<hash>/ and flip dist/current."
    PIPELINE_STATE="IDLE"
    exit 0
  fi

  transition_state "STAGING"
  STAGE_DIR="$(mktemp -d)"

  local sass_args=(
    "scss/main.scss:${STAGE_DIR}/main.css"
    "scss/styleguide.scss:${STAGE_DIR}/styleguide.css"
  )

  if [[ -f "${target_dir}/themes.manifest" ]]; then
    while IFS= read -r theme; do
      [[ -z "$theme" || "$theme" =~ ^# ]] && continue
      if [[ ! -f "${target_dir}/scss/themes/${theme}.scss" ]]; then
        echo "❌ Boundary Check Failed: theme '${theme}' listed in themes.manifest but scss/themes/${theme}.scss is missing." >&2
        exit 1
      fi
      mkdir -p "${STAGE_DIR}/themes"
      sass_args+=("scss/themes/${theme}.scss:${STAGE_DIR}/themes/${theme}.css")
    done < "${target_dir}/themes.manifest"
  fi

  (cd "${target_dir}" && npx sass "${sass_args[@]}" --style=compressed --source-map)

  local build_hash
  build_hash="$(node - "${STAGE_DIR}" << 'NODE'
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');

const root = process.argv[2];
const files = [];
function walk(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full);
    else if (entry.name.endsWith('.css')) files.push(full);
  }
}
walk(root);
files.sort();

const hash = crypto.createHash('sha256');
for (const f of files) {
  hash.update(path.relative(root, f));
  hash.update(fs.readFileSync(f));
}
process.stdout.write(hash.digest('hex').slice(0, 12));
NODE
)"

  local release_dir="${target_dir}/dist/releases/${build_hash}"
  mkdir -p "$release_dir"
  cp -R "${STAGE_DIR}"/. "$release_dir/"

  atomic_swap_symlink "releases/${build_hash}" "${target_dir}/dist/current"

  transition_state "COMMITTED"
}

# ==============================================================================
# COMMAND: add-component <name> [target_dir] [--dry-run]
# ==============================================================================
cmd_add_component() {
  local comp_name="${1:-}"
  local target_dir="${2:-./xyz-classless}"
  local dry_run="${3:-no}"

  transition_state "VALIDATING"
  validate_slug "component name" "$comp_name"
  validate_target_path "$target_dir"
  [[ -f "${target_dir}/components.manifest" ]] || {
    echo "❌ Boundary Check Failed: ${target_dir}/components.manifest not found. Run init first." >&2
    exit 1
  }

  local comp_file="${target_dir}/scss/06-components/_${comp_name}.scss"

  if [[ "$dry_run" == "yes" ]]; then
    echo "🧼 [DRY-RUN] Pure decision checks passed for component '${comp_name}'."
    echo "   Would create: ${comp_file}"
    echo "   Would register '${comp_name}' in components.manifest and regenerate scss/main.scss."
    PIPELINE_STATE="IDLE"
    exit 0
  fi

  transition_state "STAGING"

  if [[ ! -f "$comp_file" ]]; then
    atomic_write "$comp_file" "$(cat << EOF
.${comp_name} {
  display: inline-block;
  padding: 0.2rem 0.6rem;
  font-size: 0.85rem;
  font-weight: bold;
  color: var(--text);
  background-color: var(--accent-bg);
  border: 1px solid var(--border);
  border-radius: var(--standard-border-radius);
}

.${comp_name}[data-state='active'] {
  color: var(--accent-text);
  background-color: var(--accent);
  border-color: var(--accent);
}
EOF
)"
  fi

  if ! grep -qx "$comp_name" "${target_dir}/components.manifest"; then
    local next_manifest
    next_manifest="$(cat "${target_dir}/components.manifest")"$'\n'"${comp_name}"
    atomic_write "${target_dir}/components.manifest" "$next_manifest"
  fi

  atomic_write "${target_dir}/scss/main.scss" "$(render_main_scss "${target_dir}/components.manifest")"

  transition_state "COMMITTED"
  echo "✅ Component '${comp_name}' added and wired cleanly."
}

# ==============================================================================
# COMMAND: add-theme <name> [target_dir] [--primary=#hex] [--accent-bg=#hex] [--radius=5px] [--dry-run]
# ==============================================================================
cmd_add_theme() {
  local theme_name="${1:-}"
  local target_dir="${2:-./xyz-classless}"
  local primary="${3:-#0d47a1}"
  local accent_bg="${4:-#f5f7ff}"
  local radius="${5:-5px}"
  local dry_run="${6:-no}"

  transition_state "VALIDATING"
  validate_theme_name "$theme_name"
  validate_target_path "$target_dir"
  validate_hex_color "primary accent color" "$primary"
  validate_hex_color "accent background color" "$accent_bg"
  validate_radius "$radius"

  primary="${primary,,}"
  accent_bg="${accent_bg,,}"

  [[ -f "${target_dir}/scss/main.scss" ]] || {
    echo "❌ Boundary Check Failed: ${target_dir}/scss/main.scss not found. Run init first." >&2
    exit 1
  }

  local theme_file="${target_dir}/scss/themes/${theme_name}.scss"

  if [[ "$dry_run" == "yes" ]]; then
    echo "🧼 [DRY-RUN] Pure decision checks passed for theme '${theme_name}'."
    echo "   Would create: ${theme_file}"
    echo "   Tokens: accent=${primary}, accent-bg=${accent_bg}, border-radius=${radius}"
    PIPELINE_STATE="IDLE"
    exit 0
  fi

  transition_state "STAGING"
  mkdir -p "${target_dir}/scss/themes"

  if [[ ! -f "${target_dir}/themes.manifest" ]]; then
    atomic_write "${target_dir}/themes.manifest" "# Single Source of Truth for Client Brand Themes (one theme name per line)"
  fi

  if [[ ! -f "$theme_file" ]]; then
    atomic_write "$theme_file" "$(cat << EOF
// Client Theme Override: ${theme_name} (Generated by xyz-scss-gen.sh)
@use '../01-settings' as s with (
  \$light-overrides: (
    'accent': ${primary},
    'accent-hover': ${primary},
    'accent-bg': ${accent_bg},
  ),
  \$layout-overrides: (
    'border-radius': ${radius},
  )
);
@use '../main';
EOF
)"
  fi

  if ! grep -qx "$theme_name" "${target_dir}/themes.manifest"; then
    local next_manifest
    next_manifest="$(cat "${target_dir}/themes.manifest")"$'\n'"${theme_name}"
    atomic_write "${target_dir}/themes.manifest" "$next_manifest"
  fi

  transition_state "COMMITTED"
  echo "✅ Theme '${theme_name}' created. Run 'build' or 'test' to emit dist/current/themes/${theme_name}.css."
}

# ==============================================================================
# COMMAND: fetch-upstream [target_dir] [--dry-run] (Optional local vendor pull)
# ==============================================================================
cmd_fetch_upstream() {
  local target_dir="${1:-./xyz-classless}"
  local dry_run="${2:-no}"

  transition_state "VALIDATING"
  require_cmd curl
  validate_target_path "$target_dir"

  if [[ "$dry_run" == "yes" ]]; then
    echo "🧼 [DRY-RUN] Would fetch https://cdn.simplecss.org/simple.css into ${target_dir}/vendor/simple.upstream.css"
    PIPELINE_STATE="IDLE"
    exit 0
  fi

  transition_state "STAGING"
  mkdir -p "${target_dir}/vendor"
  local tmp="${target_dir}/vendor/simple.upstream.css.tmp.$$"
  curl -fsSL "https://cdn.simplecss.org/simple.css" -o "$tmp"
  mv -f "$tmp" "${target_dir}/vendor/simple.upstream.css"
  transition_state "COMMITTED"
  echo "✅ Fetched upstream reference into ${target_dir}/vendor/simple.upstream.css"
}

# ==============================================================================
# COMMAND: test [target_dir]
# ==============================================================================
cmd_test() {
  local target_dir="${1:-./xyz-classless}"
  transition_state "VALIDATING"
  validate_target_path "$target_dir"
  [[ -f "${target_dir}/scripts/test-framework.mjs" ]] || {
    echo "❌ Test suite not found in ${target_dir}. Run init first." >&2
    exit 1
  }

  transition_state "TESTING"
  (cd "${target_dir}" && XYZ_GENERATOR_SCRIPT="${SCRIPT_PATH}" node scripts/test-framework.mjs)
  transition_state "COMMITTED"
}

# ==============================================================================
# CLI Trigger Router (BSFD Step 1: Trigger)
# ==============================================================================
COMMAND="${1:-}"
shift || true

DRY_RUN="no"
OPT_PRIMARY="#0d47a1"
OPT_ACCENT_BG="#f5f7ff"
OPT_RADIUS="5px"
ARGS=()

for arg in "$@"; do
  case "$arg" in
    --dry-run)      DRY_RUN="yes" ;;
    --primary=*)    OPT_PRIMARY="${arg#*=}" ;;
    --accent-bg=*)  OPT_ACCENT_BG="${arg#*=}" ;;
    --radius=*)     OPT_RADIUS="${arg#*=}" ;;
    *)              ARGS+=("$arg") ;;
  esac
done

case "$COMMAND" in
  init)           cmd_init "${ARGS[0]:-./xyz-classless}" "$DRY_RUN" ;;
  build)          cmd_build "${ARGS[0]:-./xyz-classless}" "$DRY_RUN" ;;
  add-component)  cmd_add_component "${ARGS[0]:-}" "${ARGS[1]:-./xyz-classless}" "$DRY_RUN" ;;
  add-theme)      cmd_add_theme "${ARGS[0]:-}" "${ARGS[1]:-./xyz-classless}" "$OPT_PRIMARY" "$OPT_ACCENT_BG" "$OPT_RADIUS" "$DRY_RUN" ;;
  fetch-upstream) cmd_fetch_upstream "${ARGS[0]:-./xyz-classless}" "$DRY_RUN" ;;
  test)           cmd_test "${ARGS[0]:-./xyz-classless}" ;;
  *)
    echo "Usage:"
    echo "  $0 init [target_dir] [--dry-run]"
    echo "  $0 build [target_dir] [--dry-run]"
    echo "  $0 add-component <name> [target_dir] [--dry-run]"
    echo "  $0 add-theme <name> [target_dir] [--primary=#hex] [--accent-bg=#hex] [--radius=5px] [--dry-run]"
    echo "  $0 fetch-upstream [target_dir] [--dry-run]"
    echo "  $0 test [target_dir]"
    exit 1
    ;;
esac