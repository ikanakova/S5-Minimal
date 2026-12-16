'use strict';
// Generates the 40x40 launcher icon: dark disc, thin battery-ring arc and a minimal time glyph.
// Development tool only; dependency-free. Not compiled into the application.
//
// Usage: node make-icon.js [--project <dir> | --out <file>] [--force]
//        --project  project root; output is <dir>/resources/drawables/launcher_icon.png
//                   (default project: the parent directory of this script)
//        --out      explicit output file (cannot be combined with --project)
//        --force    allow overwriting an existing output file; without it an existing file is never touched
// Relative option paths are resolved against the current working directory; the default does not depend on it.
// Exit codes: 0 = written, 1 = output exists or cannot be written, 2 = usage error.
const fs = require('fs');
const path = require('path');
const { encodePng } = require('./png.js');

const iconPath = (project) => path.join(project, 'resources', 'drawables', 'launcher_icon.png');
let out = iconPath(path.resolve(__dirname, '..')), force = false;
{
  const argv = process.argv.slice(2);
  let outSet = false, projectSet = false;
  const hasValue = (i) => i + 1 < argv.length && !argv[i + 1].startsWith('--') && argv[i + 1] !== '';
  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === '--force' && !force) force = true;
    else if (argv[i] === '--out' && !outSet && !projectSet && hasValue(i)) { out = path.resolve(argv[++i]); outSet = true; }
    else if (argv[i] === '--project' && !projectSet && !outSet && hasValue(i)) { out = iconPath(path.resolve(argv[++i])); projectSet = true; }
    else {
      console.error('Usage: node make-icon.js [--project <dir> | --out <file>] [--force]');
      process.exit(2);
    }
  }
}

const N = 40, SS = 8;
const px = new Uint8Array(N * N * 4);
const cx = N / 2, cy = N / 2;
const BG = [0, 0, 0], PRIMARY = [0xAA, 0xAA, 0x55], WHITE = [0xFF, 0xFF, 0xFF], TRACK = [0x55, 0x55, 0x55];

function sample(x, y) {
  const dx = x - cx, dy = y - cy, r = Math.hypot(dx, dy);
  if (r > 19.5) return null;
  if (r >= 16 && r <= 18.5) {
    // Counter-clockwise sweep from the top, ~75 percent.
    let a = Math.atan2(-dx, -dy); // 0 at top, positive counter-clockwise
    if (a < 0) a += 2 * Math.PI;
    return a <= 2 * Math.PI * 0.75 ? PRIMARY : TRACK;
  }
  // Two thin "hour" bars, a colon and one "minute" bar.
  if (y >= 12 && y < 28) {
    if ((x >= 8 && x < 10.5) || (x >= 13 && x < 15.5)) return PRIMARY;
    if (x >= 25 && x < 27.5) return WHITE;
    if (x >= 29.5 && x < 32) return WHITE;
  }
  if (x >= 18.5 && x < 21.5 && ((y >= 16 && y < 19) || (y >= 21 && y < 24))) return WHITE;
  return BG;
}

for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
  let r = 0, g = 0, b = 0, a = 0;
  for (let sy = 0; sy < SS; sy++) for (let sx = 0; sx < SS; sx++) {
    const c = sample(x + (sx + 0.5) / SS, y + (sy + 0.5) / SS);
    if (c) { r += c[0]; g += c[1]; b += c[2]; a++; }
  }
  const o = (y * N + x) * 4;
  const n = SS * SS;
  px[o] = a ? Math.round(r / a) : 0; px[o + 1] = a ? Math.round(g / a) : 0; px[o + 2] = a ? Math.round(b / a) : 0; px[o + 3] = Math.round(255 * a / n);
}
// 'wx' fails atomically with EEXIST instead of truncating an existing file.
try {
  fs.writeFileSync(out, encodePng(N, N, px), { flag: force ? 'w' : 'wx' });
} catch (e) {
  if (e.code === 'EEXIST') console.error(`ERROR: ${out} already exists; not overwritten. Use --force to overwrite it.`);
  else console.error(`ERROR: cannot write ${out}: ${e.code || e.message}`);
  process.exit(1);
}
console.log(`Written ${out}${force ? ' (--force)' : ''}`);
