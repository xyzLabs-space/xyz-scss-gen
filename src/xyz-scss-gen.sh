#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# XYZ Labs Minimalist Bootstrap-Inspired SCSS Framework & BSFD Runner
# Architecture: ITCSS + 7-1 Modular SCSS | Bootstrap v5.3 Token & Class Language
#
# Commands:
#   ./xyz-scss-gen.sh init [target_dir] [--dry-run]
#   ./xyz-scss-gen.sh add-component <name> [target_dir] [--dry-run]
#   ./xyz-scss-gen.sh add-theme <name> [target_dir] [--primary=#hex] [--secondary=#hex] [--dark=#hex] [--radius=0.375rem] [--dry-run]
#   ./xyz-scss-gen.sh build [target_dir] [--dry-run]
#   ./xyz-scss-gen.sh test [target_dir]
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
  if [[ ! "$value" =~ ^(0|[0-9]+(\.[0-9]+)?(rem|px|em))$ ]]; then
    echo "❌ Boundary Check Failed: radius '${value}' must use rem, px, or em (e.g. 0.375rem)." >&2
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

// 03 - Generic (Bootstrap-Inspired Reboot)
@use '03-generic/reboot';

// 04 - Elements (:root Light/Dark Token Bridge + Typography & Media)
@use '04-elements/root';
@use '04-elements/typography';

// 05 - Objects (Containers & 12-Column Responsive Grid)
@use '05-objects/containers';
@use '05-objects/grid';

// 06 - Components (Manifest-Driven Modular Opt-In)
EOF

  while IFS= read -r comp; do
    [[ -z "$comp" || "$comp" =~ ^# ]] && continue
    printf "@use '06-components/%s';\n" "$comp"
  done < "$manifest_file"

  cat << 'EOF'

// 07 - Utilities (Minimalist Bootstrap Utility Layer + A11y)
@use '07-utilities/utilities';
EOF
}

# ==============================================================================
# COMMAND: init [target_dir] [--dry-run]
# ==============================================================================
cmd_init() {
  local target_dir="${1:-./xyz-bootstrap}"
  local dry_run="${2:-no}"

  transition_state "VALIDATING"
  require_cmd node
  require_cmd npm
  validate_target_path "$target_dir"

  if [[ "$dry_run" == "yes" ]]; then
    echo "🧼 [DRY-RUN] Pure decision checks passed."
    echo "   Would scaffold minimalist Bootstrap-inspired SCSS framework at: ${target_dir}"
    echo "   Would initialize light/dark tokens, 12-col grid, components, utilities, theme engine, and 6-gate test suite."
    PIPELINE_STATE="IDLE"
    exit 0
  fi

  transition_state "STAGING"
  mkdir -p "${target_dir}"/{scss/{01-settings,02-tools,03-generic,04-elements,05-objects,06-components,07-utilities,themes},dist/releases,scripts}

  # 1. Single Source of Truth Manifests
  if [[ ! -f "${target_dir}/components.manifest" ]]; then
    atomic_write "${target_dir}/components.manifest" "$(cat << 'EOF'
# Single Source of Truth for Layer 06 Modular Components (comment out unused to shrink CSS)
buttons
forms
tables
nav
cards
feedback
overlays
EOF
)"
  fi

  if [[ ! -f "${target_dir}/themes.manifest" ]]; then
    atomic_write "${target_dir}/themes.manifest" "$(cat << 'EOF'
# Single Source of Truth for Client Brand Themes (one theme name per line)
EOF
)"
  fi

  # 2. Layer 01: Settings (Output-Free Bootstrap v5.3 Token Maps with !default)
  atomic_write "${target_dir}/scss/01-settings/_colors.scss" "$(cat << 'EOF'
@use 'sass:map';

/// Default Bootstrap v5.3 semantic theme palette.
/// @type Map
$_default-theme-colors: (
  'primary': #0d6efd,
  'secondary': #6c757d,
  'success': #198754,
  'info': #0dcaf0,
  'warning': #ffc107,
  'danger': #dc3545,
  'light': #f8f9fa,
  'dark': #212529,
);

/// Partial theme color overrides for client themes (Law 1: Single Source of Truth).
/// @type Map
$theme-color-overrides: () !default;

/// Resolved semantic theme colors.
/// @type Map
$theme-colors: map.merge($_default-theme-colors, $theme-color-overrides) !default;

/// Neutral gray scale.
/// @type Map
$grays: (
  '100': #f8f9fa,
  '200': #e9ecef,
  '300': #dee2e6,
  '400': #ced4da,
  '500': #adb5bd,
  '600': #6c757d,
  '700': #495057,
  '800': #343a40,
  '900': #212529,
) !default;

/// Additional core accent tokens.
/// @type Map
$base-colors: (
  'white': #ffffff,
  'black': #000000,
  'code': #d63384,
  'code-dark': #e685b5,
  'highlight-bg': #fff3cd,
  'highlight-bg-dark': #664d03,
) !default;
EOF
)"

  atomic_write "${target_dir}/scss/01-settings/_typography.scss" "$(cat << 'EOF'
/// Clean system font stacks matching Bootstrap v5.3.
/// @type Map
$font-families: (
  'sans': (system-ui, -apple-system, 'Segoe UI', 'Roboto', 'Helvetica Neue', 'Noto Sans', 'Liberation Sans', 'Arial', sans-serif),
  'mono': ('SFMono-Regular', 'Menlo', 'Monaco', 'Consolas', 'Liberation Mono', 'Courier New', monospace),
) !default;

/// Heading scale (desktop cap).
/// @type Map
$heading-sizes: (
  '1': 2.5rem,
  '2': 2rem,
  '3': 1.75rem,
  '4': 1.5rem,
  '5': 1.25rem,
  '6': 1rem,
) !default;

/// Display heading scale.
/// @type Map
$display-sizes: (
  '1': 5rem,
  '2': 4.5rem,
  '3': 4rem,
  '4': 3.5rem,
  '5': 3rem,
  '6': 2.5rem,
) !default;
EOF
)"

  atomic_write "${target_dir}/scss/01-settings/_layout.scss" "$(cat << 'EOF'
@use 'sass:map';

/// Bootstrap v5.3 mobile-first breakpoints.
/// @type Map
$breakpoints: (
  'sm': 576px,
  'md': 768px,
  'lg': 992px,
  'xl': 1200px,
  'xxl': 1400px,
) !default;

/// Container max-widths per breakpoint.
/// @type Map
$container-max-widths: (
  'sm': 540px,
  'md': 720px,
  'lg': 960px,
  'xl': 1140px,
  'xxl': 1320px,
) !default;

/// Bootstrap spacing scale (0-5).
/// @type Map
$spacers: (
  '0': 0,
  '1': 0.25rem,
  '2': 0.5rem,
  '3': 1rem,
  '4': 1.5rem,
  '5': 3rem,
) !default;

/// Default border, radius, and gutter tokens.
/// @type Map
$_default-layout: (
  'gutter-x': 1.5rem,
  'border-width': 1px,
  'border-radius': 0.375rem,
  'border-radius-sm': 0.25rem,
  'border-radius-lg': 0.5rem,
  'border-radius-xl': 1rem,
  'border-radius-pill': 50rem,
  'focus-ring-width': 0.25rem,
);

/// Partial layout overrides for client themes.
/// @type Map
$layout-overrides: () !default;

/// Resolved layout tokens.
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

/// Internal boundary check (Law 3): fail loudly via @error if token key is missing.
@function assert-map-key($map, $key, $map-name) {
  @if not map.has-key($map, $key) {
    @error 'XYZ Labs SCSS Boundary Error: Key "#{$key}" not found in $#{$map-name}. Valid keys: #{map.keys($map)}';
  }

  @return map.get($map, $key);
}
EOF
)"

  atomic_write "${target_dir}/scss/02-tools/_functions.scss" "$(cat << 'EOF'
@use 'sass:color';
@use 'sass:math';
@use '../01-settings' as s;
@use 'validation' as v;

@function theme-color($key) {
  @return v.assert-map-key(s.$theme-colors, $key, 'theme-colors');
}

@function gray($key) {
  @return v.assert-map-key(s.$grays, $key, 'grays');
}

@function layout($key) {
  @return v.assert-map-key(s.$layout, $key, 'layout');
}

/// Extract "R, G, B" channels for Bootstrap-style rgba(var(--bs-*-rgb), alpha).
@function rgb-channels($c) {
  $r: math.round(color.channel($c, 'red', $space: rgb));
  $g: math.round(color.channel($c, 'green', $space: rgb));
  $b: math.round(color.channel($c, 'blue', $space: rgb));

  @return #{$r}, #{$g}, #{$b};
}

/// Tint (mix with white) for subtle backgrounds and hover states.
@function tint($c, $weight) {
  @return color.mix(#ffffff, $c, $weight);
}

/// Shade (mix with black) for emphasis text and active states.
@function shade($c, $weight) {
  @return color.mix(#000000, $c, $weight);
}

/// Pick dark or white contrast text based on relative lightness.
@function contrast-text($c) {
  $lightness: color.channel($c, 'lightness', $space: hsl);

  @if $lightness > 58% {
    @return #000000;
  }

  @return #ffffff;
}
EOF
)"

  atomic_write "${target_dir}/scss/02-tools/_mixins.scss" "$(cat << 'EOF'
@use '../01-settings' as s;
@use 'validation' as v;

/// Mobile-first min-width media query matching Bootstrap breakpoints.
@mixin above($bp) {
  $width: v.assert-map-key(s.$breakpoints, $bp, 'breakpoints');

  @media (min-width: #{$width}) {
    @content;
  }
}

/// Accessible Bootstrap-style focus ring.
@mixin focus-ring {
  &:focus-visible {
    outline: 0;
    box-shadow: 0 0 0 var(--bs-focus-ring-width) var(--bs-focus-ring-color);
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

  # 4. Layer 03: Generic (Bootstrap v5.3 Reboot)
  atomic_write "${target_dir}/scss/03-generic/_reboot.scss" "$(cat << 'EOF'
*,
*::before,
*::after {
  box-sizing: border-box;
}

@media (prefers-reduced-motion: no-preference) {
  :root {
    scroll-behavior: smooth;
  }
}

body {
  margin: 0;
  font-family: var(--bs-body-font-family);
  font-size: var(--bs-body-font-size);
  font-weight: var(--bs-body-font-weight);
  line-height: var(--bs-body-line-height);
  color: var(--bs-body-color);
  background-color: var(--bs-body-bg);
  text-size-adjust: 100%;
}

hr {
  margin: 1rem 0;
  color: inherit;
  border: 0;
  border-top: var(--bs-border-width) solid;
  opacity: 0.25;
}

h1,
h2,
h3,
h4,
h5,
h6,
.h1,
.h2,
.h3,
.h4,
.h5,
.h6 {
  margin-top: 0;
  margin-bottom: 0.5rem;
  font-weight: 500;
  line-height: 1.2;
  color: var(--bs-heading-color);
}

p {
  margin-top: 0;
  margin-bottom: 1rem;
}

abbr[title] {
  text-decoration: underline dotted;
  cursor: help;
}

address {
  margin-bottom: 1rem;
  font-style: normal;
  line-height: inherit;
}

ol,
ul {
  padding-left: 2rem;
}

dl,
ol,
ul {
  margin-top: 0;
  margin-bottom: 1rem;
}

dt {
  font-weight: 700;
}

dd {
  margin-bottom: 0.5rem;
  margin-left: 0;
}

blockquote {
  margin: 0 0 1rem;
}

b,
strong {
  font-weight: bolder;
}

small,
.small {
  font-size: 0.875em;
}

mark,
.mark {
  padding: 0.1875em;
  color: var(--bs-highlight-color);
  background-color: var(--bs-highlight-bg);
}

sub,
sup {
  position: relative;
  font-size: 0.75em;
  line-height: 0;
  vertical-align: baseline;
}

sub {
  bottom: -0.25em;
}

sup {
  top: -0.5em;
}

a {
  color: rgba(var(--bs-link-color-rgb), var(--bs-link-opacity, 1));
  text-decoration: underline;

  &:hover {
    color: rgba(var(--bs-link-hover-color-rgb), var(--bs-link-opacity, 1));
  }
}

code,
kbd,
pre,
samp {
  font-family: var(--bs-font-monospace);
  font-size: 1em;
}

pre {
  display: block;
  margin-top: 0;
  margin-bottom: 1rem;
  overflow: auto;
  font-size: 0.875em;
}

pre code {
  font-size: inherit;
  color: inherit;
  word-break: normal;
}

code {
  font-size: 0.875em;
  color: var(--bs-code-color);
  overflow-wrap: break-word;
}

kbd {
  padding: 0.1875rem 0.375rem;
  font-size: 0.875em;
  color: var(--bs-body-bg);
  background-color: var(--bs-body-color);
  border-radius: var(--bs-border-radius-sm);
}

figure {
  margin: 0 0 1rem;
}

img,
svg {
  vertical-align: middle;
}

table {
  caption-side: bottom;
  border-collapse: collapse;
}

caption {
  padding-top: 0.5rem;
  padding-bottom: 0.5rem;
  color: var(--bs-secondary-color);
  text-align: left;
}

th {
  text-align: inherit;
}

label {
  display: inline-block;
}

button,
input,
optgroup,
select,
textarea {
  margin: 0;
  font-family: inherit;
  font-size: inherit;
  line-height: inherit;
}

button,
select {
  text-transform: none;
}

textarea {
  resize: vertical;
}

fieldset {
  min-width: 0;
  padding: 0;
  margin: 0;
  border: 0;
}

legend {
  float: left;
  width: 100%;
  padding: 0;
  margin-bottom: 0.5rem;
  font-size: 1.5rem;
  line-height: inherit;
}

legend + * {
  clear: left;
}

[hidden] {
  display: none !important;
}
EOF
)"

  # 5. Layer 04: Elements (:root Light/Dark Token Bridge + Typography)
  atomic_write "${target_dir}/scss/04-elements/_root.scss" "$(cat << 'EOF'
@use 'sass:map';
@use '../01-settings' as s;
@use '../02-tools' as t;

/// Light mode default tokens (:root and [data-bs-theme='light']).
:root,
[data-bs-theme='light'] {
  color-scheme: light;

  @each $name, $val in s.$theme-colors {
    --bs-#{$name}: #{$val};
    --bs-#{$name}-rgb: #{t.rgb-channels($val)};
    --bs-#{$name}-text-emphasis: #{t.shade($val, 60%)};
    --bs-#{$name}-bg-subtle: #{t.tint($val, 80%)};
    --bs-#{$name}-border-subtle: #{t.tint($val, 60%)};
  }

  @each $step, $val in s.$grays {
    --bs-gray-#{$step}: #{$val};
  }

  --bs-white: #{map.get(s.$base-colors, 'white')};
  --bs-white-rgb: 255, 255, 255;
  --bs-black: #{map.get(s.$base-colors, 'black')};
  --bs-black-rgb: 0, 0, 0;
  --bs-font-sans-serif: #{map.get(s.$font-families, 'sans')};
  --bs-font-monospace: #{map.get(s.$font-families, 'mono')};
  --bs-body-font-family: var(--bs-font-sans-serif);
  --bs-body-font-size: 1rem;
  --bs-body-font-weight: 400;
  --bs-body-line-height: 1.5;
  --bs-body-color: #{t.gray('900')};
  --bs-body-color-rgb: #{t.rgb-channels(t.gray('900'))};
  --bs-body-bg: #ffffff;
  --bs-body-bg-rgb: 255, 255, 255;
  --bs-emphasis-color: #000000;
  --bs-emphasis-color-rgb: 0, 0, 0;
  --bs-secondary-color: rgba(33, 37, 41, 0.75);
  --bs-secondary-bg: #{t.gray('200')};
  --bs-tertiary-color: rgba(33, 37, 41, 0.5);
  --bs-tertiary-bg: #{t.gray('100')};
  --bs-heading-color: inherit;
  --bs-link-color: #{t.theme-color('primary')};
  --bs-link-color-rgb: #{t.rgb-channels(t.theme-color('primary'))};
  --bs-link-hover-color: #{t.shade(t.theme-color('primary'), 20%)};
  --bs-link-hover-color-rgb: #{t.rgb-channels(t.shade(t.theme-color('primary'), 20%))};
  --bs-code-color: #{map.get(s.$base-colors, 'code')};
  --bs-highlight-color: #{t.gray('900')};
  --bs-highlight-bg: #{map.get(s.$base-colors, 'highlight-bg')};
  --bs-border-width: #{t.layout('border-width')};
  --bs-border-style: solid;
  --bs-border-color: #{t.gray('300')};
  --bs-border-color-translucent: rgba(0, 0, 0, 0.175);
  --bs-border-radius: #{t.layout('border-radius')};
  --bs-border-radius-sm: #{t.layout('border-radius-sm')};
  --bs-border-radius-lg: #{t.layout('border-radius-lg')};
  --bs-border-radius-xl: #{t.layout('border-radius-xl')};
  --bs-border-radius-pill: #{t.layout('border-radius-pill')};
  --bs-box-shadow: 0 0.5rem 1rem rgba(0, 0, 0, 0.15);
  --bs-box-shadow-sm: 0 0.125rem 0.25rem rgba(0, 0, 0, 0.075);
  --bs-box-shadow-lg: 0 1rem 3rem rgba(0, 0, 0, 0.175);
  --bs-focus-ring-width: #{t.layout('focus-ring-width')};
  --bs-focus-ring-color: rgba(var(--bs-primary-rgb), 0.25);
  --bs-form-valid-color: #{t.theme-color('success')};
  --bs-form-valid-border-color: #{t.theme-color('success')};
  --bs-form-invalid-color: #{t.theme-color('danger')};
  --bs-form-invalid-border-color: #{t.theme-color('danger')};
}

/// Dark mode tokens ([data-bs-theme='dark']).
[data-bs-theme='dark'] {
  color-scheme: dark;

  @each $name, $val in s.$theme-colors {
    --bs-#{$name}-text-emphasis: #{t.tint($val, 40%)};
    --bs-#{$name}-bg-subtle: #{t.shade($val, 80%)};
    --bs-#{$name}-border-subtle: #{t.shade($val, 40%)};
  }

  --bs-body-color: #{t.gray('300')};
  --bs-body-color-rgb: #{t.rgb-channels(t.gray('300'))};
  --bs-body-bg: #{t.gray('900')};
  --bs-body-bg-rgb: #{t.rgb-channels(t.gray('900'))};
  --bs-emphasis-color: #ffffff;
  --bs-emphasis-color-rgb: 255, 255, 255;
  --bs-secondary-color: rgba(222, 226, 230, 0.75);
  --bs-secondary-bg: #{t.gray('800')};
  --bs-tertiary-color: rgba(222, 226, 230, 0.5);
  --bs-tertiary-bg: #2b3035;
  --bs-link-color: #{t.tint(t.theme-color('primary'), 40%)};
  --bs-link-color-rgb: #{t.rgb-channels(t.tint(t.theme-color('primary'), 40%))};
  --bs-link-hover-color: #{t.tint(t.theme-color('primary'), 55%)};
  --bs-link-hover-color-rgb: #{t.rgb-channels(t.tint(t.theme-color('primary'), 55%))};
  --bs-code-color: #{map.get(s.$base-colors, 'code-dark')};
  --bs-highlight-color: #{t.gray('300')};
  --bs-highlight-bg: #{map.get(s.$base-colors, 'highlight-bg-dark')};
  --bs-border-color: #{t.gray('700')};
  --bs-border-color-translucent: rgba(255, 255, 255, 0.15);
  --bs-form-valid-color: #{t.tint(t.theme-color('success'), 40%)};
  --bs-form-valid-border-color: #{t.tint(t.theme-color('success'), 40%)};
  --bs-form-invalid-color: #{t.tint(t.theme-color('danger'), 40%)};
  --bs-form-invalid-border-color: #{t.tint(t.theme-color('danger'), 40%)};
}
EOF
)"

  atomic_write "${target_dir}/scss/04-elements/_typography.scss" "$(cat << 'EOF'
@use '../01-settings' as s;

@each $level, $size in s.$heading-sizes {
  h#{$level},
  .h#{$level} {
    font-size: $size;
  }
}

@each $level, $size in s.$display-sizes {
  .display-#{$level} {
    font-size: $size;
    font-weight: 300;
    line-height: 1.2;
  }
}

.lead {
  font-size: 1.25rem;
  font-weight: 300;
}

.list-unstyled {
  padding-left: 0;
  list-style: none;
}

.list-inline {
  padding-left: 0;
  list-style: none;
}

.list-inline-item {
  display: inline-block;

  &:not(:last-child) {
    margin-right: 0.5rem;
  }
}

.blockquote {
  margin-bottom: 1rem;
  font-size: 1.25rem;
}

.blockquote-footer {
  margin-top: -0.5rem;
  margin-bottom: 1rem;
  font-size: 0.875em;
  color: var(--bs-secondary-color);

  &::before {
    content: '\2014\00A0';
  }
}

.img-fluid {
  max-width: 100%;
  height: auto;
}

.img-thumbnail {
  padding: 0.25rem;
  background-color: var(--bs-body-bg);
  border: var(--bs-border-width) solid var(--bs-border-color);
  border-radius: var(--bs-border-radius);
  max-width: 100%;
  height: auto;
}

.figure {
  display: inline-block;
}

.figure-img {
  margin-bottom: 0.5rem;
  line-height: 1;
}

.figure-caption {
  font-size: 0.875em;
  color: var(--bs-secondary-color);
}
EOF
)"

  # 6. Layer 05: Objects (Bootstrap Containers & 12-Column Responsive Grid)
  atomic_write "${target_dir}/scss/05-objects/_containers.scss" "$(cat << 'EOF'
@use '../01-settings' as s;
@use '../02-tools' as t;

.container,
.container-fluid {
  --bs-gutter-x: #{t.layout('gutter-x')};
  --bs-gutter-y: 0;

  width: 100%;
  padding-inline: calc(var(--bs-gutter-x) * 0.5);
  margin-inline: auto;
}

@each $bp, $max-w in s.$container-max-widths {
  @include t.above($bp) {
    .container {
      max-width: $max-w;
    }
  }
}
EOF
)"

  atomic_write "${target_dir}/scss/05-objects/_grid.scss" "$(cat << 'EOF'
@use 'sass:math';
@use '../01-settings' as s;
@use '../02-tools' as t;

.row {
  --bs-gutter-x: #{t.layout('gutter-x')};
  --bs-gutter-y: 0;

  display: flex;
  flex-wrap: wrap;
  margin-top: calc(-1 * var(--bs-gutter-y));
  margin-inline: calc(-0.5 * var(--bs-gutter-x));
}

.row > * {
  flex-shrink: 0;
  width: 100%;
  max-width: 100%;
  padding-inline: calc(var(--bs-gutter-x) * 0.5);
  margin-top: var(--bs-gutter-y);
}

.col {
  flex: 1 0 0;
}

.col-auto {
  flex: 0 0 auto;
  width: auto;
}

@for $i from 1 through 12 {
  .col-#{$i} {
    flex: 0 0 auto;
    width: math.percentage(math.div($i, 12));
  }
}

@for $i from 1 through 11 {
  .offset-#{$i} {
    margin-left: math.percentage(math.div($i, 12));
  }
}

@for $i from 1 through 6 {
  .row-cols-#{$i} > * {
    flex: 0 0 auto;
    width: math.percentage(math.div(1, $i));
  }
}

@each $k, $v in s.$spacers {
  .g-#{$k},
  .gx-#{$k} {
    --bs-gutter-x: #{$v};
  }

  .g-#{$k},
  .gy-#{$k} {
    --bs-gutter-y: #{$v};
  }
}

@each $bp, $bp-w in s.$breakpoints {
  @include t.above($bp) {
    .col-#{$bp} {
      flex: 1 0 0;
    }

    .col-#{$bp}-auto {
      flex: 0 0 auto;
      width: auto;
    }

    @for $i from 1 through 12 {
      .col-#{$bp}-#{$i} {
        flex: 0 0 auto;
        width: math.percentage(math.div($i, 12));
      }
    }

    @for $i from 1 through 6 {
      .row-cols-#{$bp}-#{$i} > * {
        flex: 0 0 auto;
        width: math.percentage(math.div(1, $i));
      }
    }
  }
}
EOF
)"

  # 7. Layer 06: Modular Components (Bootstrap v5.3 Minimalist Set)
  atomic_write "${target_dir}/scss/06-components/_buttons.scss" "$(cat << 'EOF'
@use '../01-settings' as s;
@use '../02-tools' as t;

.btn {
  --bs-btn-padding-x: 0.75rem;
  --bs-btn-padding-y: 0.375rem;
  --bs-btn-font-size: 1rem;
  --bs-btn-font-weight: 400;
  --bs-btn-line-height: 1.5;
  --bs-btn-color: var(--bs-body-color);
  --bs-btn-bg: transparent;
  --bs-btn-border-width: var(--bs-border-width);
  --bs-btn-border-color: transparent;
  --bs-btn-border-radius: var(--bs-border-radius);
  --bs-btn-disabled-opacity: 0.65;

  display: inline-block;
  padding: var(--bs-btn-padding-y) var(--bs-btn-padding-x);
  font-size: var(--bs-btn-font-size);
  font-weight: var(--bs-btn-font-weight);
  line-height: var(--bs-btn-line-height);
  color: var(--bs-btn-color);
  text-align: center;
  text-decoration: none;
  vertical-align: middle;
  cursor: pointer;
  user-select: none;
  border: var(--bs-btn-border-width) solid var(--bs-btn-border-color);
  border-radius: var(--bs-btn-border-radius);
  background-color: var(--bs-btn-bg);
  transition: color 0.15s ease-in-out, background-color 0.15s ease-in-out, border-color 0.15s ease-in-out, box-shadow 0.15s ease-in-out;

  @include t.focus-ring;

  &:hover {
    color: var(--bs-btn-hover-color);
    background-color: var(--bs-btn-hover-bg);
    border-color: var(--bs-btn-hover-border-color);
  }

  &:disabled,
  &.disabled {
    pointer-events: none;
    opacity: var(--bs-btn-disabled-opacity);
  }
}

@each $name, $val in s.$theme-colors {
  $fg: t.contrast-text($val);
  $hover-bg: t.shade($val, 15%);

  .btn-#{$name} {
    --bs-btn-color: #{$fg};
    --bs-btn-bg: var(--bs-#{$name});
    --bs-btn-border-color: var(--bs-#{$name});
    --bs-btn-hover-color: #{$fg};
    --bs-btn-hover-bg: #{$hover-bg};
    --bs-btn-hover-border-color: #{$hover-bg};
  }

  .btn-outline-#{$name} {
    --bs-btn-color: var(--bs-#{$name});
    --bs-btn-border-color: var(--bs-#{$name});
    --bs-btn-hover-color: #{$fg};
    --bs-btn-hover-bg: var(--bs-#{$name});
    --bs-btn-hover-border-color: var(--bs-#{$name});
  }
}

.btn-link {
  --bs-btn-color: var(--bs-link-color);
  --bs-btn-hover-color: var(--bs-link-hover-color);

  text-decoration: underline;
}

.btn-sm {
  --bs-btn-padding-y: 0.25rem;
  --bs-btn-padding-x: 0.5rem;
  --bs-btn-font-size: 0.875rem;
  --bs-btn-border-radius: var(--bs-border-radius-sm);
}

.btn-lg {
  --bs-btn-padding-y: 0.5rem;
  --bs-btn-padding-x: 1rem;
  --bs-btn-font-size: 1.25rem;
  --bs-btn-border-radius: var(--bs-border-radius-lg);
}

.btn-group {
  position: relative;
  display: inline-flex;
  vertical-align: middle;
}

.btn-group > .btn:not(:last-child) {
  border-top-right-radius: 0;
  border-bottom-right-radius: 0;
}

.btn-group > .btn:not(:first-child) {
  margin-left: calc(-1 * var(--bs-border-width));
  border-top-left-radius: 0;
  border-bottom-left-radius: 0;
}

.btn-close {
  box-sizing: content-box;
  width: 1em;
  height: 1em;
  padding: 0.25em;
  color: var(--bs-emphasis-color);
  background: transparent;
  border: 0;
  border-radius: var(--bs-border-radius);
  opacity: 0.5;
  cursor: pointer;

  &::before {
    content: '\00D7';
    font-size: 1.25rem;
    line-height: 1;
  }

  &:hover {
    opacity: 0.85;
  }
}
EOF
)"

  atomic_write "${target_dir}/scss/06-components/_forms.scss" "$(cat << 'EOF'
@use '../02-tools' as t;

.form-label {
  margin-bottom: 0.5rem;
}

.form-text {
  margin-top: 0.25rem;
  font-size: 0.875em;
  color: var(--bs-secondary-color);
}

.form-control,
.form-select {
  display: block;
  width: 100%;
  padding: 0.375rem 0.75rem;
  font-size: 1rem;
  font-weight: 400;
  line-height: 1.5;
  color: var(--bs-body-color);
  background-color: var(--bs-body-bg);
  background-clip: padding-box;
  border: var(--bs-border-width) solid var(--bs-border-color);
  border-radius: var(--bs-border-radius);
  transition: border-color 0.15s ease-in-out, box-shadow 0.15s ease-in-out;

  &:focus {
    color: var(--bs-body-color);
    background-color: var(--bs-body-bg);
    border-color: var(--bs-primary);
    outline: 0;
    box-shadow: 0 0 0 var(--bs-focus-ring-width) var(--bs-focus-ring-color);
  }

  &:disabled {
    background-color: var(--bs-secondary-bg);
    opacity: 1;
  }
}

.form-control-sm,
.form-select-sm {
  padding: 0.25rem 0.5rem;
  font-size: 0.875rem;
  border-radius: var(--bs-border-radius-sm);
}

.form-control-lg,
.form-select-lg {
  padding: 0.5rem 1rem;
  font-size: 1.25rem;
  border-radius: var(--bs-border-radius-lg);
}

.form-check {
  display: block;
  min-height: 1.5rem;
  padding-left: 1.5em;
  margin-bottom: 0.125rem;
}

.form-check-input {
  float: left;
  width: 1em;
  height: 1em;
  margin-top: 0.25em;
  margin-left: -1.5em;
  accent-color: var(--bs-primary);

  @include t.focus-ring;
}

.form-check-inline {
  display: inline-block;
  margin-right: 1rem;
}

.form-range {
  width: 100%;
  accent-color: var(--bs-primary);
}

.input-group {
  position: relative;
  display: flex;
  flex-wrap: wrap;
  align-items: stretch;
  width: 100%;
}

.input-group > .form-control,
.input-group > .form-select {
  position: relative;
  flex: 1 1 auto;
  width: 1%;
  min-width: 0;
}

.input-group-text {
  display: flex;
  align-items: center;
  padding: 0.375rem 0.75rem;
  font-size: 1rem;
  color: var(--bs-body-color);
  background-color: var(--bs-tertiary-bg);
  border: var(--bs-border-width) solid var(--bs-border-color);
  border-radius: var(--bs-border-radius);
}

.input-group > :not(:last-child) {
  border-top-right-radius: 0;
  border-bottom-right-radius: 0;
}

.input-group > :not(:first-child) {
  margin-left: calc(-1 * var(--bs-border-width));
  border-top-left-radius: 0;
  border-bottom-left-radius: 0;
}

/// Validation & Law 2 explicit data-state hooks
.is-valid,
[data-state='success'] .form-control {
  border-color: var(--bs-form-valid-border-color);
}

.is-invalid,
[data-state='error'] .form-control {
  border-color: var(--bs-form-invalid-border-color);
}

.valid-feedback {
  width: 100%;
  margin-top: 0.25rem;
  font-size: 0.875em;
  color: var(--bs-form-valid-color);
}

.invalid-feedback {
  width: 100%;
  margin-top: 0.25rem;
  font-size: 0.875em;
  color: var(--bs-form-invalid-color);
}
EOF
)"

  atomic_write "${target_dir}/scss/06-components/_tables.scss" "$(cat << 'EOF'
.table {
  width: 100%;
  margin-bottom: 1rem;
  vertical-align: top;
  color: var(--bs-emphasis-color);
  border-color: var(--bs-border-color);
}

.table th,
.table td {
  padding: 0.5rem;
  background-color: var(--bs-body-bg);
  border-bottom: var(--bs-border-width) solid var(--bs-border-color);
}

.table-sm th,
.table-sm td {
  padding: 0.25rem;
}

.table-bordered th,
.table-bordered td {
  border: var(--bs-border-width) solid var(--bs-border-color);
}

.table-borderless th,
.table-borderless td {
  border: 0;
}

.table-striped tbody tr:nth-of-type(odd) {
  background-color: rgba(var(--bs-emphasis-color-rgb), 0.05);
}

.table-striped tr:nth-of-type(odd) > td {
  background-color: rgba(var(--bs-emphasis-color-rgb), 0.05);
}

.table-hover tr:hover > td {
  background-color: rgba(var(--bs-emphasis-color-rgb), 0.075);
}

.table-responsive {
  overflow-x: auto;
}
EOF
)"

  atomic_write "${target_dir}/scss/06-components/_nav.scss" "$(cat << 'EOF'
@use '../02-tools' as t;

.nav {
  display: flex;
  flex-wrap: wrap;
  padding-left: 0;
  margin-bottom: 0;
  list-style: none;
}

.nav-link {
  display: block;
  padding: 0.5rem 1rem;
  color: var(--bs-link-color);
  text-decoration: none;
  background: transparent;
  border: 0;
  transition: color 0.15s ease-in-out, background-color 0.15s ease-in-out;

  @include t.focus-ring;

  &:hover {
    color: var(--bs-link-hover-color);
  }

  &.disabled {
    color: var(--bs-secondary-color);
    pointer-events: none;
  }
}

.nav-tabs {
  border-bottom: var(--bs-border-width) solid var(--bs-border-color);
}

.nav-tabs .nav-link {
  margin-bottom: calc(-1 * var(--bs-border-width));
  border: var(--bs-border-width) solid transparent;
  border-top-left-radius: var(--bs-border-radius);
  border-top-right-radius: var(--bs-border-radius);

  &.active {
    color: var(--bs-emphasis-color);
    background-color: var(--bs-body-bg);
    border-color: var(--bs-border-color) var(--bs-border-color) var(--bs-body-bg);
  }
}

.nav-pills .nav-link {
  border-radius: var(--bs-border-radius);

  &.active {
    color: #ffffff;
    background-color: var(--bs-primary);
  }
}

.nav-underline {
  gap: 1rem;
}

.nav-underline .nav-link {
  padding-inline: 0;
  border-bottom: 0.125rem solid transparent;

  &.active {
    font-weight: 700;
    color: var(--bs-emphasis-color);
    border-bottom-color: currentcolor;
  }
}

.navbar {
  position: relative;
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  padding-block: 0.5rem;
}

.navbar > .container,
.navbar > .container-fluid {
  display: flex;
  flex-wrap: inherit;
  align-items: center;
  justify-content: space-between;
}

.navbar-brand {
  padding-block: 0.3125rem;
  margin-right: 1rem;
  font-size: 1.25rem;
  font-weight: 600;
  color: var(--bs-emphasis-color);
  text-decoration: none;
  white-space: nowrap;
}

.navbar-nav {
  display: flex;
  flex-flow: row wrap;
  gap: 0.5rem;
  padding-left: 0;
  margin-bottom: 0;
  list-style: none;
}

.breadcrumb {
  display: flex;
  flex-wrap: wrap;
  padding: 0;
  margin-bottom: 1rem;
  list-style: none;
}

.breadcrumb-item + .breadcrumb-item {
  padding-left: 0.5rem;

  &::before {
    float: left;
    padding-right: 0.5rem;
    color: var(--bs-secondary-color);
    content: '/';
  }
}

.breadcrumb-item.active {
  color: var(--bs-secondary-color);
}

.pagination {
  display: flex;
  padding-left: 0;
  list-style: none;
}

.page-link {
  position: relative;
  display: block;
  padding: 0.375rem 0.75rem;
  color: var(--bs-link-color);
  text-decoration: none;
  background-color: var(--bs-body-bg);
  border: var(--bs-border-width) solid var(--bs-border-color);

  &:hover {
    background-color: var(--bs-tertiary-bg);
  }
}

.page-item:not(:first-child) .page-link {
  margin-left: calc(-1 * var(--bs-border-width));
}

.page-item:first-child .page-link {
  border-top-left-radius: var(--bs-border-radius);
  border-bottom-left-radius: var(--bs-border-radius);
}

.page-item:last-child .page-link {
  border-top-right-radius: var(--bs-border-radius);
  border-bottom-right-radius: var(--bs-border-radius);
}

.page-item.active .page-link {
  z-index: 3;
  color: #ffffff;
  background-color: var(--bs-primary);
  border-color: var(--bs-primary);
}
EOF
)"

  atomic_write "${target_dir}/scss/06-components/_cards.scss" "$(cat << 'EOF'
.card {
  position: relative;
  display: flex;
  flex-direction: column;
  min-width: 0;
  color: var(--bs-body-color);
  overflow-wrap: break-word;
  background-color: var(--bs-body-bg);
  background-clip: border-box;
  border: var(--bs-border-width) solid var(--bs-border-color-translucent);
  border-radius: var(--bs-border-radius);
}

.card-body {
  flex: 1 1 auto;
  padding: 1rem;
}

.card-title {
  margin-bottom: 0.5rem;
}

.card-subtitle {
  margin-top: -0.25rem;
  margin-bottom: 0.5rem;
  color: var(--bs-secondary-color);
}

.card-header {
  padding: 0.5rem 1rem;
  background-color: rgba(var(--bs-body-color-rgb), 0.03);
  border-bottom: var(--bs-border-width) solid var(--bs-border-color-translucent);
  border-top-left-radius: calc(var(--bs-border-radius) - var(--bs-border-width));
  border-top-right-radius: calc(var(--bs-border-radius) - var(--bs-border-width));
}

.card-footer {
  padding: 0.5rem 1rem;
  background-color: rgba(var(--bs-body-color-rgb), 0.03);
  border-top: var(--bs-border-width) solid var(--bs-border-color-translucent);
  border-bottom-left-radius: calc(var(--bs-border-radius) - var(--bs-border-width));
  border-bottom-right-radius: calc(var(--bs-border-radius) - var(--bs-border-width));
}

.list-group {
  display: flex;
  flex-direction: column;
  padding-left: 0;
  margin-bottom: 0;
  border-radius: var(--bs-border-radius);
}

.list-group-item {
  position: relative;
  display: block;
  padding: 0.5rem 1rem;
  color: var(--bs-body-color);
  text-decoration: none;
  background-color: var(--bs-body-bg);
  border: var(--bs-border-width) solid var(--bs-border-color);

  &:first-child {
    border-top-left-radius: inherit;
    border-top-right-radius: inherit;
  }

  &:last-child {
    border-bottom-left-radius: inherit;
    border-bottom-right-radius: inherit;
  }

  &.active {
    z-index: 2;
    color: #ffffff;
    background-color: var(--bs-primary);
    border-color: var(--bs-primary);
  }
}

.list-group-item + .list-group-item {
  border-top-width: 0;
}

.list-group-flush {
  border-radius: 0;
}

.list-group-flush > .list-group-item {
  border-width: 0 0 var(--bs-border-width);
}
EOF
)"

  atomic_write "${target_dir}/scss/06-components/_feedback.scss" "$(cat << 'EOF'
@use '../01-settings' as s;

.alert {
  position: relative;
  padding: 1rem;
  margin-bottom: 1rem;
  color: var(--bs-alert-color, inherit);
  background-color: var(--bs-alert-bg, transparent);
  border: var(--bs-border-width) solid var(--bs-alert-border-color, transparent);
  border-radius: var(--bs-border-radius);
}

@each $name, $val in s.$theme-colors {
  .alert-#{$name} {
    --bs-alert-color: var(--bs-#{$name}-text-emphasis);
    --bs-alert-bg: var(--bs-#{$name}-bg-subtle);
    --bs-alert-border-color: var(--bs-#{$name}-border-subtle);
  }
}

.badge {
  display: inline-block;
  padding: 0.35em 0.65em;
  font-size: 0.75em;
  font-weight: 700;
  line-height: 1;
  color: #ffffff;
  text-align: center;
  white-space: nowrap;
  vertical-align: baseline;
  border-radius: var(--bs-border-radius);
}

.progress {
  display: flex;
  height: 1rem;
  overflow: hidden;
  font-size: 0.75rem;
  background-color: var(--bs-secondary-bg);
  border-radius: var(--bs-border-radius);
}

.progress-bar {
  display: flex;
  flex-direction: column;
  justify-content: center;
  overflow: hidden;
  color: #ffffff;
  text-align: center;
  white-space: nowrap;
  background-color: var(--bs-primary);
  transition: width 0.6s ease;
}

@keyframes spinner-border {
  to {
    transform: rotate(360deg);
  }
}

.spinner-border {
  display: inline-block;
  width: 2rem;
  height: 2rem;
  vertical-align: -0.125em;
  border: 0.25em solid currentcolor;
  border-right-color: transparent;
  border-radius: 50%;
  animation: 0.75s linear infinite spinner-border;
}

.spinner-border-sm {
  width: 1rem;
  height: 1rem;
  border-width: 0.2em;
}

.placeholder {
  display: inline-block;
  min-height: 1em;
  vertical-align: middle;
  background-color: currentcolor;
  opacity: 0.35;
  border-radius: var(--bs-border-radius-sm);
}
EOF
)"

  atomic_write "${target_dir}/scss/06-components/_overlays.scss" "$(cat << 'EOF'
/// Minimalist Bootstrap Accordion, Toast, and Native-Dialog Modal.
.accordion-item {
  color: var(--bs-body-color);
  background-color: var(--bs-body-bg);
  border: var(--bs-border-width) solid var(--bs-border-color);

  &:first-of-type {
    border-top-left-radius: var(--bs-border-radius);
    border-top-right-radius: var(--bs-border-radius);
  }

  &:last-of-type {
    border-bottom-left-radius: var(--bs-border-radius);
    border-bottom-right-radius: var(--bs-border-radius);
  }

  &:not(:first-of-type) {
    border-top: 0;
  }
}

.accordion-summary {
  padding: 1rem 1.25rem;
  font-weight: 500;
  cursor: pointer;
  list-style: none;
  display: flex;
  justify-content: space-between;
  align-items: center;

  &::after {
    content: '+';
    font-weight: 700;
  }
}

.accordion-item[open] .accordion-summary {
  color: var(--bs-primary-text-emphasis);
  background-color: var(--bs-primary-bg-subtle);
  border-bottom: var(--bs-border-width) solid var(--bs-border-color);

  &::after {
    content: '\2212';
  }
}

.accordion-body {
  padding: 1rem 1.25rem;
}

.toast {
  width: 350px;
  max-width: 100%;
  font-size: 0.875rem;
  background-color: rgba(var(--bs-body-bg-rgb), 0.92);
  border: var(--bs-border-width) solid var(--bs-border-color-translucent);
  box-shadow: var(--bs-box-shadow);
  border-radius: var(--bs-border-radius);
}

.toast-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0.5rem 0.75rem;
  color: var(--bs-secondary-color);
  border-bottom: var(--bs-border-width) solid var(--bs-border-color-translucent);
}

.toast-body {
  padding: 0.75rem;
}

.modal-native {
  width: min(500px, 92vw);
  padding: 0;
  color: var(--bs-body-color);
  background-color: var(--bs-body-bg);
  border: var(--bs-border-width) solid var(--bs-border-color-translucent);
  border-radius: var(--bs-border-radius-lg);
  box-shadow: var(--bs-box-shadow-lg);

  &::backdrop {
    background-color: rgba(0, 0, 0, 0.5);
  }
}

.modal-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 1rem;
  border-bottom: var(--bs-border-width) solid var(--bs-border-color);
}

.modal-body {
  padding: 1rem;
}

.modal-footer {
  display: flex;
  justify-content: flex-end;
  gap: 0.5rem;
  padding: 0.75rem 1rem;
  border-top: var(--bs-border-width) solid var(--bs-border-color);
}
EOF
)"

  # 8. Layer 07: Utilities (Minimalist Bootstrap Utility API + Accessibility)
  atomic_write "${target_dir}/scss/07-utilities/_utilities.scss" "$(cat << 'EOF'
@use '../01-settings' as s;
@use '../02-tools' as t;

/// Display & Flex helpers
@each $val in (none, inline, inline-block, block, grid, flex, inline-flex) {
  .d-#{$val} {
    display: $val !important;
  }
}

.flex-row { flex-direction: row !important; }
.flex-column { flex-direction: column !important; }
.flex-wrap { flex-wrap: wrap !important; }
.justify-content-start { justify-content: flex-start !important; }
.justify-content-center { justify-content: center !important; }
.justify-content-between { justify-content: space-between !important; }
.justify-content-end { justify-content: flex-end !important; }
.align-items-center { align-items: center !important; }
.align-items-start { align-items: flex-start !important; }

.hstack {
  display: flex;
  flex-direction: row;
  align-items: center;
  align-self: stretch;
}

.vstack {
  display: flex;
  flex: 1 1 auto;
  flex-direction: column;
  align-self: stretch;
}

/// Spacing & Gap utilities (0-5)
@each $k, $v in s.$spacers {
  .m-#{$k} { margin: $v !important; }
  .mt-#{$k} { margin-top: $v !important; }
  .mb-#{$k} { margin-bottom: $v !important; }
  .ms-#{$k} { margin-left: $v !important; }
  .me-#{$k} { margin-right: $v !important; }
  .mx-#{$k} { margin-inline: $v !important; }
  .my-#{$k} { margin-block: $v !important; }
  .p-#{$k} { padding: $v !important; }
  .pt-#{$k} { padding-top: $v !important; }
  .pb-#{$k} { padding-bottom: $v !important; }
  .px-#{$k} { padding-inline: $v !important; }
  .py-#{$k} { padding-block: $v !important; }
  .gap-#{$k} { gap: $v !important; }
}

.mx-auto { margin-inline: auto !important; }
.ms-auto { margin-left: auto !important; }

/// Sizing, Borders, Radii & Shadows
.w-25 { width: 25% !important; }
.w-50 { width: 50% !important; }
.w-75 { width: 75% !important; }
.w-100 { width: 100% !important; }
.border { border: var(--bs-border-width) var(--bs-border-style) var(--bs-border-color) !important; }
.border-bottom { border-bottom: var(--bs-border-width) var(--bs-border-style) var(--bs-border-color) !important; }
.border-top { border-top: var(--bs-border-width) var(--bs-border-style) var(--bs-border-color) !important; }
.rounded { border-radius: var(--bs-border-radius) !important; }
.rounded-pill { border-radius: var(--bs-border-radius-pill) !important; }
.rounded-circle { border-radius: 50% !important; }
.shadow-sm { box-shadow: var(--bs-box-shadow-sm) !important; }
.shadow { box-shadow: var(--bs-box-shadow) !important; }
.shadow-lg { box-shadow: var(--bs-box-shadow-lg) !important; }

/// Semantic Text & Background Utilities
@each $name, $val in s.$theme-colors {
  $fg: t.contrast-text($val);

  .text-#{$name} {
    color: var(--bs-#{$name}) !important;
  }

  .bg-#{$name} {
    background-color: var(--bs-#{$name}) !important;
  }

  .bg-#{$name}-subtle {
    background-color: var(--bs-#{$name}-bg-subtle) !important;
  }

  .text-bg-#{$name} {
    color: #{$fg} !important;
    background-color: var(--bs-#{$name}) !important;
  }
}

.bg-body-tertiary { background-color: var(--bs-tertiary-bg) !important; }
.bg-body-secondary { background-color: var(--bs-secondary-bg) !important; }

.text-body-secondary,
.text-muted { color: var(--bs-secondary-color) !important; }

/// Typography Utilities
.fw-light { font-weight: 300 !important; }
.fw-normal { font-weight: 400 !important; }
.fw-semibold { font-weight: 600 !important; }
.fw-bold { font-weight: 700 !important; }
.text-start { text-align: left !important; }
.text-center { text-align: center !important; }
.text-end { text-align: right !important; }
.text-decoration-none { text-decoration: none !important; }

.text-truncate {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

/// Accessibility Utilities
.visually-hidden {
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
    z-index: 1100;
    padding: 0.5rem 1rem;
    color: #ffffff;
    background-color: var(--bs-primary);
    border-radius: var(--bs-border-radius);
  }
}
EOF
)"

  # 9. Entry Points
  atomic_write "${target_dir}/scss/main.scss" "$(render_main_scss "${target_dir}/components.manifest")"

  atomic_write "${target_dir}/scss/styleguide.scss" "$(cat << 'EOF'
.sg-toolbar {
  position: sticky;
  top: 0;
  z-index: 1030;
  padding: 0.5rem 1rem;
  background-color: #212529;
  color: #f8f9fa;
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: center;
  gap: 0.75rem;
  font-size: 0.875rem;
}

.sg-grid-box {
  padding: 0.5rem;
  background-color: var(--bs-primary-bg-subtle);
  border: 1px solid var(--bs-primary-border-subtle);
  color: var(--bs-primary-text-emphasis);
  border-radius: var(--bs-border-radius-sm);
  text-align: center;
  font-family: var(--bs-font-monospace);
  font-size: 0.8rem;
}
EOF
)"

  # 10. Stylelint Config (Enforces Notebook Sass Standards + Bootstrap --bs-*-rgb compatibility)
  atomic_write "${target_dir}/.stylelintrc.json" "$(cat << 'EOF'
{
  "extends": ["stylelint-config-standard-scss"],
  "rules": {
    "max-nesting-depth": [2, { "ignore": ["pseudo-classes", "blockless-at-rules"] }],
    "selector-max-id": 0,
    "selector-max-compound-selectors": 3,
    "at-rule-disallowed-list": ["extend", "import"],
    "no-descending-specificity": null,
    "color-function-notation": null,
    "alpha-value-notation": null,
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

  # 11. Complete Bootstrap-Inspired Minimalist Kitchen Sink (index.html)
  atomic_write "${target_dir}/index.html" "$(cat << 'EOF'
<!DOCTYPE html>
<html lang="en" data-bs-theme="light">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>XYZ Labs — Minimalist Bootstrap-Inspired SCSS</title>
  <link id="theme-stylesheet" rel="stylesheet" href="dist/current/main.css" />
  <link rel="stylesheet" href="dist/current/styleguide.css" />
</head>
<body>
  <a href="#main-content" class="u-skip-link">Skip to main content</a>

  <!-- Live Token & Theme Lab -->
  <aside class="sg-toolbar" aria-label="Live token lab">
    <strong>XYZ Bootstrap Lab:</strong>
    <label>Primary <input type="color" value="#0d6efd" oninput="setToken('--bs-primary', this.value)" /></label>
    <label>Radius <input type="range" min="0" max="1.25" step="0.125" value="0.375" oninput="setToken('--bs-border-radius', this.value + 'rem')" /></label>
    <button type="button" class="btn btn-sm btn-outline-light" onclick="toggleTheme()">Toggle Light / Dark</button>
    <span id="active-theme-label">Theme: <code>core</code></span>
  </aside>

  <!-- Navbar -->
  <nav class="navbar bg-body-tertiary border-bottom mb-4" aria-label="Primary">
    <div class="container">
      <a class="navbar-brand" href="#">XYZ Labs</a>
      <ul class="navbar-nav">
        <li><a class="nav-link" href="#grid">Grid</a></li>
        <li><a class="nav-link" href="#buttons">Buttons</a></li>
        <li><a class="nav-link" href="#forms">Forms</a></li>
        <li><a class="nav-link" href="#cards">Cards</a></li>
        <li><a class="nav-link" href="#feedback">Feedback</a></li>
      </ul>
    </div>
  </nav>

  <main id="main-content" class="container pb-5">

    <!-- 1. Typography & Breadcrumb -->
    <section class="mb-5">
      <nav aria-label="breadcrumb">
        <ol class="breadcrumb">
          <li class="breadcrumb-item"><a href="#">XYZ Labs</a></li>
          <li class="breadcrumb-item"><a href="#">Design System</a></li>
          <li class="breadcrumb-item active" aria-current="page">Bootstrap Minimal Core</li>
        </ol>
      </nav>
      <h1 class="display-5 fw-semibold">Minimalist Modular Bootstrap</h1>
      <p class="lead text-body-secondary">
        All the familiar Bootstrap v5.3 classes, tokens, and <code>[data-bs-theme]</code> dark mode—rebuilt in clean, opt-in ITCSS SCSS.
      </p>
      <div class="d-flex flex-wrap gap-2 mt-3">
        <span class="badge text-bg-primary">Primary</span>
        <span class="badge text-bg-secondary">Secondary</span>
        <span class="badge text-bg-success">Success</span>
        <span class="badge text-bg-info">Info</span>
        <span class="badge text-bg-warning">Warning</span>
        <span class="badge text-bg-danger">Danger</span>
        <span class="badge rounded-pill text-bg-dark">Pill Badge</span>
      </div>
    </section>

    <!-- 2. 12-Column Responsive Grid -->
    <section id="grid" class="mb-5">
      <h2 class="h4 border-bottom pb-2 mb-3">12-Column Responsive Grid</h2>
      <div class="row g-3 mb-3">
        <div class="col-12 col-md-4"><div class="sg-grid-box">.col-12 .col-md-4</div></div>
        <div class="col-12 col-md-4"><div class="sg-grid-box">.col-12 .col-md-4</div></div>
        <div class="col-12 col-md-4"><div class="sg-grid-box">.col-12 .col-md-4</div></div>
      </div>
      <div class="row g-3">
        <div class="col-12 col-lg-8"><div class="sg-grid-box">.col-12 .col-lg-8</div></div>
        <div class="col-12 col-lg-4"><div class="sg-grid-box">.col-12 .col-lg-4</div></div>
      </div>
    </section>

    <!-- 3. Buttons & Button Groups -->
    <section id="buttons" class="mb-5">
      <h2 class="h4 border-bottom pb-2 mb-3">Buttons &amp; Groups</h2>
      <div class="d-flex flex-wrap gap-2 mb-3">
        <button type="button" class="btn btn-primary">Primary</button>
        <button type="button" class="btn btn-secondary">Secondary</button>
        <button type="button" class="btn btn-success">Success</button>
        <button type="button" class="btn btn-danger">Danger</button>
        <button type="button" class="btn btn-warning">Warning</button>
        <button type="button" class="btn btn-info">Info</button>
        <button type="button" class="btn btn-dark">Dark</button>
        <button type="button" class="btn btn-link">Link</button>
      </div>
      <div class="d-flex flex-wrap gap-2 mb-3">
        <button type="button" class="btn btn-outline-primary">Outline Primary</button>
        <button type="button" class="btn btn-outline-secondary">Outline Secondary</button>
        <button type="button" class="btn btn-primary btn-sm">Small</button>
        <button type="button" class="btn btn-primary btn-lg">Large</button>
        <button type="button" class="btn btn-primary" disabled>Disabled</button>
      </div>
      <div class="btn-group" role="group" aria-label="Segmented group">
        <button type="button" class="btn btn-outline-primary">Left</button>
        <button type="button" class="btn btn-primary">Center</button>
        <button type="button" class="btn btn-outline-primary">Right</button>
      </div>
    </section>

    <!-- 4. Navs, Cards & List Groups -->
    <section id="cards" class="mb-5">
      <h2 class="h4 border-bottom pb-2 mb-3">Navs, Cards &amp; List Groups</h2>
      <ul class="nav nav-tabs mb-3">
        <li class="nav-item"><a class="nav-link active" href="#cards">Overview</a></li>
        <li class="nav-item"><a class="nav-link" href="#cards">Tokens</a></li>
        <li class="nav-item"><a class="nav-link disabled" href="#cards">Disabled</a></li>
      </ul>
      <div class="row g-4">
        <div class="col-12 col-md-6">
          <div class="card shadow-sm">
            <div class="card-header fw-semibold">Featured Card</div>
            <div class="card-body">
              <h3 class="h5 card-title">Minimalist Modular UI</h3>
              <p class="card-subtitle">Subtitle in secondary tone</p>
              <p class="card-text">Cards automatically adapt surfaces and borders between light and dark themes.</p>
              <button type="button" class="btn btn-primary btn-sm" onclick="document.getElementById('demo-modal').showModal()">Open Modal</button>
            </div>
            <div class="card-footer text-body-secondary small">Updated via dist/current</div>
          </div>
        </div>
        <div class="col-12 col-md-6">
          <ul class="list-group">
            <li class="list-group-item active">Active List Group Item</li>
            <li class="list-group-item d-flex justify-content-between align-items-center">
              Components Manifest <span class="badge rounded-pill text-bg-primary">7</span>
            </li>
            <li class="list-group-item">BSFD 6-Gate Compliance Suite</li>
          </ul>
        </div>
      </div>
    </section>

    <!-- 5. Forms (with Law 2 Explicit State Validation) -->
    <section id="forms" class="mb-5">
      <h2 class="h4 border-bottom pb-2 mb-3">Forms &amp; Validation</h2>
      <form id="demo-form" class="row g-3" novalidate>
        <div id="fsm-col" class="col-12 col-md-6" data-state="idle">
          <label for="project-slug" class="form-label">Client Theme Slug</label>
          <div class="input-group">
            <span class="input-group-text">themes/</span>
            <input type="text" class="form-control" id="project-slug" placeholder="emerald-studio" />
          </div>
          <div id="fsm-msg" class="form-text">State: <code>idle</code> (min 3 characters).</div>
        </div>
        <div class="col-12 col-md-6">
          <label for="tier-select" class="form-label">Preset</label>
          <select id="tier-select" class="form-select">
            <option>Core Default</option>
            <option>Emerald Studio</option>
            <option>Mono Ink</option>
          </select>
        </div>
        <div class="col-12">
          <div class="form-check form-check-inline">
            <input class="form-check-input" type="checkbox" id="chk-1" checked />
            <label class="form-check-label" for="chk-1">Enable dark mode tokens</label>
          </div>
          <div class="form-check form-check-inline">
            <input class="form-check-input" type="radio" name="opt" id="rad-1" checked />
            <label class="form-check-label" for="rad-1">Minimal</label>
          </div>
        </div>
        <div class="col-12">
          <button type="submit" class="btn btn-primary">Validate Form</button>
        </div>
      </form>
    </section>

    <!-- 6. Tables -->
    <section class="mb-5">
      <h2 class="h4 border-bottom pb-2 mb-3">Tables</h2>
      <div class="table-responsive">
        <table class="table table-striped table-hover table-bordered">
          <thead>
            <tr><th>Layer</th><th>Folder</th><th>Role</th></tr>
          </thead>
          <tbody>
            <tr><td>01–02</td><td><code>01-settings/</code>, <code>02-tools/</code></td><td>Zero-output Sass maps &amp; guards</td></tr>
            <tr><td>05</td><td><code>05-objects/</code></td><td>12-column responsive Flex Grid</td></tr>
            <tr><td>06</td><td><code>06-components/</code></td><td>Manifest-driven modular UI</td></tr>
          </tbody>
        </table>
      </div>
    </section>

    <!-- 7. Alerts, Progress, Spinners, Accordion, Toast & Pagination -->
    <section id="feedback" class="mb-5">
      <h2 class="h4 border-bottom pb-2 mb-3">Alerts, Progress, Accordion &amp; Pagination</h2>
      <div class="alert alert-primary"><strong>Primary Alert:</strong> Subtle surface with automatic dark-mode emphasis.</div>
      <div class="alert alert-success"><strong>Success Alert:</strong> All 6 BSFD compliance gates passed.</div>
      <div class="alert alert-danger"><strong>Danger Alert:</strong> Invalid tokens fail loudly at compile time.</div>

      <div class="progress mb-3" role="progressbar" aria-valuenow="65" aria-valuemin="0" aria-valuemax="100">
        <div class="progress-bar" style="width: 65%;">65%</div>
      </div>

      <div class="d-flex align-items-center gap-3 mb-4">
        <div class="spinner-border text-primary" role="status"><span class="visually-hidden">Loading...</span></div>
        <div class="spinner-border spinner-border-sm text-secondary" role="status"></div>
        <span class="placeholder w-25"></span>
      </div>

      <div class="mb-4">
        <details class="accordion-item" open>
          <summary class="accordion-summary">Accordion Item #1 (Zero-JS Native &lt;details&gt;)</summary>
          <div class="accordion-body">Styled with Bootstrap v5.3 subtle active colors and clean borders.</div>
        </details>
        <details class="accordion-item">
          <summary class="accordion-summary">Accordion Item #2</summary>
          <div class="accordion-body">Add or remove any component via <code>components.manifest</code>.</div>
        </details>
      </div>

      <div class="toast mb-4" role="status">
        <div class="toast-header">
          <strong class="me-auto">XYZ Build</strong>
          <small>just now</small>
        </div>
        <div class="toast-body">Atomic release swapped to <code>dist/current/main.css</code>.</div>
      </div>

      <nav aria-label="Page navigation">
        <ul class="pagination">
          <li class="page-item"><a class="page-link" href="#feedback">Previous</a></li>
          <li class="page-item active"><a class="page-link" href="#feedback">1</a></li>
          <li class="page-item"><a class="page-link" href="#feedback">2</a></li>
          <li class="page-item"><a class="page-link" href="#feedback">Next</a></li>
        </ul>
      </nav>
    </section>

  </main>

  <!-- Native Modal Dialog -->
  <dialog id="demo-modal" class="modal-native">
    <div class="modal-header">
      <h3 class="h5 m-0">Native Modal Dialog</h3>
      <button type="button" class="btn-close" aria-label="Close" onclick="document.getElementById('demo-modal').close()"></button>
    </div>
    <div class="modal-body">
      <p class="mb-0">Zero-dependency modal styled with Bootstrap v5.3 tokens and native <code>::backdrop</code>.</p>
    </div>
    <div class="modal-footer">
      <button type="button" class="btn btn-secondary btn-sm" onclick="document.getElementById('demo-modal').close()">Close</button>
      <button type="button" class="btn btn-primary btn-sm" onclick="document.getElementById('demo-modal').close()">Save changes</button>
    </div>
  </dialog>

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

    function toggleTheme() {
      const html = document.documentElement;
      const next = html.getAttribute('data-bs-theme') === 'dark' ? 'light' : 'dark';
      html.setAttribute('data-bs-theme', next);
    }

    const fsmCol = document.getElementById('fsm-col');
    const slugInput = document.getElementById('project-slug');
    const fsmMsg = document.getElementById('fsm-msg');
    document.getElementById('demo-form').addEventListener('submit', (e) => {
      e.preventDefault();
      if (slugInput.value.trim().length < 3) {
        fsmCol.setAttribute('data-state', 'error');
        fsmMsg.className = 'invalid-feedback';
        fsmMsg.innerHTML = 'State: <code>error</code> — Must be at least 3 characters.';
        return;
      }
      fsmCol.setAttribute('data-state', 'success');
      fsmMsg.className = 'valid-feedback';
      fsmMsg.innerHTML = 'State: <code>success</code> — Boundary check passed.';
    });
  </script>
</body>
</html>
EOF
)"

  # 12. Automated 6-Gate Compliance, Bootstrap Core, Component & Theme Suite
  atomic_write "${target_dir}/scripts/test-framework.mjs" "$(cat << 'EOF'
import { execSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { cpSync, mkdirSync, mkdtempSync, readFileSync, rmSync, existsSync, symlinkSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import * as sass from 'sass';

const projectRoot = resolve(process.cwd());
const generatorScript = process.env.XYZ_GENERATOR_SCRIPT;

console.log('🛡️  Running XYZ Labs Bootstrap-SCSS 6-Gate BSFD Compliance Suite...\n');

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
  sass.compileString(`@use 'scss/02-tools' as t; .x { color: t.theme-color('does-not-exist'); }`, {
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

// GATE 4: Law 4 — Deterministic & Atomic Build + Bootstrap Core Selector Verification
const hashFile = (p) => createHash('sha256').update(readFileSync(p)).digest('hex');
execSync(`bash "${generatorScript}" build "${projectRoot}"`, { stdio: 'pipe' });
const cssPath = join(projectRoot, 'dist/current/main.css');
if (!existsSync(cssPath)) {
  throw new Error('GATE 4 FAILED: dist/current/main.css missing after atomic swap.');
}
const compiledMain = readFileSync(cssPath, 'utf8');
for (const expected of ['.container', '.col-md-6', '.btn-primary', '.form-control', '.card', '.alert-primary', '.d-flex', '[data-bs-theme=dark]']) {
  if (!compiledMain.includes(expected)) {
    throw new Error(`GATE 4 FAILED: Expected Bootstrap-inspired selector "${expected}" missing from main.css.`);
  }
}
const hash1 = hashFile(cssPath);
execSync(`bash "${generatorScript}" build "${projectRoot}"`, { stdio: 'pipe' });
const hash2 = hashFile(cssPath);
if (hash1 !== hash2) {
  throw new Error(`GATE 4 FAILED (Determinism): Build hashes drifted (${hash1} vs ${hash2}).`);
}
console.log(`✅ Gate 4 PASSED: Bootstrap core verified, atomic dist/current swap deterministic (sha256:${hash1.slice(0, 12)}).`);

// GATES 5 & 6: Isolated Sandbox Proof for Component + Client Theme Extensibility
const sandbox = mkdtempSync(join(tmpdir(), 'xyz-bs-proof-'));
try {
  cpSync(projectRoot, sandbox, {
    recursive: true,
    filter: (src) => !src.includes('node_modules') && !src.includes('/dist'),
  });
  symlinkSync(join(projectRoot, 'node_modules'), join(sandbox, 'node_modules'));
  mkdirSync(join(sandbox, 'dist/releases'), { recursive: true });

  // GATE 5: Component Extensibility ("hero")
  execSync(`bash "${generatorScript}" add-component hero "${sandbox}" --dry-run`, { stdio: 'pipe' });
  if (existsSync(join(sandbox, 'scss/06-components/_hero.scss'))) {
    throw new Error('GATE 5a FAILED (Law 3): add-component --dry-run mutated disk!');
  }

  execSync(`bash "${generatorScript}" add-component hero "${sandbox}"`, { stdio: 'pipe' });
  const mainAfterFirst = readFileSync(join(sandbox, 'scss/main.scss'), 'utf8');
  if (!mainAfterFirst.includes("@use '06-components/hero';")) {
    throw new Error('GATE 5b FAILED: hero was not registered in scss/main.scss.');
  }
  execSync('npx stylelint "scss/**/*.scss"', { cwd: sandbox, stdio: 'pipe' });
  execSync(`bash "${generatorScript}" build "${sandbox}"`, { stdio: 'pipe' });
  if (!readFileSync(join(sandbox, 'dist/current/main.css'), 'utf8').includes('.xyz-hero')) {
    throw new Error('GATE 5b FAILED: .xyz-hero missing from compiled dist/current/main.css.');
  }

  execSync(`bash "${generatorScript}" add-component hero "${sandbox}"`, { stdio: 'pipe' });
  if (readFileSync(join(sandbox, 'scss/main.scss'), 'utf8') !== mainAfterFirst) {
    throw new Error('GATE 5c FAILED (Law 4): Re-running add-component was not idempotent.');
  }
  console.log('✅ Gate 5 PASSED: Component extensibility proven — add-component "hero" all GREEN!');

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

  execSync(`bash "${generatorScript}" add-theme acme "${sandbox}" --primary=#0f766e --secondary=#475569 --dry-run`, { stdio: 'pipe' });
  if (existsSync(join(sandbox, 'scss/themes/acme.scss'))) {
    throw new Error('GATE 6b FAILED (Law 3): add-theme --dry-run mutated disk!');
  }

  execSync(`bash "${generatorScript}" add-theme acme "${sandbox}" --primary=#0f766e --secondary=#475569 --radius=0.5rem`, { stdio: 'pipe' });
  execSync('npx stylelint "scss/**/*.scss"', { cwd: sandbox, stdio: 'pipe' });
  execSync(`bash "${generatorScript}" build "${sandbox}"`, { stdio: 'pipe' });

  const themeCssPath = join(sandbox, 'dist/current/themes/acme.css');
  if (!existsSync(themeCssPath)) {
    throw new Error('GATE 6c FAILED: dist/current/themes/acme.css was not compiled.');
  }
  const themeCss = readFileSync(themeCssPath, 'utf8');
  if (!/--bs-primary:\s*#0f766e/i.test(themeCss) || !/--bs-danger:\s*#dc3545/i.test(themeCss)) {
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

console.log('\n🎉 ALL 6 GATES GREEN — Minimalist Bootstrap-inspired SCSS framework verified.');
EOF
)"

  # 13. Deterministic package.json & Node 20+ pinned dependencies
  if [[ ! -f "${target_dir}/package.json" ]]; then
    atomic_write "${target_dir}/package.json" "$(cat << 'EOF'
{
  "name": "xyz-labs-bootstrap-scss",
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
  echo "✨ XYZ Labs Minimalist Bootstrap SCSS ready at: ${target_dir}"
  echo "   Open ${target_dir}/index.html (or ?theme=<name>) to inspect all components."
}

# ==============================================================================
# COMMAND: build [target_dir] [--dry-run]
# ==============================================================================
cmd_build() {
  local target_dir="${1:-./xyz-bootstrap}"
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
  local target_dir="${2:-./xyz-bootstrap}"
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
.xyz-${comp_name} {
  padding: 1rem;
  color: var(--bs-body-color);
  background-color: var(--bs-tertiary-bg);
  border: var(--bs-border-width) solid var(--bs-border-color);
  border-radius: var(--bs-border-radius);
}

.xyz-${comp_name}[data-state='active'] {
  color: var(--bs-primary-text-emphasis);
  background-color: var(--bs-primary-bg-subtle);
  border-color: var(--bs-primary-border-subtle);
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
# COMMAND: add-theme <name> [target_dir] [--primary=#hex] [--secondary=#hex] [--dark=#hex] [--radius=0.375rem] [--dry-run]
# ==============================================================================
cmd_add_theme() {
  local theme_name="${1:-}"
  local target_dir="${2:-./xyz-bootstrap}"
  local primary="${3:-#0d6efd}"
  local secondary="${4:-#6c757d}"
  local dark="${5:-#212529}"
  local radius="${6:-0.375rem}"
  local dry_run="${7:-no}"

  transition_state "VALIDATING"
  validate_theme_name "$theme_name"
  validate_target_path "$target_dir"
  validate_hex_color "primary color" "$primary"
  validate_hex_color "secondary color" "$secondary"
  validate_hex_color "dark color" "$dark"
  validate_radius "$radius"

  primary="${primary,,}"
  secondary="${secondary,,}"
  dark="${dark,,}"
  [[ "$radius" =~ ^0(\.0+)?(rem|px|em)$ ]] && radius="0"

  [[ -f "${target_dir}/scss/main.scss" ]] || {
    echo "❌ Boundary Check Failed: ${target_dir}/scss/main.scss not found. Run init first." >&2
    exit 1
  }

  local theme_file="${target_dir}/scss/themes/${theme_name}.scss"

  if [[ "$dry_run" == "yes" ]]; then
    echo "🧼 [DRY-RUN] Pure decision checks passed for theme '${theme_name}'."
    echo "   Would create: ${theme_file}"
    echo "   Tokens: primary=${primary}, secondary=${secondary}, dark=${dark}, border-radius=${radius}"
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
  \$theme-color-overrides: (
    'primary': ${primary},
    'secondary': ${secondary},
    'dark': ${dark},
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
# COMMAND: test [target_dir]
# ==============================================================================
cmd_test() {
  local target_dir="${1:-./xyz-bootstrap}"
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
OPT_PRIMARY="#0d6efd"
OPT_SECONDARY="#6c757d"
OPT_DARK="#212529"
OPT_RADIUS="0.375rem"
ARGS=()

for arg in "$@"; do
  case "$arg" in
    --dry-run)      DRY_RUN="yes" ;;
    --primary=*)    OPT_PRIMARY="${arg#*=}" ;;
    --secondary=*)  OPT_SECONDARY="${arg#*=}" ;;
    --dark=*)       OPT_DARK="${arg#*=}" ;;
    --radius=*)     OPT_RADIUS="${arg#*=}" ;;
    *)              ARGS+=("$arg") ;;
  esac
done

case "$COMMAND" in
  init)          cmd_init "${ARGS[0]:-./xyz-bootstrap}" "$DRY_RUN" ;;
  build)         cmd_build "${ARGS[0]:-./xyz-bootstrap}" "$DRY_RUN" ;;
  add-component) cmd_add_component "${ARGS[0]:-}" "${ARGS[1]:-./xyz-bootstrap}" "$DRY_RUN" ;;
  add-theme)     cmd_add_theme "${ARGS[0]:-}" "${ARGS[1]:-./xyz-bootstrap}" "$OPT_PRIMARY" "$OPT_SECONDARY" "$OPT_DARK" "$OPT_RADIUS" "$DRY_RUN" ;;
  test)          cmd_test "${ARGS[0]:-./xyz-bootstrap}" ;;
  *)
    echo "Usage:"
    echo "  $0 init [target_dir] [--dry-run]"
    echo "  $0 build [target_dir] [--dry-run]"
    echo "  $0 add-component <name> [target_dir] [--dry-run]"
    echo "  $0 add-theme <name> [target_dir] [--primary=#hex] [--secondary=#hex] [--dark=#hex] [--radius=0.375rem] [--dry-run]"
    echo "  $0 test [target_dir]"
    exit 1
    ;;
esac