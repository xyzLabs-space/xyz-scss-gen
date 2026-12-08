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
