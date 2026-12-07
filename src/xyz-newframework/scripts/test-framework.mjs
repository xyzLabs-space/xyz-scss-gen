import { execSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { cpSync, mkdirSync, mkdtempSync, readFileSync, rmSync, existsSync, symlinkSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import * as sass from 'sass';

const projectRoot = resolve(process.cwd());
const generatorScript = process.env.XYZ_GENERATOR_SCRIPT;

console.log('🛡️  Running XYZ Labs Pure-SCSS 6-Gate BSFD Compliance Suite...\n');

// GATE 1: Law 1 — Settings & Tools emit 0 bytes of CSS
for (const file of ['scss/01-settings/_index.scss', 'scss/02-tools/_index.scss']) {
  const res = sass.compile(join(projectRoot, file));
  if (res.css.trim().length !== 0) {
    throw new Error(`GATE 1 FAILED (Law 1): ${file} emitted CSS output.`);
  }
}
console.log('✅ Gate 1 PASSED: 01-settings & 02-tools emit 0 bytes (pure single-source config).');

// GATE 2: Notebook Sass Standards — Stylelint (no @import, no @extend, shallow nesting, flat selectors)
execSync('npx stylelint "scss/**/*.scss"', { cwd: projectRoot, stdio: 'inherit' });
console.log('✅ Gate 2 PASSED: Stylelint clean (no @import, no @extend, shallow nesting).');

// GATE 3: Law 3 — Fail-Loud Pure Boundary Check (@error on unknown token)
let failedLoudly = false;
try {
  sass.compileString(`@use 'scss/02-tools' as t; .x { color: t.color('does-not-exist'); }`, {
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

// GATE 4: Law 4 — Deterministic & Atomic Build + Pure Core Selector Verification
const hashFile = (p) => createHash('sha256').update(readFileSync(p)).digest('hex');
execSync(`bash "${generatorScript}" build "${projectRoot}"`, { stdio: 'pipe' });
const cssPath = join(projectRoot, 'dist/current/main.css');
if (!existsSync(cssPath)) {
  throw new Error('GATE 4 FAILED: dist/current/main.css missing after atomic swap.');
}
const compiledMain = readFileSync(cssPath, 'utf8');
for (const expected of ['.xyz-u-1-24', '.xyz-u-1-5', '.xyz-button-primary', '.xyz-form-aligned', '.xyz-menu-horizontal', '.xyz-table-striped']) {
  if (!compiledMain.includes(expected)) {
    throw new Error(`GATE 4 FAILED: Expected Pure-inspired selector "${expected}" missing from main.css.`);
  }
}
const hash1 = hashFile(cssPath);
execSync(`bash "${generatorScript}" build "${projectRoot}"`, { stdio: 'pipe' });
const hash2 = hashFile(cssPath);
if (hash1 !== hash2) {
  throw new Error(`GATE 4 FAILED (Determinism): Build hashes drifted (${hash1} vs ${hash2}).`);
}
console.log(`✅ Gate 4 PASSED: Pure core verified, atomic dist/current swap deterministic (sha256:${hash1.slice(0, 12)}).`);

// GATES 5 & 6: Isolated Sandbox Proof for Component + Client Theme Extensibility
const sandbox = mkdtempSync(join(tmpdir(), 'xyz-pure-proof-'));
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
  if (!readFileSync(join(sandbox, 'dist/current/main.css'), 'utf8').includes('.xyz-badge')) {
    throw new Error('GATE 5b FAILED: .xyz-badge missing from compiled dist/current/main.css.');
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

  execSync(`bash "${generatorScript}" add-theme acme "${sandbox}" --primary=#0f766e --accent=#f59e0b --dry-run`, { stdio: 'pipe' });
  if (existsSync(join(sandbox, 'scss/themes/acme.scss'))) {
    throw new Error('GATE 6b FAILED (Law 3): add-theme --dry-run mutated disk!');
  }

  execSync(`bash "${generatorScript}" add-theme acme "${sandbox}" --primary=#0f766e --accent=#f59e0b --radius=6px`, { stdio: 'pipe' });
  execSync('npx stylelint "scss/**/*.scss"', { cwd: sandbox, stdio: 'pipe' });
  execSync(`bash "${generatorScript}" build "${sandbox}"`, { stdio: 'pipe' });

  const themeCssPath = join(sandbox, 'dist/current/themes/acme.css');
  if (!existsSync(themeCssPath)) {
    throw new Error('GATE 6c FAILED: dist/current/themes/acme.css was not compiled.');
  }
  const themeCss = readFileSync(themeCssPath, 'utf8');
  if (!/--xyz-color-brand-primary:\s*#0f766e/i.test(themeCss) || !/--xyz-color-danger:\s*#b94a48/i.test(themeCss)) {
    throw new Error('GATE 6c FAILED: Theme CSS did not merge client overrides with untouched Pure core defaults.');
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

console.log('\n🎉 ALL 6 GATES GREEN — Pure-inspired SCSS framework & theme engine verified.');
