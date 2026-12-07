# XYZ Labs SCSS Framework (`xyz-scss-gen.sh`)

`xyz-scss-gen.sh` is the **Single Source of Truth** generator, compiler, and compliance runner for the **XYZ Labs SCSS Framework**—a lightweight, stripped-down, Bootstrap-inspired UI system built for shipping clean, responsive agency and client interfaces without framework bloat.

Every scaffold, component, client theme, and production CSS release is governed by the **4 Laws of Running XYZ Labs** and verified by a **6-Gate BSFD (Boundaries · State · Failure · Determinism)** test suite.

---

## Core Principles

1. **Law 1 — One Owner per Piece of State:**
   * `scss/01-settings/` owns all design tokens (output-free Sass maps with `!default`), bridged one-way to `:root` CSS custom properties.
   * `components.manifest` owns active UI components and deterministically renders `scss/main.scss`.
   * `themes.manifest` owns client brand themes and compiles each into a single minified stylesheet under `dist/current/themes/<name>.css`.
2. **Law 2 — Explicit States Over Loose Booleans:**
   * The CLI runs an explicit state machine (`IDLE -> VALIDATING -> STAGING -> TESTING -> COMMITTED | ROLLED_BACK`).
   * UI components use explicit `data-state="idle|validating|submitting|success|error"` attributes instead of overlapping boolean classes.
3. **Law 3 — Pure Decisions Before Impure Mutations:**
   * All commands validate slugs, hex colors, units, and paths before touching disk, and support `--dry-run`.
   * Unknown Sass token lookups fail loudly at compile time via `@error`.
4. **Law 4 — Atomic & Idempotent Writes:**
   * File writes use `.tmp.$$` + atomic rename (`mv -f`).
   * Builds write to `dist/releases/<sha256>/` and atomically flip `dist/current` (preserving `dist/prev` for rollback). Re-running any command is safe and idempotent.

---

## Quick Start

```bash
chmod +x xyz-scss-gen.sh

# 1. Preview without writing to disk (Law 3)
./xyz-scss-gen.sh init ./xyz-framework --dry-run

# 2. Scaffold the framework, install pinned tools, compile, and run all 6 gates
./xyz-scss-gen.sh init ./xyz-framework

# 3. Preview the Interface Harmony Canvas in your browser
# (Optional local server for clean ?theme= URLs)
python3 -m http.server 8080 --directory ./xyz-framework
# Open: http://localhost:8080/index.html
```

---

## CLI Reference

| Command | Purpose |
| :--- | :--- |
| `./xyz-scss-gen.sh init [dir] [--dry-run]` | Scaffolds or idempotently upgrades the ITCSS/7-1 framework, installs pinned Node 20+ devDependencies, and runs all 6 compliance gates. |
| `./xyz-scss-gen.sh add-component <name> [dir] [--dry-run]` | Creates a flat, searchable BEM partial (`scss/06-components/_<name>.scss`), registers it in `components.manifest`, and regenerates `scss/main.scss`. |
| `./xyz-scss-gen.sh add-theme <name> [dir] [options] [--dry-run]` | Generates a client-branded override (`scss/themes/<name>.scss`) and registers it in `themes.manifest` without modifying core SCSS. |
| `./xyz-scss-gen.sh build [dir] [--dry-run]` | Compiles `main.css`, `styleguide.css`, and every theme in `themes.manifest` into a hashed release and atomically swaps `dist/current`. |
| `./xyz-scss-gen.sh test [dir]` | Runs the full 6-gate BSFD & Stylelint suite (including sandboxed component & theme extensibility proofs). |

### `add-theme` Options

| Flag | Default | Validation Rule |
| :--- | :--- | :--- |
| `--primary=#hex` | `#1e40af` | 6-digit hex color (auto-normalized to lowercase) |
| `--accent=#hex` | `#0ea5e9` | 6-digit hex color |
| `--dark=#hex` | `#0f172a` | 6-digit hex color (headings, nav brand, high-contrast ink) |
| `--radius=<val>` | `0.5rem` | Numeric value with `rem`, `px`, or `em` unit |

---

## Minimalist Theme Gallery (Copy-Paste Recipes)

Each theme overrides only a handful of tokens via Sass `!default` while inheriting the entire responsive grid, accessible focus rings, reading measure (`52ch–78ch`), and semantic alert palette from the core.

### 1. Emerald Studio *(Modern Organic)*
Balanced deep teal with warm amber accents and friendly rounded corners.
```bash
./xyz-scss-gen.sh add-theme emerald-studio ./xyz-framework \
  --primary=#0f766e --accent=#f59e0b --dark=#134e4a --radius=0.75rem
```
*Preview:* `index.html?theme=emerald-studio`

### 2. Mono Ink *(Architectural Monochrome)*
Ultra-clean gallery minimalism—high-contrast graphite ink and crisp, subtle corners.
```bash
./xyz-scss-gen.sh add-theme mono-ink ./xyz-framework \
  --primary=#18181b --accent=#52525b --dark=#09090b --radius=0.125rem
```
*Preview:* `index.html?theme=mono-ink`

### 3. Swiss Signal *(International Typographic)*
Zero-radius brutalist clarity with a single bold signal-red primary action color.
```bash
./xyz-scss-gen.sh add-theme swiss-signal ./xyz-framework \
  --primary=#dc2626 --accent=#111827 --dark=#09090b --radius=0rem
```
*Preview:* `index.html?theme=swiss-signal`

### 4. Warm Editorial *(Studio & Publishing)*
Earthy terracotta and muted ochre paired with warm charcoal typography.
```bash
./xyz-scss-gen.sh add-theme warm-editorial ./xyz-framework \
  --primary=#9a3412 --accent=#d97706 --dark=#292524 --radius=0.375rem
```
*Preview:* `index.html?theme=warm-editorial`

### 5. Nordic Slate *(Calm SaaS / B2B)*
Restrained slate tones designed for low-noise dashboards and documentation sites.
```bash
./xyz-scss-gen.sh add-theme nordic-slate ./xyz-framework \
  --primary=#334155 --accent=#0284c7 --dark=#0f172a --radius=0.5rem
```
*Preview:* `index.html?theme=nordic-slate`

### 6. Soft Botanical *(Wellness & Lifestyle)*
Muted moss greens with generous, soft container radii.
```bash
./xyz-scss-gen.sh add-theme soft-botanical ./xyz-framework \
  --primary=#3f6212 --accent=#65a30d --dark=#1a2e05 --radius=1rem
```
*Preview:* `index.html?theme=soft-botanical`

### Generate All 6 Themes at Once
```bash
./xyz-scss-gen.sh add-theme emerald-studio ./xyz-framework --primary=#0f766e --accent=#f59e0b --dark=#134e4a --radius=0.75rem
./xyz-scss-gen.sh add-theme mono-ink       ./xyz-framework --primary=#18181b --accent=#52525b --dark=#09090b --radius=0.125rem
./xyz-scss-gen.sh add-theme swiss-signal   ./xyz-framework --primary=#dc2626 --accent=#111827 --dark=#09090b --radius=0rem
./xyz-scss-gen.sh add-theme warm-editorial ./xyz-framework --primary=#9a3412 --accent=#d97706 --dark=#292524 --radius=0.375rem
./xyz-scss-gen.sh add-theme nordic-slate   ./xyz-framework --primary=#334155 --accent=#0284c7 --dark=#0f172a --radius=0.5rem
./xyz-scss-gen.sh add-theme soft-botanical ./xyz-framework --primary=#3f6212 --accent=#65a30d --dark=#1a2e05 --radius=1rem

# Compile all themes atomically and verify all 6 gates
./xyz-scss-gen.sh test ./xyz-framework
```

Then switch themes instantly in your browser via query string:
* `index.html` *(XYZ Labs Core)*
* `index.html?theme=emerald-studio`
* `index.html?theme=mono-ink`
* `index.html?theme=swiss-signal`
* `index.html?theme=warm-editorial`
* `index.html?theme=nordic-slate`
* `index.html?theme=soft-botanical`

---

## Deepening a Client Theme (Beyond CLI Flags)

Once `add-theme` generates `scss/themes/<name>.scss`, you can open it and override any key from `$colors`, `$layout`, or `$spacing` without touching core files. `add-theme` is idempotent and will never overwrite your custom edits:

```scss
// scss/themes/warm-editorial.scss
@use '../01-settings' as s with (
  $color-overrides: (
    'brand-primary': #9a3412,
    'brand-accent': #d97706,
    'brand-dark': #292524,
    'surface': #fafaf9,        // Warm paper background
    'surface-muted': #f5f5f4,  // Subtle stone tint
    'border': #e7e5e4,
  ),
  $layout-overrides: (
    'radius-md': 0.375rem,
    'container-max': 68rem,
  )
);
@use '../main';
```

Run `./xyz-scss-gen.sh build ./xyz-framework` (or `test`) to emit the updated single-file bundle at `dist/current/themes/warm-editorial.css`.

### Using a Compiled Theme in Production HTML
Drop a single `<link>` tag into any client site—no extra HTTP requests, no runtime JS required:

```html
<link rel="stylesheet" href="dist/current/themes/warm-editorial.css" />
```

---

## Architecture Map (ITCSS + 7-1 Hybrid)

```text
xyz-framework/
├── components.manifest        # Law 1 owner: active Layer 06 components
├── themes.manifest            # Law 1 owner: active client themes
├── index.html                 # Interface Harmony Canvas (+ live ?theme= & token sliders)
├── dist/
│   ├── current -> releases/<sha256>/   # Atomic active release pointer
│   ├── prev    -> releases/<old>/      # Previous release pointer for rollback
│   └── releases/<sha256>/
│       ├── main.css           # Minified XYZ Labs core bundle
│       ├── styleguide.css     # Canvas-only toolbar & swatch styles
│       └── themes/<name>.css  # Minified standalone client bundles
└── scss/
    ├── 01-settings/           # Output-free Sass maps (!default)
    ├── 02-tools/              # Output-free functions, mixins, @error guards
    ├── 03-generic/            # Box-sizing & reset
    ├── 04-elements/           # :root CSS vars bridge, base typography, fluid media
    ├── 05-objects/            # OOCSS layout primitives (.o-container, .o-grid, .o-stack, .o-media)
    ├── 06-components/         # Flat, searchable BEM modules (.c-btn, .c-nav, .c-field, .c-card)
    ├── 07-utilities/          # Accessibility & trumps (.u-skip-link, .u-sr-only, .u-hidden)
    ├── themes/                # Client !default override entry points
    ├── main.scss              # Auto-generated from components.manifest
    └── styleguide.scss        # Separate styleguide entry point
```

---

## The 6 Automated BSFD Gates (`test`)

Running `./xyz-scss-gen.sh test ./xyz-framework` verifies every rule automatically:

1. **Gate 1 (Law 1):** `01-settings` and `02-tools` compile to `0` bytes of CSS.
2. **Gate 2 (Sass Standards):** Stylelint passes with zero `@import`, zero `@extend`, shallow nesting, and flat searchable BEM.
3. **Gate 3 (Law 3):** Unknown token keys trigger compile-time `@error` before any CSS is emitted.
4. **Gate 4 (Law 4):** Two consecutive builds produce identical SHA-256 hashes and flip `dist/current` atomically.
5. **Gate 5 (Component Proof):** Sandboxed `add-component` passes `--dry-run`, lint, build, and idempotency.
6. **Gate 6 (Theme Proof):** Sandboxed `add-theme` rejects invalid hex colors, passes `--dry-run`, merges client overrides with untouched core defaults, passes Stylelint, and proves idempotency.