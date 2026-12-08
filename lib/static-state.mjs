#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';

const [wsDir, outDir] = process.argv.slice(2);
const readList = (p) => fs.existsSync(p)
  ? fs.readFileSync(p, 'utf8').split('\n').map((l) => l.trim()).filter((l) => l && !l.startsWith('#'))
  : [];

const presets = {};
const pDir = path.join(wsDir, 'presets');
for (const f of fs.readdirSync(pDir).filter((x) => x.endsWith('.json'))) {
  const o = JSON.parse(fs.readFileSync(path.join(pDir, f), 'utf8'));
  presets[o.name || f.replace('.json', '')] = o;
}

const cDir = path.join(wsDir, 'scss/06-components');
const allComponents = fs.readdirSync(cDir)
  .filter((f) => f.startsWith('_') && f.endsWith('.scss'))
  .map((f) => f.slice(1, -5))
  .sort();

const state = {
  mode: 'static',
  themes: readList(path.join(wsDir, 'themes.manifest')),
  activeComponents: readList(path.join(wsDir, 'components.manifest')),
  allComponents,
  presets,
  currentRelease: 'static-build',
  oldRelease: null,
};

fs.writeFileSync(path.join(outDir, 'state.json'), JSON.stringify(state, null, 2) + '\n');
