#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# XYZ Labs Bootstrap 5.3 SCSS Framework Generator & Theme Studio
# Locked Default Themes: core, emerald-studio, mono-ink
# ==============================================================================

SCRIPT_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"

write_file() {
  local dest="$1"
  local content="$2"
  mkdir -p "$(dirname "$dest")"
  local tmp="${dest}.tmp.$$"
  printf '%s\n' "$content" > "$tmp"
  if [[ -f "$dest" ]] && cmp -s "$tmp" "$dest"; then
    rm -f "$tmp"
    return 0
  fi
  mv -f "$tmp" "$dest"
}

normalize_radius() {
  local r="$1"
  if [[ "$r" =~ ^0(\.0+)?(rem|px|em)$ ]]; then echo "0"; else echo "$r"; fi
}

render_main_scss() {
  local manifest_file="$1"
  cat << 'EOF'
// AUTO-GENERATED from components.manifest.
// 01-settings & 02-tools are output-free and loaded locally via @use.

@use '03-generic/reboot';
@use '04-elements/root';
@use '04-elements/typography';
@use '05-objects/containers';
@use '05-objects/grid';
EOF
  while IFS= read -r comp; do
    [[ -z "$comp" || "$comp" =~ ^# ]] && continue
    printf "@use '06-components/%s';\n" "$comp"
  done < "$manifest_file"
  cat << 'EOF'
@use '07-utilities/utilities';
EOF
}

write_core_tokens() {
  local dir="$1"
  local primary="${2:-#0d6efd}"
  local secondary="${3:-#6c757d}"
  local dark="${4:-#212529}"
  local radius
  radius="$(normalize_radius "${5:-0.375rem}")"

  primary="${primary,,}"
  secondary="${secondary,,}"
  dark="${dark,,}"

  write_file "${dir}/scss/01-settings/_colors.scss" "$(cat << EOF
@use 'sass:map';

/// Bootstrap 5.3 semantic theme palette.
\$_default-theme-colors: (
  'primary': ${primary},
  'secondary': ${secondary},
  'success': #198754,
  'info': #0dcaf0,
  'warning': #ffc107,
  'danger': #dc3545,
  'light': #f8f9fa,
  'dark': ${dark},
);

/// Partial overrides for client themes.
\$theme-color-overrides: () !default;

/// Resolved semantic theme colors.
\$theme-colors: map.merge(\$_default-theme-colors, \$theme-color-overrides) !default;

/// Neutral gray scale.
\$grays: (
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

/// Core accent tokens.
\$base-colors: (
  'white': #ffffff,
  'black': #000000,
  'code': #d63384,
  'code-dark': #e685b5,
  'highlight-bg': #fff3cd,
  'highlight-bg-dark': #664d03,
) !default;
EOF
)"

  write_file "${dir}/scss/01-settings/_layout.scss" "$(cat << EOF
@use 'sass:map';

/// Bootstrap 5.3 mobile-first breakpoints.
\$breakpoints: ('sm': 576px, 'md': 768px, 'lg': 992px, 'xl': 1200px, 'xxl': 1400px) !default;

/// Container max-widths per breakpoint.
\$container-max-widths: ('sm': 540px, 'md': 720px, 'lg': 960px, 'xl': 1140px, 'xxl': 1320px) !default;

/// Bootstrap spacing scale (0-5).
\$spacers: ('0': 0, '1': 0.25rem, '2': 0.5rem, '3': 1rem, '4': 1.5rem, '5': 3rem) !default;

/// Default layout and radius tokens.
\$_default-layout: (
  'gutter-x': 1.5rem,
  'border-width': 1px,
  'border-radius': ${radius},
  'border-radius-sm': 0.25rem,
  'border-radius-lg': 0.5rem,
  'border-radius-xl': 1rem,
  'border-radius-pill': 50rem,
  'focus-ring-width': 0.25rem,
);

/// Partial layout overrides for client themes.
\$layout-overrides: () !default;

/// Resolved layout tokens.
\$layout: map.merge(\$_default-layout, \$layout-overrides) !default;
EOF
)"
}

write_theme_scss() {
  local dir="$1"
  local name="$2"
  local primary="${3,,}"
  local secondary="${4,,}"
  local dark="${5,,}"
  local radius
  radius="$(normalize_radius "$6")"

  write_file "${dir}/scss/themes/${name}.scss" "$(cat << EOF
// Theme Override: ${name}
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
}

# ==============================================================================
# COMMAND: init [dir]
# ==============================================================================
cmd_init() {
  local dir="${1:-./xyz-bootstrap}"
  command -v node >/dev/null 2>&1 || { echo "❌ node is required." >&2; exit 1; }
  command -v npm >/dev/null 2>&1 || { echo "❌ npm is required." >&2; exit 1; }

  echo "🚀 Initializing XYZ Labs Bootstrap 5.3 Theme Studio at ${dir}..."
  mkdir -p "${dir}"/{scss/{01-settings,02-tools,03-generic,04-elements,05-objects,06-components,07-utilities,themes},presets,dist/release/builds,scripts}

  if [[ ! -f "${dir}/components.manifest" ]]; then
    write_file "${dir}/components.manifest" "$(cat << 'EOF'
# Active Layer 06 Bootstrap 5.3 Components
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

  if [[ ! -f "${dir}/themes.manifest" ]]; then
    write_file "${dir}/themes.manifest" "$(cat << 'EOF'
# Registered Client Themes (core is always main.css)
emerald-studio
mono-ink
EOF
)"
  fi

  # Layer 01: Settings
  write_core_tokens "$dir" "#0d6efd" "#6c757d" "#212529" "0.375rem"

  write_file "${dir}/scss/01-settings/_typography.scss" "$(cat << 'EOF'
/// Clean system font stacks matching Bootstrap 5.3.
$font-families: (
  'sans': (system-ui, -apple-system, 'Segoe UI', 'Roboto', 'Helvetica Neue', 'Arial', sans-serif),
  'mono': ('SFMono-Regular', 'Menlo', 'Monaco', 'Consolas', 'Courier New', monospace),
) !default;

/// Heading & display scales.
$heading-sizes: ('1': 2.5rem, '2': 2rem, '3': 1.75rem, '4': 1.5rem, '5': 1.25rem, '6': 1rem) !default;
$display-sizes: ('1': 5rem, '2': 4.5rem, '3': 4rem, '4': 3.5rem, '5': 3rem, '6': 2.5rem) !default;
EOF
)"

  write_file "${dir}/scss/01-settings/_index.scss" "$(cat << 'EOF'
@forward 'colors';
@forward 'typography';
@forward 'layout';
EOF
)"

  # Layer 02: Tools
  write_file "${dir}/scss/02-tools/_validation.scss" "$(cat << 'EOF'
@use 'sass:map';

@function assert-map-key($map, $key, $map-name) {
  @if not map.has-key($map, $key) {
    @error 'XYZ Labs SCSS Error: Key "#{$key}" not found in $#{$map-name}.';
  }

  @return map.get($map, $key);
}
EOF
)"

  write_file "${dir}/scss/02-tools/_functions.scss" "$(cat << 'EOF'
@use 'sass:color';
@use 'sass:math';
@use '../01-settings' as s;
@use 'validation' as v;

@function theme-color($key) { @return v.assert-map-key(s.$theme-colors, $key, 'theme-colors'); }
@function gray($key) { @return v.assert-map-key(s.$grays, $key, 'grays'); }
@function layout($key) { @return v.assert-map-key(s.$layout, $key, 'layout'); }
@function tint($c, $w) { @return color.mix(#ffffff, $c, $w); }
@function shade($c, $w) { @return color.mix(#000000, $c, $w); }

@function rgb-channels($c) {
  $r: math.round(color.channel($c, 'red', $space: rgb));
  $g: math.round(color.channel($c, 'green', $space: rgb));
  $b: math.round(color.channel($c, 'blue', $space: rgb));

  @return #{$r}, #{$g}, #{$b};
}

@function contrast-text($c) {
  @if color.channel($c, 'lightness', $space: hsl) > 58% {
    @return #000000;
  }

  @return #ffffff;
}
EOF
)"

  write_file "${dir}/scss/02-tools/_mixins.scss" "$(cat << 'EOF'
@use '../01-settings' as s;
@use 'validation' as v;

@mixin above($bp) {
  $w: v.assert-map-key(s.$breakpoints, $bp, 'breakpoints');

  @media (min-width: #{$w}) { @content; }
}

@mixin focus-ring {
  &:focus-visible {
    outline: 0;
    box-shadow: 0 0 0 var(--bs-focus-ring-width) var(--bs-focus-ring-color);
  }
}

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

  write_file "${dir}/scss/02-tools/_index.scss" "$(cat << 'EOF'
@forward 'functions';
@forward 'mixins';
EOF
)"

  # Layer 03: Generic (Reboot)
  write_file "${dir}/scss/03-generic/_reboot.scss" "$(cat << 'EOF'
*,
*::before,
*::after { box-sizing: border-box; }

@media (prefers-reduced-motion: no-preference) {
  :root { scroll-behavior: smooth; }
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

p { margin-top: 0; margin-bottom: 1rem; }
ol,
ul { padding-left: 2rem; margin-top: 0; margin-bottom: 1rem; }
b,
strong { font-weight: bolder; }
small,
.small { font-size: 0.875em; }

a {
  color: rgba(var(--bs-link-color-rgb), var(--bs-link-opacity, 1));
  text-decoration: underline;

  &:hover { color: rgba(var(--bs-link-hover-color-rgb), var(--bs-link-opacity, 1)); }
}

code,
kbd,
pre { font-family: var(--bs-font-monospace); font-size: 0.875em; }

code { color: var(--bs-code-color); overflow-wrap: break-word; }

table { caption-side: bottom; border-collapse: collapse; }
th { text-align: inherit; }
label { display: inline-block; }

button,
input,
select,
textarea { margin: 0; font-family: inherit; font-size: inherit; line-height: inherit; }

[hidden] { display: none !important; }
EOF
)"

  # Layer 04: Elements (:root Light/Dark Token Bridge + Typography)
  write_file "${dir}/scss/04-elements/_root.scss" "$(cat << 'EOF'
@use 'sass:map';
@use '../01-settings' as s;
@use '../02-tools' as t;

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

  @each $step, $val in s.$grays { --bs-gray-#{$step}: #{$val}; }

  --bs-white: #{map.get(s.$base-colors, 'white')};
  --bs-black: #{map.get(s.$base-colors, 'black')};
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
  --bs-tertiary-bg: #2b3035;
  --bs-link-color: #{t.tint(t.theme-color('primary'), 40%)};
  --bs-link-color-rgb: #{t.rgb-channels(t.tint(t.theme-color('primary'), 40%))};
  --bs-link-hover-color: #{t.tint(t.theme-color('primary'), 55%)};
  --bs-link-hover-color-rgb: #{t.rgb-channels(t.tint(t.theme-color('primary'), 55%))};
  --bs-code-color: #{map.get(s.$base-colors, 'code-dark')};
  --bs-border-color: #{t.gray('700')};
  --bs-border-color-translucent: rgba(255, 255, 255, 0.15);
}
EOF
)"

  write_file "${dir}/scss/04-elements/_typography.scss" "$(cat << 'EOF'
@use '../01-settings' as s;

@each $level, $size in s.$heading-sizes {
  h#{$level},
  .h#{$level} { font-size: $size; }
}

@each $level, $size in s.$display-sizes {
  .display-#{$level} { font-size: $size; font-weight: 300; line-height: 1.2; }
}

.lead { font-size: 1.25rem; font-weight: 300; }
.list-unstyled { padding-left: 0; list-style: none; }
.img-fluid { max-width: 100%; height: auto; }
EOF
)"

  # Layer 05: Objects (Containers & 12-Column Grid)
  write_file "${dir}/scss/05-objects/_containers.scss" "$(cat << 'EOF'
@use '../01-settings' as s;
@use '../02-tools' as t;

.container,
.container-fluid {
  --bs-gutter-x: #{t.layout('gutter-x')};

  width: 100%;
  padding-inline: calc(var(--bs-gutter-x) * 0.5);
  margin-inline: auto;
}

@each $bp, $max-w in s.$container-max-widths {
  @include t.above($bp) {
    .container { max-width: $max-w; }
  }
}
EOF
)"

  write_file "${dir}/scss/05-objects/_grid.scss" "$(cat << 'EOF'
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

.col { flex: 1 0 0; }
.col-auto { flex: 0 0 auto; width: auto; }

@for $i from 1 through 12 {
  .col-#{$i} { flex: 0 0 auto; width: math.percentage(math.div($i, 12)); }
}

@each $k, $v in s.$spacers {
  .g-#{$k},
  .gx-#{$k} { --bs-gutter-x: #{$v}; }

  .g-#{$k},
  .gy-#{$k} { --bs-gutter-y: #{$v}; }
}

@each $bp, $bp-w in s.$breakpoints {
  @include t.above($bp) {
    .col-#{$bp} { flex: 1 0 0; }

    @for $i from 1 through 12 {
      .col-#{$bp}-#{$i} { flex: 0 0 auto; width: math.percentage(math.div($i, 12)); }
    }
  }
}
EOF
)"

  # Layer 06: Modular Components
  write_file "${dir}/scss/06-components/_buttons.scss" "$(cat << 'EOF'
@use '../01-settings' as s;
@use '../02-tools' as t;

.btn {
  --bs-btn-padding-x: 0.75rem;
  --bs-btn-padding-y: 0.375rem;
  --bs-btn-font-size: 1rem;
  --bs-btn-color: var(--bs-body-color);
  --bs-btn-bg: transparent;
  --bs-btn-border-color: transparent;
  --bs-btn-border-radius: var(--bs-border-radius);

  display: inline-block;
  padding: var(--bs-btn-padding-y) var(--bs-btn-padding-x);
  font-size: var(--bs-btn-font-size);
  line-height: 1.5;
  color: var(--bs-btn-color);
  text-align: center;
  text-decoration: none;
  vertical-align: middle;
  cursor: pointer;
  user-select: none;
  border: var(--bs-border-width) solid var(--bs-btn-border-color);
  border-radius: var(--bs-btn-border-radius);
  background-color: var(--bs-btn-bg);
  transition: color 0.15s ease-in-out, background-color 0.15s ease-in-out, border-color 0.15s ease-in-out;

  @include t.focus-ring;

  &:hover {
    color: var(--bs-btn-hover-color);
    background-color: var(--bs-btn-hover-bg);
    border-color: var(--bs-btn-hover-border-color);
  }

  &:disabled,
  &.disabled { pointer-events: none; opacity: 0.65; }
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

.btn-link { --bs-btn-color: var(--bs-link-color); --bs-btn-hover-color: var(--bs-link-hover-color); text-decoration: underline; }
.btn-sm { --bs-btn-padding-y: 0.25rem; --bs-btn-padding-x: 0.5rem; --bs-btn-font-size: 0.875rem; --bs-btn-border-radius: var(--bs-border-radius-sm); }
.btn-lg { --bs-btn-padding-y: 0.5rem; --bs-btn-padding-x: 1rem; --bs-btn-font-size: 1.25rem; --bs-btn-border-radius: var(--bs-border-radius-lg); }

.btn-group { display: inline-flex; vertical-align: middle; }
.btn-group > .btn:not(:last-child) { border-top-right-radius: 0; border-bottom-right-radius: 0; }
.btn-group > .btn:not(:first-child) { margin-left: calc(-1 * var(--bs-border-width)); border-top-left-radius: 0; border-bottom-left-radius: 0; }

.btn-close {
  background: transparent;
  border: 0;
  color: var(--bs-emphasis-color);
  opacity: 0.5;
  cursor: pointer;

  &::before { content: '\00D7'; font-size: 1.25rem; line-height: 1; }
  &:hover { opacity: 0.85; }
}
EOF
)"

  write_file "${dir}/scss/06-components/_forms.scss" "$(cat << 'EOF'
@use '../02-tools' as t;

.form-label { margin-bottom: 0.5rem; }
.form-text { margin-top: 0.25rem; font-size: 0.875em; color: var(--bs-secondary-color); }

.form-control,
.form-select {
  display: block;
  width: 100%;
  padding: 0.375rem 0.75rem;
  font-size: 1rem;
  line-height: 1.5;
  color: var(--bs-body-color);
  background-color: var(--bs-body-bg);
  border: var(--bs-border-width) solid var(--bs-border-color);
  border-radius: var(--bs-border-radius);

  &:focus {
    border-color: var(--bs-primary);
    outline: 0;
    box-shadow: 0 0 0 var(--bs-focus-ring-width) var(--bs-focus-ring-color);
  }
}

.form-control-sm,
.form-select-sm { padding: 0.25rem 0.5rem; font-size: 0.875rem; border-radius: var(--bs-border-radius-sm); }

.form-check { display: block; min-height: 1.5rem; padding-left: 1.5em; margin-bottom: 0.125rem; }

.form-check-input {
  float: left;
  width: 1em;
  height: 1em;
  margin-top: 0.25em;
  margin-left: -1.5em;
  accent-color: var(--bs-primary);

  @include t.focus-ring;
}

.form-check-inline { display: inline-block; margin-right: 1rem; }

.input-group { display: flex; flex-wrap: wrap; align-items: stretch; width: 100%; }
.input-group > .form-control { flex: 1 1 auto; width: 1%; min-width: 0; }

.input-group-text {
  display: flex;
  align-items: center;
  padding: 0.375rem 0.75rem;
  color: var(--bs-body-color);
  background-color: var(--bs-tertiary-bg);
  border: var(--bs-border-width) solid var(--bs-border-color);
  border-radius: var(--bs-border-radius);
}

.input-group > :not(:last-child) { border-top-right-radius: 0; border-bottom-right-radius: 0; }
.input-group > :not(:first-child) { margin-left: calc(-1 * var(--bs-border-width)); border-top-left-radius: 0; border-bottom-left-radius: 0; }
EOF
)"

  write_file "${dir}/scss/06-components/_tables.scss" "$(cat << 'EOF'
.table { width: 100%; margin-bottom: 1rem; vertical-align: top; color: var(--bs-emphasis-color); border-color: var(--bs-border-color); }
.table th,
.table td { padding: 0.5rem; background-color: var(--bs-body-bg); border-bottom: var(--bs-border-width) solid var(--bs-border-color); }
.table-bordered th,
.table-bordered td { border: var(--bs-border-width) solid var(--bs-border-color); }
.table-striped tr:nth-of-type(odd) > td { background-color: rgba(var(--bs-emphasis-color-rgb), 0.05); }
.table-hover tr:hover > td { background-color: rgba(var(--bs-emphasis-color-rgb), 0.075); }
.table-responsive { overflow-x: auto; }
EOF
)"

  write_file "${dir}/scss/06-components/_nav.scss" "$(cat << 'EOF'
@use '../02-tools' as t;

.nav { display: flex; flex-wrap: wrap; padding-left: 0; margin-bottom: 0; list-style: none; }

.nav-link {
  display: block;
  padding: 0.5rem 1rem;
  color: var(--bs-link-color);
  text-decoration: none;

  @include t.focus-ring;

  &:hover { color: var(--bs-link-hover-color); }
  &.disabled { color: var(--bs-secondary-color); pointer-events: none; }
}

.nav-tabs { border-bottom: var(--bs-border-width) solid var(--bs-border-color); }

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

.navbar { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; padding-block: 0.5rem; }
.navbar > .container { display: flex; flex-wrap: inherit; align-items: center; justify-content: space-between; }
.navbar-brand { font-size: 1.25rem; font-weight: 600; color: var(--bs-emphasis-color); text-decoration: none; }
.navbar-nav { display: flex; flex-flow: row wrap; gap: 0.5rem; padding-left: 0; margin-bottom: 0; list-style: none; }

.breadcrumb { display: flex; flex-wrap: wrap; padding: 0; margin-bottom: 1rem; list-style: none; }

.breadcrumb-item + .breadcrumb-item {
  padding-left: 0.5rem;

  &::before { float: left; padding-right: 0.5rem; color: var(--bs-secondary-color); content: '/'; }
}

.breadcrumb-item.active { color: var(--bs-secondary-color); }

.pagination { display: flex; padding-left: 0; list-style: none; }

.page-link {
  display: block;
  padding: 0.375rem 0.75rem;
  color: var(--bs-link-color);
  text-decoration: none;
  background-color: var(--bs-body-bg);
  border: var(--bs-border-width) solid var(--bs-border-color);

  &:hover { background-color: var(--bs-tertiary-bg); }
}

.page-item:not(:first-child) .page-link { margin-left: calc(-1 * var(--bs-border-width)); }
.page-item:first-child .page-link { border-top-left-radius: var(--bs-border-radius); border-bottom-left-radius: var(--bs-border-radius); }
.page-item:last-child .page-link { border-top-right-radius: var(--bs-border-radius); border-bottom-right-radius: var(--bs-border-radius); }
.page-item.active .page-link { color: #ffffff; background-color: var(--bs-primary); border-color: var(--bs-primary); }
EOF
)"

  write_file "${dir}/scss/06-components/_cards.scss" "$(cat << 'EOF'
.card {
  display: flex;
  flex-direction: column;
  color: var(--bs-body-color);
  background-color: var(--bs-body-bg);
  border: var(--bs-border-width) solid var(--bs-border-color-translucent);
  border-radius: var(--bs-border-radius);
}

.card-body { flex: 1 1 auto; padding: 1rem; }
.card-title { margin-bottom: 0.5rem; }
.card-subtitle { margin-top: -0.25rem; margin-bottom: 0.5rem; color: var(--bs-secondary-color); }
.card-header { padding: 0.5rem 1rem; background-color: rgba(var(--bs-body-color-rgb), 0.03); border-bottom: var(--bs-border-width) solid var(--bs-border-color-translucent); }
.card-footer { padding: 0.5rem 1rem; background-color: rgba(var(--bs-body-color-rgb), 0.03); border-top: var(--bs-border-width) solid var(--bs-border-color-translucent); }

.list-group { display: flex; flex-direction: column; padding-left: 0; margin-bottom: 0; border-radius: var(--bs-border-radius); }

.list-group-item {
  display: block;
  padding: 0.5rem 1rem;
  color: var(--bs-body-color);
  background-color: var(--bs-body-bg);
  border: var(--bs-border-width) solid var(--bs-border-color);

  &:first-child { border-top-left-radius: inherit; border-top-right-radius: inherit; }
  &:last-child { border-bottom-left-radius: inherit; border-bottom-right-radius: inherit; }
  &.active { color: #ffffff; background-color: var(--bs-primary); border-color: var(--bs-primary); }
}

.list-group-item + .list-group-item { border-top-width: 0; }
EOF
)"

  write_file "${dir}/scss/06-components/_feedback.scss" "$(cat << 'EOF'
@use '../01-settings' as s;

.alert {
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
  border-radius: var(--bs-border-radius);
}

.progress { display: flex; height: 1rem; overflow: hidden; font-size: 0.75rem; background-color: var(--bs-secondary-bg); border-radius: var(--bs-border-radius); }
.progress-bar { display: flex; flex-direction: column; justify-content: center; color: #ffffff; text-align: center; background-color: var(--bs-primary); }
EOF
)"

  write_file "${dir}/scss/06-components/_overlays.scss" "$(cat << 'EOF'
.accordion-item {
  color: var(--bs-body-color);
  background-color: var(--bs-body-bg);
  border: var(--bs-border-width) solid var(--bs-border-color);

  &:first-of-type { border-top-left-radius: var(--bs-border-radius); border-top-right-radius: var(--bs-border-radius); }
  &:last-of-type { border-bottom-left-radius: var(--bs-border-radius); border-bottom-right-radius: var(--bs-border-radius); }
  &:not(:first-of-type) { border-top: 0; }
}

.accordion-summary {
  padding: 1rem 1.25rem;
  font-weight: 500;
  cursor: pointer;
  list-style: none;
  display: flex;
  justify-content: space-between;

  &::after { content: '+'; font-weight: 700; }
}

.accordion-item[open] .accordion-summary {
  color: var(--bs-primary-text-emphasis);
  background-color: var(--bs-primary-bg-subtle);
  border-bottom: var(--bs-border-width) solid var(--bs-border-color);

  &::after { content: '\2212'; }
}

.accordion-body { padding: 1rem 1.25rem; }

.modal-native {
  width: min(500px, 92vw);
  padding: 0;
  color: var(--bs-body-color);
  background-color: var(--bs-body-bg);
  border: var(--bs-border-width) solid var(--bs-border-color-translucent);
  border-radius: var(--bs-border-radius-lg);
  box-shadow: var(--bs-box-shadow-lg);

  &::backdrop { background-color: rgba(0, 0, 0, 0.5); }
}

.modal-header { display: flex; align-items: center; justify-content: space-between; padding: 1rem; border-bottom: var(--bs-border-width) solid var(--bs-border-color); }
.modal-body { padding: 1rem; }
.modal-footer { display: flex; justify-content: flex-end; gap: 0.5rem; padding: 0.75rem 1rem; border-top: var(--bs-border-width) solid var(--bs-border-color); }
EOF
)"

  # Layer 07: Utilities
  write_file "${dir}/scss/07-utilities/_utilities.scss" "$(cat << 'EOF'
@use '../01-settings' as s;
@use '../02-tools' as t;

@each $val in (none, inline, inline-block, block, grid, flex, inline-flex) {
  .d-#{$val} { display: $val !important; }
}

.flex-wrap { flex-wrap: wrap !important; }
.justify-content-between { justify-content: space-between !important; }
.justify-content-center { justify-content: center !important; }
.align-items-center { align-items: center !important; }

@each $k, $v in s.$spacers {
  .m-#{$k} { margin: $v !important; }
  .mt-#{$k} { margin-top: $v !important; }
  .mb-#{$k} { margin-bottom: $v !important; }
  .ms-#{$k} { margin-left: $v !important; }
  .p-#{$k} { padding: $v !important; }
  .pb-#{$k} { padding-bottom: $v !important; }
  .gap-#{$k} { gap: $v !important; }
}

.ms-auto { margin-left: auto !important; }
.border-bottom { border-bottom: var(--bs-border-width) solid var(--bs-border-color) !important; }
.rounded-pill { border-radius: var(--bs-border-radius-pill) !important; }
.shadow-sm { box-shadow: var(--bs-box-shadow-sm) !important; }

@each $name, $val in s.$theme-colors {
  $fg: t.contrast-text($val);

  .text-#{$name} { color: var(--bs-#{$name}) !important; }
  .bg-#{$name} { background-color: var(--bs-#{$name}) !important; }
  .text-bg-#{$name} { color: #{$fg} !important; background-color: var(--bs-#{$name}) !important; }
}

.bg-body-tertiary { background-color: var(--bs-tertiary-bg) !important; }
.text-body-secondary { color: var(--bs-secondary-color) !important; }
.fw-semibold { font-weight: 600 !important; }
.text-decoration-none { text-decoration: none !important; }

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

  # 3 Locked-In Default Theme Presets (core, emerald-studio, mono-ink)
  write_file "${dir}/presets/core.json" '{"name":"core","primary":"#0d6efd","secondary":"#6c757d","dark":"#212529","radius":"0.375rem","components":["buttons","forms","tables","nav","cards","feedback","overlays"]}'
  write_file "${dir}/presets/emerald-studio.json" '{"name":"emerald-studio","primary":"#0f766e","secondary":"#475569","dark":"#134e4a","radius":"0.5rem","components":["buttons","forms","tables","nav","cards","feedback","overlays"]}'
  write_file "${dir}/presets/mono-ink.json" '{"name":"mono-ink","primary":"#18181b","secondary":"#52525b","dark":"#09090b","radius":"0.125rem","components":["buttons","forms","tables","nav","cards","feedback","overlays"]}'

  write_theme_scss "$dir" "emerald-studio" "#0f766e" "#475569" "#134e4a" "0.5rem"
  write_theme_scss "$dir" "mono-ink" "#18181b" "#52525b" "#09090b" "0.125rem"

  # Entry Points & Stylelint Config
  write_file "${dir}/scss/main.scss" "$(render_main_scss "${dir}/components.manifest")"

  write_file "${dir}/scss/styleguide.scss" "$(cat << 'EOF'
.sg-studio {
  position: sticky;
  top: 0;
  z-index: 1030;
  padding: 0.75rem 1rem;
  background-color: #18181b;
  color: #f8f9fa;
  border-bottom: 1px solid #343a40;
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

  write_file "${dir}/.stylelintrc.json" "$(cat << 'EOF'
{
  "extends": ["stylelint-config-standard-scss"],
  "rules": {
    "max-nesting-depth": [2, { "ignore": ["pseudo-classes", "blockless-at-rules"] }],
    "selector-max-id": 0,
    "selector-max-compound-selectors": 3,
    "at-rule-disallowed-list": ["extend", "import"],
    "no-descending-specificity": null,
    "declaration-block-single-line-max-declarations": null,
    "at-rule-empty-line-before": null,
    "rule-empty-line-before": null,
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

  # Interactive Web Theme Studio + Kitchen Sink (index.html)
  write_file "${dir}/index.html" "$(cat << 'EOF'
<!DOCTYPE html>
<html lang="en" data-bs-theme="light">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>XYZ Labs — Bootstrap 5.3 Theme Studio</title>
  <link id="theme-stylesheet" rel="stylesheet" href="dist/release/current/main.css" />
  <link rel="stylesheet" href="dist/release/current/styleguide.css" />
</head>
<body>
  <a href="#main-content" class="u-skip-link">Skip to main content</a>

  <aside class="sg-studio" aria-label="XYZ Theme Studio">
    <div class="container">
      <div class="d-flex flex-wrap align-items-center gap-2 mb-2">
        <strong>XYZ Studio</strong>
        <select id="theme-picker" class="form-select form-select-sm" style="width:auto;" onchange="switchTheme(this.value)">
          <option value="core">Core (main.css)</option>
          <option value="emerald-studio">emerald-studio</option>
          <option value="mono-ink">mono-ink</option>
        </select>
        <label class="d-inline-flex align-items-center gap-1">Primary <input id="in-primary" type="color" value="#0d6efd" oninput="livePreview()" /></label>
        <label class="d-inline-flex align-items-center gap-1">Secondary <input id="in-secondary" type="color" value="#6c757d" oninput="livePreview()" /></label>
        <label class="d-inline-flex align-items-center gap-1">Dark <input id="in-dark" type="color" value="#212529" oninput="livePreview()" /></label>
        <label class="d-inline-flex align-items-center gap-1">Radius <input id="in-radius" type="range" min="0" max="1.25" step="0.125" value="0.375" oninput="livePreview()" /><code id="val-radius">0.375rem</code></label>
        <button type="button" class="btn btn-sm btn-outline-light" onclick="toggleMode()">Light / Dark</button>
      </div>
      <div class="d-flex flex-wrap align-items-center gap-2">
        <input id="in-name" type="text" class="form-control form-control-sm" style="width:12rem;" placeholder="new-theme-name" />
        <button type="button" class="btn btn-sm btn-primary" onclick="saveNewTheme()">Save Theme &amp; Release</button>
        <button type="button" class="btn btn-sm btn-success" onclick="promoteToCore()">Promote to Core main.css</button>
        <button type="button" class="btn btn-sm btn-outline-light" onclick="rollbackRelease()">Rollback to Old</button>
        <button type="button" class="btn btn-sm btn-outline-light" onclick="downloadPreset()">Export Preset JSON</button>
        <span id="studio-status" class="small ms-auto">Release: <code>current</code></span>
      </div>
      <div id="component-toggles" class="d-flex flex-wrap align-items-center gap-3 mt-2 small"></div>
    </div>
  </aside>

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
    <section class="mb-5">
      <nav aria-label="breadcrumb">
        <ol class="breadcrumb">
          <li class="breadcrumb-item"><a href="#">XYZ Labs</a></li>
          <li class="breadcrumb-item active" aria-current="page">Bootstrap 5.3 Minimal Core</li>
        </ol>
      </nav>
      <h1 class="display-5 fw-semibold">Bootstrap 5.3 Modular Source of Truth</h1>
      <p class="lead text-body-secondary">Tweak tokens live above, save new themes, or promote your selections into <code>dist/release/current/main.css</code>.</p>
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

    <section id="grid" class="mb-5">
      <h2 class="h4 border-bottom pb-2 mb-3">12-Column Responsive Grid</h2>
      <div class="row g-3 mb-3">
        <div class="col-12 col-md-4"><div class="sg-grid-box">.col-12 .col-md-4</div></div>
        <div class="col-12 col-md-4"><div class="sg-grid-box">.col-12 .col-md-4</div></div>
        <div class="col-12 col-md-4"><div class="sg-grid-box">.col-12 .col-md-4</div></div>
      </div>
    </section>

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
        <button type="button" class="btn btn-outline-primary">Outline</button>
      </div>
      <div class="btn-group"><button type="button" class="btn btn-outline-primary">Left</button><button type="button" class="btn btn-primary">Center</button><button type="button" class="btn btn-outline-primary">Right</button></div>
    </section>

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
              <p class="card-subtitle">Bootstrap 5.3 token-driven surface</p>
              <button type="button" class="btn btn-primary btn-sm" onclick="document.getElementById('demo-modal').showModal()">Open Modal</button>
            </div>
            <div class="card-footer text-body-secondary small">Served from dist/release/current</div>
          </div>
        </div>
        <div class="col-12 col-md-6">
          <ul class="list-group">
            <li class="list-group-item active">Core Theme (Bootstrap 5.3)</li>
            <li class="list-group-item d-flex justify-content-between align-items-center">emerald-studio <a href="?theme=emerald-studio" class="badge rounded-pill text-bg-primary text-decoration-none">Preview</a></li>
            <li class="list-group-item d-flex justify-content-between align-items-center">mono-ink <a href="?theme=mono-ink" class="badge rounded-pill text-bg-dark text-decoration-none">Preview</a></li>
          </ul>
        </div>
      </div>
    </section>

    <section id="forms" class="mb-5">
      <h2 class="h4 border-bottom pb-2 mb-3">Forms &amp; Tables</h2>
      <form class="row g-3 mb-4" onsubmit="event.preventDefault();">
        <div class="col-12 col-md-6">
          <label for="f-name" class="form-label">Client Slug</label>
          <div class="input-group"><span class="input-group-text">themes/</span><input type="text" class="form-control" id="f-name" placeholder="emerald-studio" /></div>
        </div>
        <div class="col-12 col-md-6">
          <label for="f-select" class="form-label">Preset</label>
          <select id="f-select" class="form-select"><option>Core Default</option><option>Emerald Studio</option><option>Mono Ink</option></select>
        </div>
      </form>
      <div class="table-responsive">
        <table class="table table-striped table-hover table-bordered">
          <thead><tr><th>Theme</th><th>Primary</th><th>Radius</th><th>URL</th></tr></thead>
          <tbody>
            <tr><td>core</td><td><code>#0d6efd</code></td><td>0.375rem</td><td><code>index.html</code></td></tr>
            <tr><td>emerald-studio</td><td><code>#0f766e</code></td><td>0.5rem</td><td><code>?theme=emerald-studio</code></td></tr>
            <tr><td>mono-ink</td><td><code>#18181b</code></td><td>0.125rem</td><td><code>?theme=mono-ink</code></td></tr>
          </tbody>
        </table>
      </div>
    </section>

    <section id="feedback" class="mb-5">
      <h2 class="h4 border-bottom pb-2 mb-3">Alerts, Progress, Accordion &amp; Pagination</h2>
      <div class="alert alert-primary"><strong>Primary Alert:</strong> Generated dynamically from <code>$theme-colors</code>.</div>
      <div class="alert alert-success"><strong>Success Alert:</strong> Ready for production deployment.</div>
      <div class="progress mb-3"><div class="progress-bar" style="width: 70%;">70%</div></div>
      <details class="accordion-item mb-3" open>
        <summary class="accordion-summary">Accordion Item #1</summary>
        <div class="accordion-body">Zero-JS native disclosure styled with Bootstrap 5.3 tokens.</div>
      </details>
      <ul class="pagination">
        <li class="page-item active"><a class="page-link" href="#feedback">1</a></li>
        <li class="page-item"><a class="page-link" href="#feedback">2</a></li>
        <li class="page-item"><a class="page-link" href="#feedback">3</a></li>
      </ul>
    </section>
  </main>

  <dialog id="demo-modal" class="modal-native">
    <div class="modal-header"><h3 class="h5 m-0">Native Modal</h3><button type="button" class="btn-close" aria-label="Close" onclick="document.getElementById('demo-modal').close()"></button></div>
    <div class="modal-body"><p class="mb-0">Styled via Bootstrap 5.3 CSS variables.</p></div>
    <div class="modal-footer"><button type="button" class="btn btn-primary btn-sm" onclick="document.getElementById('demo-modal').close()">Done</button></div>
  </dialog>

  <script>
    const params = new URLSearchParams(window.location.search);
    const activeTheme = params.get('theme') || 'core';
    const picker = document.getElementById('theme-picker');
    const statusEl = document.getElementById('studio-status');

    function switchTheme(name) {
      const url = new URL(window.location.href);
      if (name === 'core') url.searchParams.delete('theme');
      else url.searchParams.set('theme', name);
      window.location.href = url.toString();
    }

    function toggleMode() {
      const h = document.documentElement;
      h.setAttribute('data-bs-theme', h.getAttribute('data-bs-theme') === 'dark' ? 'light' : 'dark');
    }

    function livePreview() {
      const rVal = document.getElementById('in-radius').value;
      const radius = Number(rVal) === 0 ? '0' : rVal + 'rem';
      document.getElementById('val-radius').textContent = radius;
      document.documentElement.style.setProperty('--bs-primary', document.getElementById('in-primary').value);
      document.documentElement.style.setProperty('--bs-secondary', document.getElementById('in-secondary').value);
      document.documentElement.style.setProperty('--bs-dark', document.getElementById('in-dark').value);
      document.documentElement.style.setProperty('--bs-border-radius', radius);
    }

    function getPayload() {
      const rVal = document.getElementById('in-radius').value;
      const checks = Array.from(document.querySelectorAll('#component-toggles input:checked'));
      return {
        name: document.getElementById('in-name').value.trim() || activeTheme,
        primary: document.getElementById('in-primary').value,
        secondary: document.getElementById('in-secondary').value,
        dark: document.getElementById('in-dark').value,
        radius: Number(rVal) === 0 ? '0' : rVal + 'rem',
        components: checks.length ? checks.map((c) => c.value) : ['buttons','forms','tables','nav','cards','feedback','overlays']
      };
    }

    async function loadStudio() {
      const bust = '?v=' + Date.now();
      document.getElementById('theme-stylesheet').href =
        activeTheme === 'core' ? 'dist/release/current/main.css' + bust : 'dist/release/current/themes/' + activeTheme + '.css' + bust;
      try {
        const res = await fetch('/api/state');
        if (!res.ok) return;
        const data = await res.json();
        picker.innerHTML = '<option value="core">Core (main.css)</option>';
        for (const t of data.themes) {
          const opt = document.createElement('option');
          opt.value = t; opt.textContent = t;
          picker.appendChild(opt);
        }
        picker.value = activeTheme;
        const p = data.presets[activeTheme] || data.presets.core;
        if (p) {
          document.getElementById('in-primary').value = p.primary || '#0d6efd';
          document.getElementById('in-secondary').value = p.secondary || '#6c757d';
          document.getElementById('in-dark').value = p.dark || '#212529';
          document.getElementById('in-radius').value = parseFloat(p.radius || '0.375') || 0;
          document.getElementById('val-radius').textContent = p.radius || '0.375rem';
        }
        const wrap = document.getElementById('component-toggles');
        wrap.innerHTML = '<span>Core Components:</span>';
        for (const c of data.allComponents) {
          const chk = data.activeComponents.includes(c) ? 'checked' : '';
          wrap.innerHTML += '<label class="d-inline-flex align-items-center gap-1"><input type="checkbox" value="' + c + '" ' + chk + ' /> ' + c + '</label>';
        }
        statusEl.innerHTML = 'Current: <code>' + (data.currentRelease || '-') + '</code> | Old: <code>' + (data.oldRelease || '-') + '</code>';
      } catch {
        statusEl.innerHTML = 'Static mode (run <code>./xyz-scss-gen.sh serve</code>)';
      }
    }

    async function saveNewTheme() {
      const payload = getPayload();
      if (!payload.name || payload.name === 'core') { alert('Enter a new theme slug (e.g. ocean-minimal).'); return; }
      const res = await fetch('/api/themes', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(payload) });
      const out = await res.json();
      if (!res.ok) { alert(out.error || 'Failed'); return; }
      switchTheme(payload.name);
    }

    async function promoteToCore() {
      const res = await fetch('/api/promote', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(getPayload()) });
      const out = await res.json();
      if (!res.ok) { alert(out.error || 'Failed'); return; }
      switchTheme('core');
    }

    async function rollbackRelease() {
      const res = await fetch('/api/rollback', { method: 'POST' });
      const out = await res.json();
      if (!res.ok) { alert(out.error || 'No old release available.'); return; }
      window.location.reload();
    }

    function downloadPreset() {
      const p = getPayload();
      const a = document.createElement('a');
      a.href = URL.createObjectURL(new Blob([JSON.stringify(p, null, 2)], { type: 'application/json' }));
      a.download = (p.name || 'custom-theme') + '.json';
      a.click();
    }

    loadStudio();
  </script>
</body>
</html>
EOF
)"

  # Local Theme Studio Server (scripts/studio-server.mjs)
  write_file "${dir}/scripts/studio-server.mjs" "$(cat << 'EOF'
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

const rootDir = process.cwd();
const port = Number(process.env.PORT || 8080);
const genScript = process.env.XYZ_GENERATOR_SCRIPT;
const mime = { '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.map': 'application/json', '.js': 'application/javascript', '.json': 'application/json' };
const readList = (p) => fs.existsSync(p) ? fs.readFileSync(p, 'utf8').split('\n').map((l) => l.trim()).filter((l) => l && !l.startsWith('#')) : [];
const linkBase = (p) => { try { return path.basename(fs.readlinkSync(p)); } catch { return null; } };

function getState() {
  const presets = {};
  const pDir = path.join(rootDir, 'presets');
  if (fs.existsSync(pDir)) {
    for (const f of fs.readdirSync(pDir).filter((x) => x.endsWith('.json'))) {
      try { const o = JSON.parse(fs.readFileSync(path.join(pDir, f), 'utf8')); presets[o.name || f.replace('.json', '')] = o; } catch {}
    }
  }
  const cDir = path.join(rootDir, 'scss/06-components');
  const allComponents = fs.existsSync(cDir) ? fs.readdirSync(cDir).filter((f) => f.startsWith('_') && f.endsWith('.scss')).map((f) => f.slice(1, -5)).sort() : [];
  return {
    themes: readList(path.join(rootDir, 'themes.manifest')),
    activeComponents: readList(path.join(rootDir, 'components.manifest')),
    allComponents,
    presets,
    currentRelease: linkBase(path.join(rootDir, 'dist/release/current')),
    oldRelease: linkBase(path.join(rootDir, 'dist/release/old')),
  };
}

const readBody = (req) => new Promise((res, rej) => {
  let d = ''; req.on('data', (c) => { d += c; });
  req.on('end', () => { try { res(JSON.parse(d || '{}')); } catch (e) { rej(e); } });
});
const sendJson = (res, code, obj) => { res.writeHead(code, { 'Content-Type': 'application/json' }); res.end(JSON.stringify(obj)); };

http.createServer(async (req, res) => {
  const url = new URL(req.url, `http://localhost:${port}`);
  try {
    if (req.method === 'GET' && url.pathname === '/api/state') return sendJson(res, 200, getState());
    if (req.method === 'POST' && url.pathname === '/api/themes') {
      const body = await readBody(req);
      const pFile = path.join(rootDir, 'presets', `${body.name}.json`);
      fs.writeFileSync(pFile, JSON.stringify(body, null, 2) + '\n');
      execFileSync('bash', [genScript, 'apply-preset', pFile, rootDir], { stdio: 'pipe' });
      return sendJson(res, 200, { ok: true, state: getState() });
    }
    if (req.method === 'POST' && url.pathname === '/api/promote') {
      const body = await readBody(req);
      const pFile = path.join(rootDir, 'presets', 'core.json');
      fs.writeFileSync(pFile, JSON.stringify({ ...body, name: 'core' }, null, 2) + '\n');
      execFileSync('bash', [genScript, 'apply-preset', pFile, rootDir, '--promote'], { stdio: 'pipe' });
      return sendJson(res, 200, { ok: true, state: getState() });
    }
    if (req.method === 'POST' && url.pathname === '/api/rollback') {
      execFileSync('bash', [genScript, 'rollback', rootDir], { stdio: 'pipe' });
      return sendJson(res, 200, { ok: true, state: getState() });
    }
  } catch (err) {
    return sendJson(res, 400, { error: err.stderr ? err.stderr.toString() : err.message });
  }

  const filePath = path.join(rootDir, url.pathname === '/' ? 'index.html' : url.pathname);
  if (fs.existsSync(filePath) && fs.statSync(filePath).isFile()) {
    res.writeHead(200, { 'Content-Type': mime[path.extname(filePath)] || 'application/octet-stream' });
    fs.createReadStream(filePath).pipe(res);
  } else {
    res.writeHead(404, { 'Content-Type': 'text/plain' }); res.end('Not found');
  }
}).listen(port, () => {
  console.log(`🎨 XYZ Labs Theme Studio running at http://localhost:${port}`);
  console.log(`   Core:           http://localhost:${port}/index.html`);
  console.log(`   Emerald Studio: http://localhost:${port}/index.html?theme=emerald-studio`);
  console.log(`   Mono Ink:       http://localhost:${port}/index.html?theme=mono-ink`);
});
EOF
)"

  # Automated Verification Suite (scripts/test-framework.mjs)
  write_file "${dir}/scripts/test-framework.mjs" "$(cat << 'EOF'
import { execSync } from 'node:child_process';
import { readFileSync, existsSync } from 'node:fs';
import { join, resolve } from 'node:path';
import * as sass from 'sass';

const root = resolve(process.cwd());
const gen = process.env.XYZ_GENERATOR_SCRIPT;

console.log('🧪 Verifying XYZ Labs Bootstrap 5.3 SCSS Framework...\n');
for (const f of ['scss/01-settings/_index.scss', 'scss/02-tools/_index.scss']) {
  if (sass.compile(join(root, f)).css.trim().length !== 0) throw new Error(`FAIL: ${f} emitted CSS.`);
}
console.log('✅ 1/4 Settings & tools emit 0 bytes.');

execSync('npx stylelint "scss/**/*.scss"', { cwd: root, stdio: 'inherit' });
console.log('✅ 2/4 Stylelint clean.');

execSync(`bash "${gen}" build "${root}"`, { stdio: 'pipe' });
const coreCss = readFileSync(join(root, 'dist/release/current/main.css'), 'utf8');
const emeraldCss = readFileSync(join(root, 'dist/release/current/themes/emerald-studio.css'), 'utf8');
const monoCss = readFileSync(join(root, 'dist/release/current/themes/mono-ink.css'), 'utf8');
if (!coreCss.includes('.container') || !coreCss.includes('.btn-primary')) throw new Error('FAIL: Core Bootstrap classes missing.');
if (!/--bs-primary:\s*#0f766e/i.test(emeraldCss)) throw new Error('FAIL: emerald-studio override missing.');
if (!/--bs-primary:\s*#18181b/i.test(monoCss)) throw new Error('FAIL: mono-ink override missing.');
console.log('✅ 3/4 Locked themes compiled into dist/release/current (core, emerald-studio, mono-ink).');

for (const p of ['core.json', 'emerald-studio.json', 'mono-ink.json']) {
  if (!existsSync(join(root, 'presets', p))) throw new Error(`FAIL: Missing presets/${p}`);
}
console.log('✅ 4/4 Pre-configured preset JSON files verified.\n🎉 ALL CHECKS GREEN!');
EOF
)"

  if [[ ! -f "${dir}/package.json" ]]; then
    write_file "${dir}/package.json" '{"name":"xyz-labs-bootstrap-scss","version":"1.0.0","private":true,"scripts":{"lint":"stylelint \"scss/**/*.scss\""}}'
  fi

  if [[ ! -d "${dir}/node_modules/sass" ]]; then
    echo "📦 Installing Node 20+ compatible devDependencies (sass, stylelint@^16, stylelint-config-standard-scss@^14)..."
    (cd "${dir}" && npm install --save-dev --save-exact sass stylelint@^16 stylelint-config-standard-scss@^14 >/dev/null)
  fi

  cmd_test "$dir"
  echo "✨ Ready! Run './xyz-scss-gen.sh serve ${dir}' to open the live Theme Studio."
}

# ==============================================================================
# COMMANDS: add-theme, apply-preset, promote, add-component, build, rollback, serve, test
# ==============================================================================
cmd_add_theme() {
  local name="${1:-}" dir="${2:-./xyz-bootstrap}"
  local primary="${3:-#0d6efd}" secondary="${4:-#6c757d}" dark="${5:-#212529}"
  local radius
  radius="$(normalize_radius "${6:-0.375rem}")"

  [[ "$name" =~ ^[a-z][a-z0-9-]{1,30}$ ]] || { echo "❌ Invalid theme name: ${name}" >&2; exit 1; }
  [[ "$name" != "core" && "$name" != "main" ]] || { echo "❌ Reserved theme name: ${name}" >&2; exit 1; }

  write_theme_scss "$dir" "$name" "$primary" "$secondary" "$dark" "$radius"
  if ! grep -qx "$name" "${dir}/themes.manifest"; then
    printf '%s\n' "$name" >> "${dir}/themes.manifest"
  fi
  write_file "${dir}/presets/${name}.json" "{\"name\":\"${name}\",\"primary\":\"${primary,,}\",\"secondary\":\"${secondary,,}\",\"dark\":\"${dark,,}\",\"radius\":\"${radius}\"}"
  cmd_build "$dir"
  echo "✅ Theme '${name}' published to dist/release/current/themes/${name}.css"
}

cmd_apply_preset() {
  local preset_file="${1:-}" dir="${2:-./xyz-bootstrap}" promote="${3:-no}"
  [[ -f "$preset_file" ]] || { echo "❌ Preset file not found: ${preset_file}" >&2; exit 1; }

  local vals
  vals="$(node - "$preset_file" "$dir" << 'PRESET_JS'
const fs = require('node:fs');
const path = require('node:path');
const [presetPath, targetDir] = process.argv.slice(2);
const p = JSON.parse(fs.readFileSync(presetPath, 'utf8'));
if (Array.isArray(p.components) && p.components.length > 0) {
  const lines = ['# Active Components (preset ' + (p.name || 'custom') + ')', ...p.components];
  fs.writeFileSync(path.join(targetDir, 'components.manifest'), lines.join('\n') + '\n');
}
console.log([p.name || 'custom', p.primary || '#0d6efd', p.secondary || '#6c757d', p.dark || '#212529', p.radius || '0.375rem'].join('|'));
PRESET_JS
)"

  local p_name p_primary p_secondary p_dark p_radius
  IFS='|' read -r p_name p_primary p_secondary p_dark p_radius <<< "$vals"

  write_file "${dir}/scss/main.scss" "$(render_main_scss "${dir}/components.manifest")"

  if [[ "$promote" == "yes" || "$p_name" == "core" ]]; then
    write_core_tokens "$dir" "$p_primary" "$p_secondary" "$p_dark" "$p_radius"
    cmd_build "$dir"
    echo "✅ Promoted '${p_name}' into core dist/release/current/main.css"
  else
    cmd_add_theme "$p_name" "$dir" "$p_primary" "$p_secondary" "$p_dark" "$p_radius"
  fi
}

cmd_promote() {
  local name="${1:-}" dir="${2:-./xyz-bootstrap}"
  cmd_apply_preset "${dir}/presets/${name}.json" "$dir" "yes"
}

cmd_add_component() {
  local comp="${1:-}" dir="${2:-./xyz-bootstrap}"
  [[ "$comp" =~ ^[a-z][a-z0-9-]{1,30}$ ]] || { echo "❌ Invalid component name: ${comp}" >&2; exit 1; }
  local comp_file="${dir}/scss/06-components/_${comp}.scss"
  if [[ ! -f "$comp_file" ]]; then
    write_file "$comp_file" ".xyz-${comp} { padding: 1rem; color: var(--bs-body-color); background-color: var(--bs-tertiary-bg); border: var(--bs-border-width) solid var(--bs-border-color); border-radius: var(--bs-border-radius); }"
  fi
  if ! grep -qx "$comp" "${dir}/components.manifest"; then
    printf '%s\n' "$comp" >> "${dir}/components.manifest"
  fi
  write_file "${dir}/scss/main.scss" "$(render_main_scss "${dir}/components.manifest")"
  cmd_build "$dir"
  echo "✅ Component '${comp}' added and compiled."
}

cmd_build() {
  local dir="${1:-./xyz-bootstrap}"
  local stage_dir
  stage_dir="$(mktemp -d)"

  local sass_args=("scss/main.scss:${stage_dir}/main.css" "scss/styleguide.scss:${stage_dir}/styleguide.css")
  if [[ -f "${dir}/themes.manifest" ]]; then
    while IFS= read -r theme; do
      [[ -z "$theme" || "$theme" =~ ^# ]] && continue
      mkdir -p "${stage_dir}/themes"
      sass_args+=("scss/themes/${theme}.scss:${stage_dir}/themes/${theme}.css")
    done < "${dir}/themes.manifest"
  fi

  (cd "${dir}" && npx sass "${sass_args[@]}" --style=compressed --source-map)

  local rel_hash
  rel_hash="$(node -e "const c=require('node:crypto'),f=require('node:fs');process.stdout.write(c.createHash('sha256').update(f.readFileSync(process.argv[1])).digest('hex').slice(0,8));" "${stage_dir}/main.css")"
  local rel_id
  rel_id="$(date +%Y%m%d-%H%M%S)-${rel_hash}"

  local rel_dir="${dir}/dist/release/builds/${rel_id}"
  mkdir -p "$rel_dir"
  cp -R "${stage_dir}"/. "$rel_dir/"
  rm -rf "$stage_dir"

  local cur="${dir}/dist/release/current" old="${dir}/dist/release/old"
  if [[ -L "$cur" ]]; then ln -sfn "$(readlink "$cur")" "$old"; fi
  ln -sfn "builds/${rel_id}" "$cur"
  echo "📦 Published release: dist/release/current -> builds/${rel_id}"
}

cmd_rollback() {
  local dir="${1:-./xyz-bootstrap}"
  local cur="${dir}/dist/release/current" old="${dir}/dist/release/old"
  [[ -L "$old" ]] || { echo "❌ No dist/release/old pointer found." >&2; exit 1; }
  local prev_t cur_t
  prev_t="$(readlink "$old")"
  cur_t="$(readlink "$cur")"
  ln -sfn "$prev_t" "$cur"
  ln -sfn "$cur_t" "$old"
  echo "⏪ Rolled back dist/release/current -> ${prev_t}"
}

cmd_serve() {
  local dir="${1:-./xyz-bootstrap}" port="${2:-8080}"
  (cd "${dir}" && PORT="$port" XYZ_GENERATOR_SCRIPT="${SCRIPT_PATH}" node scripts/studio-server.mjs)
}

cmd_test() {
  local dir="${1:-./xyz-bootstrap}"
  (cd "${dir}" && XYZ_GENERATOR_SCRIPT="${SCRIPT_PATH}" node scripts/test-framework.mjs)
}

# ==============================================================================
# CLI Router
# ==============================================================================
COMMAND="${1:-}"
shift || true

PROMOTE="no"
OPT_PRIMARY="#0d6efd"
OPT_SECONDARY="#6c757d"
OPT_DARK="#212529"
OPT_RADIUS="0.375rem"
ARGS=()

for arg in "$@"; do
  case "$arg" in
    --promote)     PROMOTE="yes" ;;
    --primary=*)   OPT_PRIMARY="${arg#*=}" ;;
    --secondary=*) OPT_SECONDARY="${arg#*=}" ;;
    --dark=*)      OPT_DARK="${arg#*=}" ;;
    --radius=*)    OPT_RADIUS="${arg#*=}" ;;
    *)             ARGS+=("$arg") ;;
  esac
done

case "$COMMAND" in
  init)          cmd_init "${ARGS[0]:-./xyz-bootstrap}" ;;
  build)         cmd_build "${ARGS[0]:-./xyz-bootstrap}" ;;
  rollback)      cmd_rollback "${ARGS[0]:-./xyz-bootstrap}" ;;
  serve)         cmd_serve "${ARGS[0]:-./xyz-bootstrap}" "${ARGS[1]:-8080}" ;;
  add-theme)     cmd_add_theme "${ARGS[0]:-}" "${ARGS[1]:-./xyz-bootstrap}" "$OPT_PRIMARY" "$OPT_SECONDARY" "$OPT_DARK" "$OPT_RADIUS" ;;
  add-component) cmd_add_component "${ARGS[0]:-}" "${ARGS[1]:-./xyz-bootstrap}" ;;
  apply-preset)  cmd_apply_preset "${ARGS[0]:-}" "${ARGS[1]:-./xyz-bootstrap}" "$PROMOTE" ;;
  promote)       cmd_promote "${ARGS[0]:-}" "${ARGS[1]:-./xyz-bootstrap}" ;;
  test)          cmd_test "${ARGS[0]:-./xyz-bootstrap}" ;;
  *)
    echo "Usage:"
    echo "  $0 init [dir]"
    echo "  $0 serve [dir] [port]"
    echo "  $0 add-theme <name> [dir] [--primary=#hex] [--secondary=#hex] [--dark=#hex] [--radius=0.375rem]"
    echo "  $0 add-component <name> [dir]"
    echo "  $0 apply-preset <preset.json> [dir] [--promote]"
    echo "  $0 promote <theme_name> [dir]"
    echo "  $0 build [dir]"
    echo "  $0 rollback [dir]"
    echo "  $0 test [dir]"
    exit 1
    ;;
esac
