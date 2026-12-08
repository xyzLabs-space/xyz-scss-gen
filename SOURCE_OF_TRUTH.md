# CORE SOURCE OF TRUTH — xyz-scss-gen (XYZ Labs Standard)

> **Purpose:** This document is the authoritative architectural contract for `xyz-scss-gen`. Every claim, boundary, state owner, and supporting library listed here is directly traceable to source code in this repository and verifiable via automated gates.

---

## 1. System Identity & Core Invariant

`xyz-scss-gen` is a modular, Bootstrap 5.3-based SCSS framework generator, interactive Theme Studio, and standalone starter-kit packager.

**Core Invariant:** Every compiled stylesheet (`main.css`, `themes/<name>.css`), exported starter kit, and static studio build is a **pure, deterministic projection** of three tracked sources of truth:

1. `templates/scss/` (ITCSS / 7-1 Sass partials)
2. `templates/presets/*.json` & workspace `presets/*.json` (Theme Profile schemas)
3. Workspace manifests (`components.manifest`, `themes.manifest`)

No compiled CSS, release directory, static site output, or workspace dependency is ever treated as source of truth.

---

## 2. Authoritative State Ownership Matrix (Law 1)

Only **one owner** may mutate or define each piece of state. Derived outputs are strictly excluded via `.gitignore` and regenerated on demand.

| Domain | Authoritative Owner (Tracked) | Derived Artifacts (Ignored / Ephemeral) |
| :--- | :--- | :--- |
| **Design Tokens (Colors, Type, Layout, Density)** | `templates/scss/01-settings/` (`!default` Sass maps) | `:root` & `[data-bs-theme]` CSS vars in `dist/release/current/*.css` |
| **Token Math & Guardrails** | `templates/scss/02-tools/` (`_validation.scss`, `_functions.scss`, `_mixins.scss`) | Compiled button contrast, tints, shades, media queries |
| **Active Layer 06 Components** | `components.manifest` (default: `templates/config/components.manifest`) | `scss/main.scss` (rendered deterministically by `lib/manifest.sh`) |
| **Registered Client Themes** | `themes.manifest` (default: `templates/config/themes.manifest`) | `dist/release/current/themes/<name>.css` |
| **Portable Theme Profiles** | `templates/presets/*.json` & `presets/<name>.json` | `scss/themes/<name>.scss` & `theme.preset.json` inside exported kits |
| **CLI Command Dispatch** | `bin/xyz-scss` (`xyz-scss-gen.sh` is a thin pass-through wrapper) | None |
| **Core Engine Modules** | `lib/fs.sh`, `lib/manifest.sh`, `lib/tokens.sh`, `lib/build.sh`, `lib/export.sh`, `lib/presets.mjs` | None |
| **Interactive Studio UI & API** | `templates/studio/index.html`, `templates/studio/studio-server.mjs` | `xyz-bootstrap/index.html`, `xyz-bootstrap/scripts/studio-server.mjs` |
| **Starter Kit & Dogfood Examples** | `templates/kit/index.html`, `examples/xyz-agency/index.html` | `dist/exports/*`, `site/`, `examples/*/assets/*.css`, `*.tar.gz` |
| **Active Production Release** | Symlink `dist/release/current` (with `dist/release/old` rollback pointer) | `dist/release/builds/<timestamp>-<sha256>/` |

---

## 3. Enforcement of the 4 Laws & BSFD Pipeline

Every operation in `xyz-scss-gen` follows the **4 Laws of Running XYZ Labs** and the **5-Step BSFD Pipeline** (`Trigger -> Boundary Check -> State Mutation -> Side Effect -> Recovery / Rest`):

### Law 1 — One Owner per Piece of State
* `01-settings/` and `02-tools/` must emit **0 bytes of CSS** when compiled alone.
* `lib/manifest.sh` is the sole renderer of `scss/main.scss` from `components.manifest`.
* `studio-server.mjs` never duplicates build or export logic—every `POST /api/*` route delegates directly to `bin/xyz-scss`.

### Law 2 — Explicit States Over Loose Booleans
* Theme mode uses explicit `[data-bs-theme="light"]` / `[data-bs-theme="dark"]` attributes.
* Typography (`sans | serif | mono`) and spacing density (`compact | default | relaxed`) are finite enums validated in `lib/presets.mjs`.
* Release pointers use explicit symlink targets (`current` and `old`) rather than in-place overwrites.

### Law 3 — Pure Decisions Before Impure Mutations
* `lib/fs.sh` (`validate_slug`, `require_cmd`, `normalize_radius`) and `lib/presets.mjs` validate all inputs before disk writes.
* `templates/scss/02-tools/_validation.scss` (`assert-map-key`) halts compilation via `@error` if any partial references an undefined token key.
* `templates/studio/index.html` computes live WCAG 2.1 contrast ratios before any theme is saved or promoted.

### Law 4 — Atomic & Idempotent Writes
* `write_file()` in `lib/fs.sh` stages output to `<dest>.tmp.$$`, skips writes when `cmp -s` matches, and atomically renames via `mv -f`.
* `cmd_build()` in `lib/build.sh` compiles into an isolated `mktemp -d` staging directory, stamps a SHA-256 release ID, copies into `dist/release/builds/<id>/`, and atomically rotates `current` -> `old` via `ln -sfn`.
* `cmd_rollback()` swaps `old` and `current` atomically without recompiling.

---

## 4. Supporting Libraries & Runtime Dependencies Contract

| Dependency | Scope | Version / Constraint | Verification Role |
| :--- | :--- | :--- | :--- |
| **Bash** | Host CLI runtime | `4.0+` (`set -euo pipefail`) | Verified via `bash -n` on `bin/`, `lib/`, and `xyz-scss-gen.sh` |
| **Node.js** | Preset parser, Studio HTTP server, QA runner | `20.x+` (Native ESM, zero external server deps) | Verified via `node --check` on `lib/presets.mjs`, `studio-server.mjs`, `test-framework.mjs` |
| **Dart Sass (`sass`)** | SCSS-to-CSS compiler | Pinned exact in workspace `package.json` | Compiles compressed single-bundle CSS + source maps |
| **Stylelint (`stylelint`)** | SCSS architectural linter | `^16` (pinned exact on `init`) | Enforces `@use`/`@forward`, bans `@import`/`@extend`, max nesting depth `2`, `0` ID selectors |
| **Stylelint Standard SCSS** | Base SCSS ruleset | `stylelint-config-standard-scss@^14` | Enforces standard Sass syntax & naming conventions |
| **POSIX `tar`** | Web Studio kit bundler | Standard system binary | Streams `.tar.gz` archives from `POST /api/export-kit` |

---

## 5. Verifiable Invariants & Automated Gate Matrix

No change to `bin/`, `lib/`, `templates/`, or `tests/` is considered valid unless **every gate** below passes green:

| Gate | Invariant Verified | Enforced By | Verification Command |
| :--- | :--- | :--- | :--- |
| **G1 — Shell Syntax** | Zero syntax errors across all CLI & library scripts | `tests/verify-repo.sh` | `bash -n bin/xyz-scss xyz-scss-gen.sh lib/*.sh` |
| **G2 — Node ESM Syntax** | Zero syntax errors across preset engine, Studio server, and test runner | `tests/verify-repo.sh` | `node --check lib/presets.mjs templates/studio/studio-server.mjs tests/test-framework.mjs` |
| **G3 — Zero-Output Config** | `01-settings/_index.scss` & `02-tools/_index.scss` emit `0` bytes | `tests/test-framework.mjs` | Compiled directly via `sass.compile()` |
| **G4 — SCSS Standards** | Both workspace `scss/` and source `templates/scss/` pass Stylelint with 0 errors | `templates/config/.stylelintrc.json` | `npx stylelint "templates/scss/**/*.scss"` |
| **G5 — Locked Theme Integrity** | `core`, `emerald-studio`, and `mono-ink` compile cleanly with expected token overrides & presets | `tests/test-framework.mjs` | Verified in `dist/release/current/` |
| **G6 — Starter Kit Export** | `export-kit` emits standalone `index.html`, `assets/main.css`, and `theme.preset.json` | `tests/verify-repo.sh` | `./bin/xyz-scss export-kit emerald-studio <dir> <out>` |

### Single Verification Command

    ./tests/verify-repo.sh

If this command exits `0` with `🎉 v2.0 REPOSITORY VERIFICATION PASSED!`, the entire source of truth and its supporting libraries are verified end-to-end.
