#!/usr/bin/env node
// Single Responsibility: Parse & validate JSON theme profiles and sync components.manifest.
import fs from 'node:fs';
import path from 'node:path';

const [presetPath, targetDir] = process.argv.slice(2);
if (!presetPath || !targetDir) {
  console.error('Usage: node lib/presets.mjs <preset.json> <target_dir>');
  process.exit(1);
}

const raw = fs.readFileSync(presetPath, 'utf8');
const p = JSON.parse(raw);

const name = String(p.name || 'custom').trim();
const primary = String(p.primary || '#0d6efd').trim().toLowerCase();
const secondary = String(p.secondary || '#6c757d').trim().toLowerCase();
const dark = String(p.dark || '#212529').trim().toLowerCase();
const radius = String(p.radius ?? '0.375rem').trim();

if (Array.isArray(p.components) && p.components.length > 0) {
  const lines = [`# Active Components (preset ${name})`, ...p.components];
  fs.writeFileSync(path.join(targetDir, 'components.manifest'), `${lines.join('\n')}\n`);
}

process.stdout.write([name, primary, secondary, dark, radius].join('|'));
