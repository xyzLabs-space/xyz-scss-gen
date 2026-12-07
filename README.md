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
  --primary=#9a3412 --accent=#d97706 --dark=#2