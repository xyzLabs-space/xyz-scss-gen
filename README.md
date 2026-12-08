# XYZ Labs Bootstrap 5.3 SCSS Framework & Theme Studio (v2.0)

A minimalist, modular, Bootstrap 5.3-based SCSS framework and interactive **Theme Studio** built for **lazy-mode front-end development**.

Open `index.html` in your browser, tweak colors, corner radii, and active components live, and generate reusable **JSON theme profiles** (`presets/*.json`) or standalone production stylesheets—covering light/dark mode, typography, 12-column responsive grids, forms, tables, navigation, cards, alerts, native modals, and utilities in a single minified CSS file.

---

## Quick Start

```bash
# 1. Scaffold the framework, compile the 3 locked default themes, and run checks
./bin/xyz-scss init ./xyz-bootstrap
# (Backwards-compatible wrapper also works: ./xyz-scss-gen.sh init ./xyz-bootstrap)

# 2. Launch the interactive Web Theme Studio (default port: 8080)
./bin/xyz-scss serve ./xyz-bootstrap
```

Preview the **3 locked-in default themes**:

| Theme | Preview URL | Primary | Secondary | Dark | Radius |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Core** *(Bootstrap 5.3)* | `http://localhost:8080/index.html` | `#0d6efd` | `#6c757d` | `#212529` | `0.375rem` |
| **Emerald Studio** | `http://localhost:8080/index.html?theme=emerald-studio` | `#0f766e` | `#475569` | `#134e4a` | `0.5rem` |
| **Mono Ink** | `http://localhost:8080/index.html?theme=mono-ink` | `#18181b` | `#52525b` | `#09090b` | `0.125rem` |

---

## v2.0 Modular Repository Architecture

Separated by concern so templates can be edited with full IDE syntax highlighting and linted directly:

```text
xyz-scss-gen/
├── bin/
│   └── xyz-scss                      # Thin CLI entry point (argument parsing & command dispatch)
├── xyz-scss-gen.sh                   # Backwards-compatible wrapper delegating to bin/xyz-scss
├── lib/
│   ├── fs.sh                         # Atomic write_file(), normalize_radius(), slug validation
│   ├── manifest.sh                   # Manifest registration & deterministic main.scss rendering
│   ├── tokens.sh                     # Core Sass map token writer & client theme override generator
│   ├── build.sh                      # Dart Sass compilation, dist/release/<current,old> rotation, serve, test
│   └── presets.mjs                   # Pure Node JSON profile parser & components.manifest sync
├── templates/
│   ├── config/                       # Default components.manifest, themes.manifest, .stylelintrc.json, package.json
│   ├── presets/                      # Locked JSON profiles: core.json, emerald-studio.json, mono-ink.json
│   ├── scss/                         # Real ITCSS / 7-1 Bootstrap 5.3 SCSS partials (01-settings -> 07-utilities)
│   └── studio/                       # Web Theme Studio UI (index.html) & local server (studio-server.mjs)
└── tests/
    ├── test-framework.mjs            # Workspace verification suite (zero-output, Stylelint, builds, presets)
    └── verify-repo.sh                # Repo-level QA (bash/node syntax, sandboxed init+test, template linting)
```

---

## Using the Web Theme Studio (`index.html`)

When running `./bin/xyz-scss serve ./xyz-bootstrap`, `index.html` connects to `scripts/studio-server.mjs`:

1. **Switch & Inspect:** Toggle between `core`, `emerald-studio`, `mono-ink`, or custom themes, and switch **Light / Dark** (`[data-bs-theme]`) live.
2. **Tweak Tokens:** Adjust **Primary**, **Secondary**, **Dark**, and **Border Radius** with instant CSS custom property previews.
3. **Prune Components:** Toggle Layer 06 modules (`buttons`, `forms`, `tables`, `nav`, `cards`, `feedback`, `overlays`) to ship only the CSS you need.
4. **Release & Rollback:**
   * **Save Theme & Release:** Generates `presets/<name>.json`, `scss/themes/<name>.scss`, and `dist/release/current/themes/<name>.css`.
   * **Promote to Core `main.css`:** Writes active tokens and component selections into `scss/01-settings/` and rebuilds `dist/release/current/main.css`.
   * **Rollback to Old:** Swaps `dist/release/old` back to `dist/release/current`.
   * **Export Preset JSON:** Downloads a portable `<name>.json` profile for reuse via CLI.

---

## CLI Reference

| Command | Description |
| :--- | :--- |
| `./bin/xyz-scss init [dir]` | Scaffolds a workspace from `templates/`, installs pinned devDependencies, builds, and runs `test`. |
| `./bin/xyz-scss serve [dir] [port]` | Starts the local Theme Studio server (default port `8080`). |
| `./bin/xyz-scss add-theme <name> [dir] [flags]` | Creates `scss/themes/<name>.scss` + `presets/<name>.json`, registers in `themes.manifest`, and builds. |
| `./bin/xyz-scss add-component <name> [dir]` | Scaffolds `scss/06-components/_<name>.scss`, wires into `components.manifest` + `main.scss`, and builds. |
| `./bin/xyz-scss apply-preset <file.json> [dir] [--promote]` | Applies a JSON profile as a theme (or promotes it to core `main.css` with `--promote`). |
| `./bin/xyz-scss promote <theme_name> [dir]` | Shortcut to promote `presets/<theme_name>.json` into core `main.css`. |
| `./bin/xyz-scss build [dir]` | Compiles `main.css`, `styleguide.css`, and all themes; rotates `dist/release/current` -> `old`. |
| `./bin/xyz-scss rollback [dir]` | Swaps `dist/release/old` back to `dist/release/current`. |
| `./bin/xyz-scss test [dir]` | Runs `test-framework.mjs` inside the workspace. |
| `./tests/verify-repo.sh` | Runs full repo-level syntax, template Stylelint, and sandboxed end-to-end QA. |

---

## Next Milestones

* **`export-kit` Command & Studio Button:** One-click export of a self-contained starter folder/zip (`main.css`, `preset.json`, starter `index.html`).
* **Expanded Profile Scope:** Font-stack presets, spacing density modes, and live WCAG contrast QA badges in `index.html`.
* **XYZ Labs Agency Landing Page:** Dogfood the framework on a production landing page to refine utility and component coverage.
