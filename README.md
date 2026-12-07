# XYZ Labs Bootstrap 5.3 SCSS Framework & Theme Studio

A minimalist, modular, Bootstrap 5.3-based SCSS framework and interactive **Theme Studio** built for **lazy-mode front-end development**.

Open `index.html` in your browser, tweak colors, corner radii, and active components live, and generate reusable **JSON theme profiles** (`presets/*.json`) or standalone production stylesheets—covering light/dark mode, typography, 12-column responsive grids, forms, tables, navigation, cards, alerts, native modals, and utilities in a single minified CSS file.

---

## Why This Exists

* **Zero-Friction Prototyping ("Lazy Mode"):** Use familiar Bootstrap 5.3 classes (`.container`, `.row`, `.col-md-4`, `.btn-primary`, `.card`, `.form-control`, `[data-bs-theme="dark"]`) without shipping 200KB+ of unused bloat.
* **Three Workflows, One Source of Truth:** Generate themes and custom core builds via the **Web Theme Studio (`index.html`)**, **CLI flags**, or **pre-configured JSON profile files** (`presets/*.json`).
* **Strict Separation of Concerns:** Output-free Sass maps (`01-settings/` & `02-tools/`) own all design tokens; manifests own active components and themes; release pointers (`dist/release/current` & `dist/release/old`) isolate builds from live previews.
* **Built-In Safety Net:** Every build rotates `dist/release/current` -> `dist/release/old` with one-command rollback, backed by automated Stylelint and zero-output config checks.

---

## Quick Start

```bash
chmod +x ./xyz-scss-gen.sh

# 1. Scaffold the framework, install pinned tools, compile all 3 default themes, and run checks
./xyz-scss-gen.sh init ./xyz-bootstrap

# 2. Launch the interactive Web Theme Studio (default port: 8080)
./xyz-scss-gen.sh serve ./xyz-bootstrap
```

Open your browser to preview the **3 locked-in default themes**:

| Theme | Preview URL | Primary | Secondary | Dark | Radius |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Core** *(Bootstrap 5.3)* | `http://localhost:8080/index.html` | `#0d6efd` | `#6c757d` | `#212529` | `0.375rem` |
| **Emerald Studio** | `http://localhost:8080/index.html?theme=emerald-studio` | `#0f766e` | `#475569` | `#134e4a` | `0.5rem` |
| **Mono Ink** | `http://localhost:8080/index.html?theme=mono-ink` | `#18181b` | `#52525b` | `#09090b` | `0.125rem` |

---

## Repository Artifacts & Architecture

Every file in the workspace has a single, clear responsibility following the **ITCSS + 7-1 Hybrid** pattern:

```text
xyz-scss-gen/
├── xyz-scss-gen.sh                  # Portable CLI generator, compiler, and release manager
├── README.md                        # Repository documentation & architectural blueprint
└── xyz-bootstrap/                   # Generated framework & studio workspace
    ├── index.html                   # Interactive Theme Studio + full Bootstrap 5.3 kitchen sink
    ├── components.manifest          # Source of truth: active Layer 06 components (renders main.scss)
    ├── themes.manifest              # Source of truth: registered standalone client themes
    ├── package.json                 # Pinned Node 20+ devDependencies (sass, stylelint@^16)
    ├── .stylelintrc.json            # Enforces @use encapsulation, no @extend/@import, shallow depth
    ├── presets/                     # Portable JSON Theme Profiles (import/export/CLI-ready)
    │   ├── core.json                # Locked default: Bootstrap 5.3 Core
    │   ├── emerald-studio.json      # Locked default: Emerald Studio
    │   └── mono-ink.json            # Locked default: Mono Ink
    ├── scripts/
    │   ├── studio-server.mjs        # Zero-dependency Node HTTP server + /api/* build bridge
    │   └── test-framework.mjs       # Automated verification suite (zero-output, lint, builds, presets)
    ├── scss/
    │   ├── 01-settings/             # Output-free Sass maps (!default): _colors, _typography, _layout
    │   ├── 02-tools/                # Output-free functions, contrast/tint/shade math, mixins, @error guards
    │   ├── 03-generic/              # Bootstrap 5.3 _reboot.scss
    │   ├── 04-elements/             # :root light/dark CSS custom property bridge + typography scale
    │   ├── 05-objects/              # .container, .container-fluid, 12-column responsive Flex Grid
    │   ├── 06-components/           # Opt-in modules: buttons, forms, tables, nav, cards, feedback, overlays
    │   ├── 07-utilities/            # Minimalist spacing, flex, color, typography & a11y helpers
    │   ├── themes/                  # Client !default override entry points (<name>.scss)
    │   ├── main.scss                # Auto-generated from components.manifest
    │   └── styleguide.scss          # Studio-only toolbar & grid specimen styles (never in prod CSS)
    └── dist/
        └── release/
            ├── current -> builds/<timestamp>-<sha>/   # Active release symlink
            ├── old     -> builds/<previous>/          # Previous release symlink (instant rollback)
            └── builds/<timestamp>-<sha>/
                ├── main.css                           # Minified Core bundle (+ .map)
                ├── styleguide.css                     # Minified Studio UI styles
                └── themes/<name>.css                  # Standalone minified client theme bundles
```

---

## Using the Web Theme Studio (`index.html`)

When running `./xyz-scss-gen.sh serve ./xyz-bootstrap`, `index.html` connects to `scripts/studio-server.mjs` and acts as a visual profile generator:

1. **Inspect & Switch Themes:** Use the top dropdown to switch between `core`, `emerald-studio`, `mono-ink`, or any custom theme you create. Toggle **Light / Dark** to verify `[data-bs-theme="dark"]` contrast automatically.
2. **Live Token Tweaking:** Adjust **Primary**, **Secondary**, **Dark**, and **Border Radius** sliders to preview changes instantaneously via CSS custom properties.
3. **Opt-In Component Pruning:** Check or uncheck Layer 06 modules (`buttons`, `forms`, `tables`, `nav`, `cards`, `feedback`, `overlays`) to shrink your compiled CSS to only what your project uses.
4. **Generate & Ship:**
   * **Save Theme & Release:** Saves `presets/<name>.json` + `scss/themes/<name>.scss`, compiles a standalone `dist/release/current/themes/<name>.css`, and rotates `current` -> `old`.
   * **Promote to Core `main.css`:** Writes your active tokens and component selections directly into `scss/01-settings/` and `components.manifest`, recompiling `dist/release/current/main.css` as your new baseline framework.
   * **Export Preset JSON:** Downloads your current configuration as `<name>.json` so you can version-control it or apply it to another project.
   * **Rollback to Old:** Immediately flips `dist/release/old` back to `dist/release/current`.

### Dropping a Generated Theme into Any HTML Project

Each compiled theme is a completely self-contained stylesheet (no external Bootstrap CDN or runtime JS required):

```html
<!DOCTYPE html>
<html lang="en" data-bs-theme="light">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <link rel="stylesheet" href="dist/release/current/themes/emerald-studio.css" />
</head>
<body>
  <main class="container py-5">
    <h1 class="display-5 fw-semibold">Ready in 30 Seconds</h1>
    <button class="btn btn-primary">Launch</button>
  </main>
</body>
</html>
```

---

## Theme Profile Schema (`presets/*.json`)

Theme profiles are plain JSON files that capture every customizable scope of a build:

```json
{
  "name": "ocean-minimal",
  "primary": "#0369a1",
  "secondary": "#475569",
  "dark": "#0c4a6e",
  "radius": "0.5rem",
  "components": [
    "buttons",
    "forms",
    "tables",
    "nav",
    "cards",
    "feedback",
    "overlays"
  ]
}
```

Apply any profile from the CLI to build it as a standalone theme, or pass `--promote` to bake it directly into core `main.css`:

```bash
# Build as a standalone theme (dist/release/current/themes/ocean-minimal.css)
./xyz-scss-gen.sh apply-preset ./xyz-bootstrap/presets/ocean-minimal.json ./xyz-bootstrap

# Promote profile directly into core dist/release/current/main.css
./xyz-scss-gen.sh apply-preset ./xyz-bootstrap/presets/ocean-minimal.json ./xyz-bootstrap --promote
```

---

## CLI Reference

| Command | Description |
| :--- | :--- |
| `./xyz-scss-gen.sh init [dir]` | Scaffolds the workspace, installs Node 20+ devDependencies, compiles all 3 default themes, and runs `test`. |
| `./xyz-scss-gen.sh serve [dir] [port]` | Starts the local Theme Studio server (default port `8080`). |
| `./xyz-scss-gen.sh add-theme <name> [dir] [flags]` | Generates `scss/themes/<name>.scss` + `presets/<name>.json`, registers in `themes.manifest`, and builds. |
| `./xyz-scss-gen.sh add-component <name> [dir]` | Creates `scss/06-components/_<name>.scss`, wires it into `components.manifest` + `main.scss`, and builds. |
| `./xyz-scss-gen.sh apply-preset <file.json> [dir] [--promote]` | Applies a JSON profile as a theme (or promotes it to core `main.css` with `--promote`). |
| `./xyz-scss-gen.sh promote <theme_name> [dir]` | Shortcut to promote `presets/<theme_name>.json` into core `main.css`. |
| `./xyz-scss-gen.sh build [dir]` | Compiles `main.css`, `styleguide.css`, and all registered themes; rotates `dist/release/current` -> `old`. |
| `./xyz-scss-gen.sh rollback [dir]` | Swaps `dist/release/old` back to `dist/release/current`. |
| `./xyz-scss-gen.sh test [dir]` | Verifies zero-output settings/tools, Stylelint rules, compiled theme bundles, and preset files. |

### `add-theme` Flags

| Flag | Default | Notes |
| :--- | :--- | :--- |
| `--primary=#hex` | `#0d6efd` | Primary brand action color (auto-generates subtle bg, border, emphasis, and dark-mode tints) |
| `--secondary=#hex` | `#6c757d` | Secondary/muted UI color |
| `--dark=#hex` | `#212529` | High-contrast dark surface & text accent |
| `--radius=<val>` | `0.375rem` | Global border radius (`0`, `0.125rem`, `0.5rem`, `6px`, etc.; zero values auto-normalize to `0`) |

---

## Local Studio API (`scripts/studio-server.mjs`)

For tooling or future UI integrations, the local studio server exposes four JSON endpoints:

| Method & Route | Purpose |
| :--- | :--- |
| `GET /api/state` | Returns registered themes, active/available components, all `presets/*.json`, and `current`/`old` release IDs. |
| `POST /api/themes` | Writes `presets/<name>.json` and invokes `apply-preset` to publish a new standalone theme release. |
| `POST /api/promote` | Writes `presets/core.json` and invokes `apply-preset --promote` to rebuild core `main.css`. |
| `POST /api/rollback` | Invokes `rollback` to swap `dist/release/old` back to `dist/release/current`. |

---

## XYZ Labs Engineering Standards & Guardrails

1. **Output-Free Configuration:** `scss/01-settings/` and `scss/02-tools/` must