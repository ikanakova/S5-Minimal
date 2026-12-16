'use strict';
// Prints TTF metrics (units per em, ascender, descender, glyph bounds) of the Saira inputs.
// Development tool only; dependency-free. Not compiled into the application.
//
// Usage: node measure.js [--fonts <dir>]
//        --fonts  directory with the TTF inputs (default: the fonts directory next to this script)
// Exit codes: 0 = printed, 2 = usage error, 3 = font input cannot be read.
const path = require('path');
const t = require('./ttf.js');

let dir = path.join(__dirname, 'fonts');
{
  const argv = process.argv.slice(2);
  if (argv.length === 2 && argv[0] === '--fonts' && argv[1] !== '' && !argv[1].startsWith('--')) dir = path.resolve(argv[1]);
  else if (argv.length !== 0) {
    console.error('Usage: node measure.js [--fonts <dir>]');
    process.exit(2);
  }
}
for (const f of ['SairaExtraCondensed-Light.ttf', 'SairaCondensed-Regular.ttf']) {
  let font;
  try { font = t.parseTtf(path.join(dir, f)); }
  catch (e) {
    console.error(`ERROR: font input cannot be read: ${path.join(dir, f)} (${e.code || e.message}); use --fonts <dir>`);
    process.exit(3);
  }
  console.log(f, 'upm', font.unitsPerEm, 'asc', font.ascender, 'desc', font.descender, 'glyphs', font.numGlyphs);
  const chars = f.includes('Light') ? '0123456789: ,.-' : 'HxdpÚČáý';
  for (const ch of chars) {
    const gid = font.cmap.get(ch.codePointAt(0));
    if (!gid) { console.log(JSON.stringify(ch), 'MISSING'); continue; }
    const cs = t.glyphContours(font, gid);
    let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
    for (const c of cs) for (const p of c) { x0 = Math.min(x0, p.x); x1 = Math.max(x1, p.x); y0 = Math.min(y0, p.y); y1 = Math.max(y1, p.y); }
    console.log(JSON.stringify(ch), 'gid', gid, 'adv', t.advanceOf(font, gid), 'x', x0, x1, 'w', x1 - x0, 'y', y0, y1);
  }
}
