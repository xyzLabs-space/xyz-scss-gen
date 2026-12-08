import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

const rootDir = process.cwd();
const port = Number(process.env.PORT || 8080);
const genScript = process.env.XYZ_GENERATOR_SCRIPT;
const mime = { '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.map': 'application/json', '.js': 'application/javascript', '.json': 'application/json' };
const readList = (p) => fs.existsSync(p) ? fs.readFileSync(p, 'utf8').split('\n').map((l) => l.trim()).filter((l) => l && !l.startsWith('#')) : [];
const linkBase = (p) => { try { return path.basename(fs.readlinkSync(p)); } catch { return null; } };

function getState() {
  const presets = {};
  const pDir = path.join(rootDir, 'presets');
  if (fs.existsSync(pDir)) {
    for (const f of fs.readdirSync(pDir).filter((x) => x.endsWith('.json'))) {
      try { const o = JSON.parse(fs.readFileSync(path.join(pDir, f), 'utf8')); presets[o.name || f.replace('.json', '')] = o; } catch {}
    }
  }
  const cDir = path.join(rootDir, 'scss/06-components');
  const allComponents = fs.existsSync(cDir) ? fs.readdirSync(cDir).filter((f) => f.startsWith('_') && f.endsWith('.scss')).map((f) => f.slice(1, -5)).sort() : [];
  return {
    themes: readList(path.join(rootDir, 'themes.manifest')),
    activeComponents: readList(path.join(rootDir, 'components.manifest')),
    allComponents,
    presets,
    currentRelease: linkBase(path.join(rootDir, 'dist/release/current')),
    oldRelease: linkBase(path.join(rootDir, 'dist/release/old')),
  };
}

const readBody = (req) => new Promise((res, rej) => {
  let d = ''; req.on('data', (c) => { d += c; });
  req.on('end', () => { try { res(JSON.parse(d || '{}')); } catch (e) { rej(e); } });
});
const sendJson = (res, code, obj) => { res.writeHead(code, { 'Content-Type': 'application/json' }); res.end(JSON.stringify(obj)); };

http.createServer(async (req, res) => {
  const url = new URL(req.url, `http://localhost:${port}`);
  try {
    if (req.method === 'GET' && url.pathname === '/api/state') return sendJson(res, 200, getState());
    if (req.method === 'POST' && url.pathname === '/api/themes') {
      const body = await readBody(req);
      const pFile = path.join(rootDir, 'presets', `${body.name}.json`);
      fs.writeFileSync(pFile, JSON.stringify(body, null, 2) + '\n');
      execFileSync('bash', [genScript, 'apply-preset', pFile, rootDir], { stdio: 'pipe' });
      return sendJson(res, 200, { ok: true, state: getState() });
    }
    if (req.method === 'POST' && url.pathname === '/api/promote') {
      const body = await readBody(req);
      const pFile = path.join(rootDir, 'presets', 'core.json');
      fs.writeFileSync(pFile, JSON.stringify({ ...body, name: 'core' }, null, 2) + '\n');
      execFileSync('bash', [genScript, 'apply-preset', pFile, rootDir, '--promote'], { stdio: 'pipe' });
      return sendJson(res, 200, { ok: true, state: getState() });
    }
    if (req.method === 'POST' && url.pathname === '/api/export-kit') {
      const body = await readBody(req);
      const theme = String(body.theme || 'core').trim();
      const exportsDir = path.join(rootDir, 'dist', 'exports');
      const kitName = theme + '-starter-kit';
      const outDir = path.join(exportsDir, kitName);
      execFileSync('bash', [genScript, 'export-kit', theme, rootDir, outDir], { stdio: 'pipe' });
      const tarBuf = execFileSync('tar', ['-czf', '-', '-C', exportsDir, kitName]);
      res.writeHead(200, {
        'Content-Type': 'application/gzip',
        'Content-Disposition': 'attachment; filename="' + kitName + '.tar.gz"',
      });
      return res.end(tarBuf);
    }
    if (req.method === 'POST' && url.pathname === '/api/rollback') {
      execFileSync('bash', [genScript, 'rollback', rootDir], { stdio: 'pipe' });
      return sendJson(res, 200, { ok: true, state: getState() });
    }
  } catch (err) {
    return sendJson(res, 400, { error: err.stderr ? err.stderr.toString() : err.message });
  }

  const filePath = path.join(rootDir, url.pathname === '/' ? 'index.html' : url.pathname);
  if (fs.existsSync(filePath) && fs.statSync(filePath).isFile()) {
    res.writeHead(200, { 'Content-Type': mime[path.extname(filePath)] || 'application/octet-stream' });
    fs.createReadStream(filePath).pipe(res);
  } else {
    res.writeHead(404, { 'Content-Type': 'text/plain' }); res.end('Not found');
  }
}).listen(port, () => {
  console.log(`🎨 XYZ Labs Theme Studio running at http://localhost:${port}`);
  console.log(`   Core:           http://localhost:${port}/index.html`);
  console.log(`   Emerald Studio: http://localhost:${port}/index.html?theme=emerald-studio`);
  console.log(`   Mono Ink:       http://localhost:${port}/index.html?theme=mono-ink`);
});
