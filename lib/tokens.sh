#!/usr/bin/env bash
# Single Responsibility: Core Sass map token updates and client theme override generation.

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

  write_file "${dir}/scss/01-settings/_colors.scss" "$(cat << SCSS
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
SCSS
)"

  write_file "${dir}/scss/01-settings/_layout.scss" "$(cat << SCSS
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
SCSS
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

  write_file "${dir}/scss/themes/${name}.scss" "$(cat << SCSS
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
SCSS
)"
}
