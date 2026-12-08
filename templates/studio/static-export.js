function mixHex(hexA, hexB, weightPct) {
  const a = hexToRgb(hexA);
  const b = hexToRgb(hexB);
  const w = weightPct / 100;
  const out = a.map((v, i) => Math.round(v * w + b[i] * (1 - w)));
  return '#' + out.map((v) => v.toString(16).padStart(2, '0')).join('');
}

function contrastHex(hex) {
  const [r, g, b] = hexToRgb(hex);
  const max = Math.max(r, g, b) / 255;
  const min = Math.min(r, g, b) / 255;
  return (((max + min) / 2) * 100) > 58 ? '#000000' : '#ffffff';
}

function rgbStr(hex) {
  return hexToRgb(hex).join(', ');
}

async function downloadCompiledCss() {
  const p = getPayload();
  const slug = (p.name || 'custom-theme').toLowerCase().replace(/[^a-z0-9-]/g, '-');
  statusEl.textContent = 'Baking ' + slug + '.css...';
  const baseRes = await fetch('dist/release/current/main.css');
  if (!baseRes.ok) { alert('Could not load base main.css'); return; }
  const baseCss = await baseRes.text();

  const fontMap = {
    sans: "system-ui, -apple-system, 'Segoe UI', 'Roboto', 'Helvetica Neue', 'Arial', sans-serif",
    serif: "'Georgia', 'Cambria', 'Times New Roman', 'Times', serif",
    mono: "'SFMono-Regular', 'Menlo', 'Monaco', 'Consolas', 'Courier New', monospace",
  };
  const gutterMap = { compact: '1.125rem', default: '1.5rem', relaxed: '1.875rem' };
  const colors = { primary: p.primary, secondary: p.secondary, dark: p.dark };

  let rootVars = '';
  let darkVars = '';
  let compOverrides = '';
  for (const [k, hex] of Object.entries(colors)) {
    const fg = contrastHex(hex);
    const hoverBg = mixHex('#000000', hex, 15);
    rootVars += '--bs-' + k + ':' + hex + ';--bs-' + k + '-rgb:' + rgbStr(hex)
      + ';--bs-' + k + '-text-emphasis:' + mixHex('#000000', hex, 60)
      + ';--bs-' + k + '-bg-subtle:' + mixHex('#ffffff', hex, 80)
      + ';--bs-' + k + '-border-subtle:' + mixHex('#ffffff', hex, 60) + ';';
    darkVars += '--bs-' + k + '-text-emphasis:' + mixHex('#ffffff', hex, 40)
      + ';--bs-' + k + '-bg-subtle:' + mixHex('#000000', hex, 80)
      + ';--bs-' + k + '-border-subtle:' + mixHex('#000000', hex, 40) + ';';
    compOverrides += '.btn-' + k + '{--bs-btn-color:' + fg + ';--bs-btn-bg:var(--bs-' + k
      + ');--bs-btn-border-color:var(--bs-' + k + ');--bs-btn-hover-color:' + fg
      + ';--bs-btn-hover-bg:' + hoverBg + ';--bs-btn-hover-border-color:' + hoverBg + ';}';
    compOverrides += '.btn-outline-' + k + '{--bs-btn-color:var(--bs-' + k
      + ');--bs-btn-border-color:var(--bs-' + k + ');--bs-btn-hover-color:' + fg
      + ';--bs-btn-hover-bg:var(--bs-' + k + ');--bs-btn-hover-border-color:var(--bs-' + k + ');}';
    compOverrides += '.text-bg-' + k + '{color:' + fg + '!important;background-color:var(--bs-' + k + ')!important;}';
  }

  const linkHover = mixHex('#000000', p.primary, 20);
  const darkLink = mixHex('#ffffff', p.primary, 40);
  const darkLinkHover = mixHex('#ffffff', p.primary, 55);
  const overrideBlock =
    '\n/* XYZ Labs Custom Theme Profile: ' + slug + ' */\n'
    + ':root,[data-bs-theme="light"]{' + rootVars
    + '--bs-border-radius:' + p.radius + ';--bs-body-font-family:' + (fontMap[p.font] || fontMap.sans) + ';'
    + '--bs-link-color:' + p.primary + ';--bs-link-color-rgb:' + rgbStr(p.primary) + ';'
    + '--bs-link-hover-color:' + linkHover + ';--bs-link-hover-color-rgb:' + rgbStr(linkHover) + ';}'
    + '[data-bs-theme="dark"]{' + darkVars
    + '--bs-link-color:' + darkLink + ';--bs-link-color-rgb:' + rgbStr(darkLink) + ';'
    + '--bs-link-hover-color:' + darkLinkHover + ';--bs-link-hover-color-rgb:' + rgbStr(darkLinkHover) + ';}'
    + '.container,.container-fluid,.row{--bs-gutter-x:' + (gutterMap[p.density] || gutterMap.default) + ';}'
    + compOverrides + '\n';

  const a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob([baseCss + overrideBlock], { type: 'text/css;charset=utf-8' }));
  a.download = slug + '.css';
  a.click();
  statusEl.innerHTML = 'Downloaded <code>' + slug + '.css</code>';
}

function downloadStarterHtml() {
  const p = getPayload();
  const slug = (p.name || 'custom-theme').toLowerCase().replace(/[^a-z0-9-]/g, '-');
  const html = [
    '<!DOCTYPE html>',
    '<html lang="en" data-bs-theme="light">',
    '<head>',
    '  <meta charset="utf-8" />',
    '  <meta name="viewport" content="width=device-width, initial-scale=1" />',
    '  <title>' + slug + ' — XYZ Labs Starter</title>',
    '  <link rel="stylesheet" href="' + slug + '.css" />',
    '</head>',
    '<body>',
    '  <nav class="navbar bg-body-tertiary border-bottom mb-4"><div class="container"><a class="navbar-brand" href="#">' + slug + '</a></div></nav>',
    '  <main class="container py-4">',
    '    <h1 class="display-5 fw-semibold mb-3">Ready in 30 Seconds</h1>',
    '    <p class="lead text-body-secondary mb-4">Place <code>' + slug + '.css</code> in the same folder as this HTML file.</p>',
    '    <button class="btn btn-primary">Primary Action</button>',
    '  </main>',
    '</body>',
    '</html>',
  ].join('\n');
  const a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob([html], { type: 'text/html;charset=utf-8' }));
  a.download = 'index.html';
  a.click();
}
