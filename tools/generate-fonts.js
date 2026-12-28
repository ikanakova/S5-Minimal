'use strict';
// Generates Connect IQ bitmap fonts (BMFont .fnt + atlas .png) from the two static Saira TTF files.
// Development tool only; dependency-free (see ttf.js, png.js). Not compiled into the application.
//
// Usage: node generate-fonts.js --only label      (writes only the listed fonts, comma separated, no duplicates;
//                                                  never writes fonts.xml, even when all fonts are listed)
//        node generate-fonts.js --all             (writes all fonts and fonts.xml)
//        node generate-fonts.js --check           (strictly read-only; report on stdout only)
// Options: --project <dir>   project root (default: the parent directory of this script)
//          --fonts <dir>     directory with the TTF inputs (default: the fonts directory next to this script)
//          --report <file>   also write the report to <file> (not allowed with --check). The file must not exist
//                            and must not be a generator input or output; missing parent directories are created
//                            before any font file is written.
// Relative option paths are resolved against the current working directory; the defaults do not depend on it.
// Exit codes: 0 = all checks passed, 1 = verification failed, 2 = usage error (including an invalid report
// destination), 3 = internal or input error (including a report destination that cannot be created).
//
// The TTF inputs must match the approved SHA-256 checksums (APPROVED_TTF); a mismatch fails verification
// and nothing is written.
//
// All fonts are always built in memory so the cross-font checks stay complete, but only the selected
// fonts are written. source/FontData.mc is maintained by hand in its simplified constant format and is
// never written here; its constants are verified against the generated metrics instead.
// Fonts and fonts.xml that are not written are verified against the project files: .fnt text and
// metadata (line endings normalized), decoded PNG pixels, glyph coverage, fonts.xml entries and the
// decimal/thousands separator glyphs required by the English and Czech strings.
//
// Digits use a tabular cell: every digit gets the same advance and its real outline is centered
// (sub-pixel) in that cell, so glyph shapes are not distorted.
//
// label-solid is the label font reduced to fully opaque pixels, with the same atlas layout and metrics. The
// watch face uses it for colors that leave no MIP level for anti-aliased edges (see FaceView.labelFontFor).

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const T = require('./ttf.js');
const { encodePng, decodePng } = require('./png.js');

process.on('uncaughtException', (e) => {
  console.error('ERROR: ' + (e && e.message ? e.message : e));
  process.exit(3);
});

const DEFAULT_PROJECT = path.resolve(__dirname, '..');
const DEFAULT_FONTS = path.join(__dirname, 'fonts');
const APPROVED_TTF = {
  'SairaCondensed-Regular.ttf': '8f26edd9f227794818b66f936037dc35bd22674b287087d5d19a93d554d9a6f6',
  'SairaExtraCondensed-Light.ttf': 'c0084b0e163ec7369938d6e5122d648aa719b902029728da953b78de11845856',
};

const FONT_NAMES = ['time', 'day', 'small', 'label', 'label-solid'];
const usage = () => {
  console.error('Usage: node generate-fonts.js (--only <name[,name]> | --all | --check) [--project <dir>] [--fonts <dir>] [--report <file>]');
  process.exit(2);
};
const args = [];
const opts = { project: DEFAULT_PROJECT, fonts: DEFAULT_FONTS, report: null };
{
  const argv = process.argv.slice(2);
  const seen = new Set();
  for (let i = 0; i < argv.length; i++) {
    const key = { '--project': 'project', '--fonts': 'fonts', '--report': 'report' }[argv[i]];
    if (key) {
      if (seen.has(key) || i + 1 >= argv.length || argv[i + 1].startsWith('--') || argv[i + 1] === '') usage();
      opts[key] = path.resolve(argv[++i]);
      seen.add(key);
    } else args.push(argv[i]);
  }
}
let selected;
if (args[0] === '--all' && args.length === 1) selected = FONT_NAMES.slice();
else if (args[0] === '--check' && args.length === 1) selected = [];
else if (args[0] === '--only' && args.length === 2) selected = args[1].split(',');
else usage();
for (const n of selected) if (!FONT_NAMES.includes(n)) { console.error('Unknown font: ' + n); process.exit(2); }
{
  const dup = selected.find((n, i) => selected.indexOf(n) !== i);
  if (dup !== undefined) { console.error('Duplicate font: ' + dup); process.exit(2); }
}
const CHECK = args[0] === '--check';
if (CHECK && opts.report) usage();
// fonts.xml is written only in explicit --all mode; --only never writes it, even with all fonts listed.
const WRITE_FONTS_XML = args[0] === '--all';

const PROJECT = opts.project;
const FONT_DIR = opts.fonts;
const REPORT = opts.report;
const OUT_FONTS = path.join(PROJECT, 'resources', 'fonts');
const FONT_DATA_MC = path.join(PROJECT, 'source', 'FontData.mc');
const STRINGS = [path.join(PROJECT, 'resources', 'strings', 'strings.xml'), path.join(PROJECT, 'resources-ces', 'strings', 'strings.xml')];
// Project-relative path with '/' separators for platform-independent messages.
const rel = (file) => path.relative(PROJECT, file).split(path.sep).join('/');

const reportError = (msg, code) => { console.error(`ERROR: ${msg}; no font files written`); process.exit(code); };

// Resolves the nearest existing ancestor (symbolic links, junctions, letter case) so that different spellings
// of the same destination compare equal; Windows and macOS file names are compared case-insensitively.
function canonicalPath(p) {
  let head = path.resolve(p);
  const tail = [];
  for (;;) {
    try { head = fs.realpathSync.native(head); break; }
    catch (e) {
      const up = path.dirname(head);
      if (up === head) break;
      tail.unshift(path.basename(head));
      head = up;
    }
  }
  const full = path.join(head, ...tail);
  return process.platform === 'win32' || process.platform === 'darwin' ? full.toLowerCase() : full;
}

// The report must be a new file that cannot replace a generator input or a generated asset.
if (REPORT) {
  const guarded = [
    ...Object.keys(APPROVED_TTF).map((n) => path.join(FONT_DIR, n)),
    ...STRINGS,
    FONT_DATA_MC,
    path.join(OUT_FONTS, 'fonts.xml'),
    ...FONT_NAMES.flatMap((n) => [path.join(OUT_FONTS, `${n}.fnt`), path.join(OUT_FONTS, `${n}.png`)]),
  ];
  const target = canonicalPath(REPORT);
  const hit = guarded.find((f) => canonicalPath(f) === target);
  if (hit) reportError(`report destination ${REPORT} is a generator input or output (${hit})`, 2);
  let exists = true;
  try { fs.lstatSync(REPORT); }
  catch (e) {
    if (e.code === 'ENOENT' || e.code === 'ENOTDIR') exists = false;
    else reportError(`report destination cannot be inspected: ${REPORT} (${e.code || e.message})`, 3);
  }
  if (exists) reportError(`report destination already exists: ${REPORT}`, 2);
}

const MARGIN = 6;
const ATLAS_W = 256;
const ATLAS_PAD = 2;
const VISIBLE_ALPHA = 128; // pixels at >= 50% coverage define the "visible" edge used for alignment
// Minimum coverage (1/3) of an opaque pixel in a solid font. At 50% many thin label strokes break up because
// their coverage is split between two pixel columns.
const SOLID_ALPHA = 85;

// Verification report
const rep = [];
rep.push(`Generated ${new Date().toISOString()}  mode: ${args.join(' ')}`);
rep.push(`Project: ${PROJECT}`);
rep.push(`Fonts: ${FONT_DIR}`);
let ok = true;
const fail = (msg) => { ok = false; rep.push('FAIL: ' + msg); };
const normEol = (s) => s.replace(/\r\n?/g, '\n');

function readText(file, what) {
  try { return fs.readFileSync(file, 'utf8'); }
  catch (e) { fail(`${what} cannot be read: ${file} (${e.code || e.message})`); return null; }
}

// The only write path; --check never writes anything, including the report.
function writeOutput(file, data) {
  if (CHECK) throw new Error('write attempted in --check mode: ' + file);
  fs.writeFileSync(file, data);
}

function readLabelStrings() {
  const out = [];
  const decSeps = [];
  for (const f of STRINGS) {
    const xml = readText(f, 'strings resource');
    if (xml === null) continue;
    const re = /<string id="((?:Wd|Mo|Fld)[A-Za-z0-9]*)">([^<]*)<\/string>/g;
    let m;
    while ((m = re.exec(xml))) out.push({ file: f, id: m[1], text: m[2] });
    const d = [...xml.matchAll(/<string id="DecSep">([^<]*)<\/string>/g)];
    if (d.length !== 1) fail(`${rel(f)}: expected exactly one DecSep string, found ${d.length}`);
    else if ([...d[0][1]].length !== 1) fail(`${rel(f)}: DecSep "${d[0][1]}" is not a single character`);
    else decSeps.push({ file: f, sep: d[0][1] });
  }
  return { labels: out, decSeps };
}

const { labels: labelStrings, decSeps } = readLabelStrings();
const labelChars = [...new Set(labelStrings.flatMap((s) => [...s.text]))].sort((a, b) => a.codePointAt(0) - b.codePointAt(0)).join('');

const SPECS = [
  { name: 'time', resId: 'TimeFont', constName: 'TIME', ttf: 'SairaExtraCondensed-Light.ttf', chars: '0123456789:', refChar: '1', refH: 60, tabular: true, colonCenter: true },
  { name: 'day', resId: 'DayFont', constName: 'DAY', ttf: 'SairaExtraCondensed-Light.ttf', chars: '0123456789', refChar: '1', refH: 40, tabular: true },
  { name: 'small', resId: 'SmallFont', constName: 'SMALL', ttf: 'SairaExtraCondensed-Light.ttf', chars: '0123456789 ,.-', refChar: '1', refH: 30, tabular: true },
  { name: 'label', resId: 'LabelFont', constName: 'LABEL', ttf: 'SairaCondensed-Regular.ttf', chars: labelChars, refChar: 'H', refH: 13, tabular: false },
  { name: 'label-solid', resId: 'LabelSolidFont', constName: 'LABEL', ttf: 'SairaCondensed-Regular.ttf', chars: labelChars, refChar: 'H', refH: 13, tabular: false, solid: true },
];

function bounds(contours) {
  let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
  for (const c of contours) for (const p of c) { x0 = Math.min(x0, p.x); x1 = Math.max(x1, p.x); y0 = Math.min(y0, p.y); y1 = Math.max(y1, p.y); }
  return { x0, x1, y0, y1 };
}

function renderGlyph(font, ch, scale, cellPx, spec) {
  const code = ch.codePointAt(0);
  const gid = font.cmap.get(code);
  if (!gid) throw new Error(`Font ${spec.ttf} lacks U+${code.toString(16)} (${ch})`);
  const contours = T.glyphContours(font, gid);
  const advUnits = T.advanceOf(font, gid);
  const isDigit = ch >= '0' && ch <= '9';
  const g = { ch, code, empty: contours.length === 0 };
  if (g.empty) { g.adv = Math.round(advUnits * scale); return g; }
  const b = bounds(contours);
  // Vertical shift (font units) for the colon: center its ink on the flat digit height.
  let shift = 0;
  if (spec.colonCenter && ch === ':') shift = (spec.refUnits - (b.y1 - b.y0)) / 2 - b.y0;
  let p = 0;
  if (spec.tabular && isDigit) { g.adv = cellPx; p = cellPx / 2 - ((b.x0 + b.x1) / 2) * scale; }
  else g.adv = Math.round(advUnits * scale);
  const ox = MARGIN + p;
  const asc = Math.ceil((b.y1 + shift) * scale) + MARGIN;
  const desc = Math.ceil(Math.max(0, -(b.y0 + shift)) * scale) + MARGIN;
  const W = Math.ceil(ox + b.x1 * scale) + MARGIN;
  const H = asc + desc;
  const polys = T.flatten(contours, scale, ox, asc - shift * scale);
  const cov = T.rasterize(polys, W, H);
  const alpha = new Uint8Array(W * H);
  for (let i = 0; i < alpha.length; i++) alpha[i] = Math.round(cov[i] * 255);
  const box = (thr) => {
    let c0 = W, c1 = -1, r0 = H, r1 = -1;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (alpha[y * W + x] >= thr) { c0 = Math.min(c0, x); c1 = Math.max(c1, x); r0 = Math.min(r0, y); r1 = Math.max(r1, y); }
    return c1 < 0 ? null : { c0, c1: c1 + 1, r0, r1: r1 + 1 };
  };
  const rect = box(1), vis = box(VISIBLE_ALPHA);
  if (!rect || !vis) throw new Error('Empty raster for ' + ch);
  g.W = W; g.H = H;
  g.alpha = alpha;
  // Coordinates relative to pen origin (x) and baseline (y, down positive).
  g.rect = { x0: rect.c0 - MARGIN, x1: rect.c1 - MARGIN, y0: rect.r0 - asc, y1: rect.r1 - asc, c0: rect.c0, r0: rect.r0 };
  g.vis = { x0: vis.c0 - MARGIN, x1: vis.c1 - MARGIN, y0: vis.r0 - asc, y1: vis.r1 - asc };
  return g;
}

function buildFont(spec) {
  const font = T.parseTtf(path.join(FONT_DIR, spec.ttf));
  const refGid = font.cmap.get(spec.refChar.codePointAt(0));
  const rb = bounds(T.glyphContours(font, refGid));
  spec.refUnits = rb.y1 - rb.y0;
  const scale = spec.refH / spec.refUnits; // px per font unit: reference glyph height is an exact integer
  const chars = [...new Set([...spec.chars])];
  let cellPx = 0;
  if (spec.tabular) {
    const maxAdv = Math.max(...[...'0123456789'].map((d) => T.advanceOf(font, font.cmap.get(d.codePointAt(0)))));
    cellPx = Math.round(maxAdv * scale);
  }
  const glyphs = chars.map((ch) => renderGlyph(font, ch, scale, cellPx, spec));
  const inked = glyphs.filter((g) => !g.empty);
  const base = -Math.min(...inked.map((g) => g.rect.y0)); // baseline offset from line top
  const lineBottom = Math.max(...inked.map((g) => g.rect.y1));
  const lineHeight = base + lineBottom + 1;

  // Shelf packing.
  let x = 0, y = 0, rowH = 0;
  for (const g of inked) {
    const w = g.rect.x1 - g.rect.x0, h = g.rect.y1 - g.rect.y0;
    if (x + w + ATLAS_PAD > ATLAS_W) { x = 0; y += rowH + ATLAS_PAD; rowH = 0; }
    g.ax = x; g.ay = y; g.aw = w; g.ah = h;
    x += w + ATLAS_PAD; rowH = Math.max(rowH, h);
  }
  let atlasH = 1;
  while (atlasH < y + rowH + ATLAS_PAD) atlasH *= 2;
  const rgba = new Uint8Array(ATLAS_W * atlasH * 4);
  for (const g of inked) {
    for (let r = 0; r < g.ah; r++) for (let c = 0; c < g.aw; c++) {
      const cov = g.alpha[(g.rect.r0 + r) * g.W + g.rect.c0 + c];
      const a = spec.solid ? (cov >= SOLID_ALPHA ? 255 : 0) : cov;
      const o = ((g.ay + r) * ATLAS_W + g.ax + c) * 4;
      rgba[o] = a; rgba[o + 1] = a; rgba[o + 2] = a; rgba[o + 3] = a; // coverage in color AND alpha
    }
  }
  const png = encodePng(ATLAS_W, atlasH, rgba);

  const lines = [
    `info face="${spec.name}" size=${Math.round(1000 * scale * 1000 / 1000)} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=${spec.solid ? 0 : 1} aa=${spec.solid ? 0 : 1} padding=0,0,0,0 spacing=0,0 outline=0`,
    `common lineHeight=${lineHeight} base=${base} scaleW=${ATLAS_W} scaleH=${atlasH} pages=1 packed=0`,
    `page id=0 file="${spec.name}.png"`,
    `chars count=${glyphs.length}`,
  ];
  const sorted = glyphs.slice().sort((a, b) => a.code - b.code);
  for (const g of sorted) {
    if (g.empty) lines.push(`char id=${g.code} x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance=${g.adv} page=0 chnl=15`);
    else lines.push(`char id=${g.code} x=${g.ax} y=${g.ay} width=${g.aw} height=${g.ah} xoffset=${g.rect.x0} yoffset=${base + g.rect.y0} xadvance=${g.adv} page=0 chnl=15`);
  }
  const fnt = lines.join('\n') + '\n';

  const metrics = sorted.map((g) => g.empty
    ? [g.code, g.adv, 0, 0, 0, 0]
    : [g.code, g.adv, g.vis.x0, g.vis.x1, base + g.vis.y0, base + g.vis.y1]);
  const refG = glyphs.find((g) => g.ch === spec.refChar);
  return { spec, scale, cellPx, base, lineHeight, atlasH, glyphs: sorted, metrics, refG, flatTop: base + refG.vis.y0, flatH: refG.vis.y1 - refG.vis.y0, png, rgba, fnt };
}

function measure(built, str) {
  const map = new Map(built.metrics.map((m) => [m[0], m]));
  let pen = 0, l = Infinity, r = -Infinity, t = Infinity, b = -Infinity;
  for (const ch of str) {
    const m = map.get(ch.codePointAt(0));
    if (!m) throw new Error(`No glyph for "${ch}" in ${built.spec.name}`);
    if (m[3] > m[2]) { l = Math.min(l, pen + m[2]); r = Math.max(r, pen + m[3]); t = Math.min(t, m[4]); b = Math.max(b, m[5]); }
    pen += m[1];
  }
  return { l, r, t, b, adv: pen, w: r - l, h: b - t };
}

// The TTF inputs must be present and must be the approved files, otherwise the output is not reproducible.
rep.push('\nTTF inputs:');
for (const [name, expectedHash] of Object.entries(APPROVED_TTF)) {
  const file = path.join(FONT_DIR, name);
  let data;
  try { data = fs.readFileSync(file); }
  catch (e) {
    console.error(`ERROR: font input cannot be read: ${file} (${e.code || e.message}); use --fonts <dir>`);
    process.exit(3);
  }
  const hash = crypto.createHash('sha256').update(data).digest('hex');
  rep.push(`  ${name}: ${data.length} bytes, sha256 ${hash}${hash === expectedHash ? ' (approved)' : ' (NOT APPROVED)'}`);
  if (hash !== expectedHash) fail(`font input ${name} has SHA-256 ${hash}, approved ${expectedHash}`);
}

const built = SPECS.map(buildFont);
const byName = Object.fromEntries(built.map((b) => [b.spec.name, b]));

rep.push(`Label charset (${[...labelChars].length}): ${labelChars}`);

// FontData.mc constants must match the generated metrics (the file itself is never written).
const fontDataSrc = readText(FONT_DATA_MC, 'FontData.mc') || '';
const fontData = Object.fromEntries([...fontDataSrc.matchAll(/const (\w+) = (-?\d+);/g)].map((m) => [m[1], +m[2]]));
const digitUnion = (b) => {
  const d = b.glyphs.filter((g) => g.ch >= '0' && g.ch <= '9');
  return { l: Math.min(...d.map((g) => g.vis.x0)), r: Math.max(...d.map((g) => g.vis.x1)) };
};
const dayGlyph = (ch) => byName.day.glyphs.find((g) => g.ch === ch);
const expected = {
  TIME_CELL: byName.time.cellPx,
  TIME_COLON_ADV: byName.time.glyphs.find((g) => g.ch === ':').adv,
  TIME_INK_LEFT: digitUnion(byName.time).l,
  TIME_INK_RIGHT: digitUnion(byName.time).r,
  TIME_FLAT_TOP: byName.time.flatTop,
  TIME_FLAT_H: byName.time.flatH,
  DAY_CELL: byName.day.cellPx,
  DAY_INK_INSET: dayGlyph('0').vis.x0,
  DAY_ONE_INK_INSET: dayGlyph('1').vis.x0,
  DAY_FLAT_TOP: byName.day.flatTop,
  DAY_FLAT_H: byName.day.flatH,
  SMALL_CELL: byName.small.cellPx,
  SMALL_INK_LEFT: digitUnion(byName.small).l,
  SMALL_INK_RIGHT: digitUnion(byName.small).r,
  SMALL_FLAT_TOP: byName.small.flatTop,
  SMALL_FLAT_H: byName.small.flatH,
  LABEL_CAP_TOP: byName.label.flatTop,
  LABEL_CAP_H: byName.label.flatH,
  LABEL_BASE: byName.label.base,
};
rep.push('\nFontData.mc constants:');
for (const [k, v] of Object.entries(expected)) {
  rep.push(`  ${k} = ${fontData[k]} (generated ${v})`);
  if (fontData[k] !== v) fail(`FontData.mc ${k} is ${fontData[k]}, generated metrics give ${v}`);
}
for (const k of Object.keys(fontData)) if (!(k in expected)) fail(`FontData.mc ${k} is not verified by the generator`);

// Parses a BMFont text file into records of { tag, attrs }.
function parseFnt(text) {
  return normEol(text).split('\n').filter((l) => l.trim() !== '').map((l) => {
    const m = l.match(/^(\S+)\s*(.*)$/);
    const attrs = {};
    for (const a of m[2].matchAll(/(\w+)=(?:"([^"]*)"|(\S+))/g)) attrs[a[1]] = a[2] !== undefined ? a[2] : a[3];
    return { tag: m[1], attrs };
  });
}

// Verifies .fnt metadata, glyph coverage and atlas bounds independently of the exact text comparison.
function checkFntMetadata(b, text) {
  const name = b.spec.name;
  const recs = parseFnt(text);
  const one = (tag) => {
    const r = recs.filter((x) => x.tag === tag);
    if (r.length !== 1) { fail(`${name}.fnt: expected one "${tag}" line, found ${r.length}`); return null; }
    return r[0].attrs;
  };
  const int = (attrs, key, ctx) => {
    const v = attrs[key];
    if (v === undefined || !/^-?\d+$/.test(v)) { fail(`${name}.fnt: ${ctx} has invalid ${key}=${v}`); return NaN; }
    return +v;
  };
  const info = one('info'), common = one('common'), page = one('page'), chars = one('chars');
  if (info && info.face !== name) fail(`${name}.fnt: face "${info.face}" != "${name}"`);
  const res = { scaleW: NaN, scaleH: NaN, ids: new Set() };
  if (common) {
    res.scaleW = int(common, 'scaleW', 'common');
    res.scaleH = int(common, 'scaleH', 'common');
    const expect = { lineHeight: b.lineHeight, base: b.base, scaleW: ATLAS_W, scaleH: b.atlasH, pages: 1 };
    for (const [k, v] of Object.entries(expect)) {
      const got = int(common, k, 'common');
      if (!Number.isNaN(got) && got !== v) fail(`${name}.fnt: common ${k}=${got}, generated ${v}`);
    }
  }
  if (page && (page.id !== '0' || page.file !== `${name}.png`)) fail(`${name}.fnt: page id=${page.id} file="${page.file}", expected id=0 file="${name}.png"`);
  const charRecs = recs.filter((x) => x.tag === 'char');
  if (chars && int(chars, 'count', 'chars') !== charRecs.length) fail(`${name}.fnt: chars count=${chars.count} but ${charRecs.length} char lines`);
  for (const c of charRecs) {
    const id = int(c.attrs, 'id', 'char');
    const ctx = `char ${id}`;
    const [x, y, w, h, adv] = ['x', 'y', 'width', 'height', 'xadvance'].map((k) => int(c.attrs, k, ctx));
    if (res.ids.has(id)) fail(`${name}.fnt: duplicate ${ctx}`);
    res.ids.add(id);
    if (x < 0 || y < 0 || w < 0 || h < 0 || x + w > res.scaleW || y + h > res.scaleH) fail(`${name}.fnt: ${ctx} rectangle ${x},${y} ${w}x${h} outside atlas ${res.scaleW}x${res.scaleH}`);
    if (!(adv > 0)) fail(`${name}.fnt: ${ctx} has non-positive xadvance ${adv}`);
  }
  const required = [...new Set([...b.spec.chars])];
  const missing = required.filter((ch) => !res.ids.has(ch.codePointAt(0)));
  const extra = [...res.ids].filter((id) => !required.some((ch) => ch.codePointAt(0) === id));
  if (missing.length) fail(`${name}.fnt: missing required glyphs ${missing.map((ch) => JSON.stringify(ch)).join(' ')}`);
  if (extra.length) fail(`${name}.fnt: unexpected glyph ids ${extra.join(' ')}`);
  return res;
}

// Verifies one font's project files (.fnt and .png) against the in-memory build. Nothing is written.
function verifyFontFiles(b) {
  const name = b.spec.name;
  const status = [];
  const fntText = readText(path.join(OUT_FONTS, `${name}.fnt`), `${name}.fnt`);
  let fnt = null;
  if (fntText !== null) {
    const same = normEol(fntText) === b.fnt;
    status.push(same ? 'generated .fnt identical to project' : 'generated .fnt DIFFERS from project');
    if (!same) fail(`${name}: generator does not reproduce the project font`);
    fnt = checkFntMetadata(b, fntText);
  }
  let png = null;
  try { png = decodePng(fs.readFileSync(path.join(OUT_FONTS, `${name}.png`))); }
  catch (e) { fail(`${name}.png cannot be read or decoded: ${e.code || e.message}`); }
  if (png) {
    if (png.width !== ATLAS_W || png.height !== b.atlasH) {
      fail(`${name}.png is ${png.width}x${png.height}, generated atlas is ${ATLAS_W}x${b.atlasH}`);
    } else {
      let diff = 0;
      for (let i = 0; i < png.rgba.length; i += 4) {
        if (png.rgba[i] !== b.rgba[i] || png.rgba[i + 1] !== b.rgba[i + 1] || png.rgba[i + 2] !== b.rgba[i + 2] || png.rgba[i + 3] !== b.rgba[i + 3]) diff++;
      }
      status.push(diff ? `.png ${diff} pixel(s) DIFFER` : `.png pixels identical (${png.width}x${png.height})`);
      if (diff) fail(`${name}.png: ${diff} decoded pixel(s) differ from the generated atlas`);
    }
    if (fnt && (fnt.scaleW !== png.width || fnt.scaleH !== png.height)) {
      fail(`${name}: .fnt scale ${fnt.scaleW}x${fnt.scaleH} does not match .png ${png.width}x${png.height}`);
    }
  }
  rep.push(`  ${name}: not written (${status.join(', ')})`);
  return fnt;
}

const fontsXml = () => '<fonts>\n' + built.map((b) => `    <font id="${b.spec.resId}" filename="${b.spec.name}.fnt" antialias="${!b.spec.solid}" />`).join('\n') + '\n</fonts>\n';

// Fonts that are not selected must be reproduced unchanged (determinism check, nothing written).
rep.push('\nOutput files:');
const fileFnt = {};
for (const b of built) {
  if (selected.includes(b.spec.name)) {
    const fntPath = path.join(OUT_FONTS, `${b.spec.name}.fnt`);
    const same = fs.existsSync(fntPath) && normEol(fs.readFileSync(fntPath, 'utf8')) === b.fnt;
    rep.push(`  ${b.spec.name}: written (${same ? 'identical .fnt' : '.fnt changed'})`);
  } else fileFnt[b.spec.name] = verifyFontFiles(b);
}

// fonts.xml is verified whenever it is not rewritten (line endings normalized).
if (!WRITE_FONTS_XML) {
  const xml = readText(path.join(OUT_FONTS, 'fonts.xml'), 'fonts.xml');
  if (xml !== null) {
    const entries = [...xml.matchAll(/<font\b([^>]*)\/>/g)].map((m) => {
      const a = {};
      for (const x of m[1].matchAll(/(\w+)="([^"]*)"/g)) a[x[1]] = x[2];
      return a;
    });
    for (const b of built) {
      const e = entries.filter((x) => x.id === b.spec.resId);
      if (e.length !== 1) fail(`fonts.xml: expected one entry for ${b.spec.resId}, found ${e.length}`);
      else {
        if (e[0].filename !== `${b.spec.name}.fnt`) fail(`fonts.xml: ${b.spec.resId} filename="${e[0].filename}", expected "${b.spec.name}.fnt"`);
        if (e[0].antialias !== String(!b.spec.solid)) fail(`fonts.xml: ${b.spec.resId} antialias="${e[0].antialias}", expected "${!b.spec.solid}"`);
      }
    }
    for (const e of entries) {
      if (!built.some((b) => b.spec.resId === e.id)) fail(`fonts.xml: unexpected font id "${e.id}"`);
      if (e.filename && !fs.existsSync(path.join(OUT_FONTS, e.filename))) fail(`fonts.xml: referenced file ${e.filename} is missing`);
    }
    const same = normEol(xml) === fontsXml();
    if (!same) fail('fonts.xml differs from the generated resource (line endings normalized)');
    rep.push(`  fonts.xml: not written (${same ? 'identical to generated, line endings normalized' : 'DIFFERS from generated'}, ${entries.length} entries)`);
  }
}

// Decimal and thousands separators used by FaceView.mc (thousands = " " when DecSep is ",", else ",").
rep.push('\nSeparator glyphs (small font):');
if (decSeps.length !== STRINGS.length) fail(`DecSep found in ${decSeps.length} of ${STRINGS.length} strings resources`);
for (const d of decSeps) {
  const thou = d.sep === ',' ? ' ' : ',';
  for (const [kind, ch] of [['DecSep', d.sep], ['thousands', thou]]) {
    const inGen = byName.small.glyphs.some((g) => g.ch === ch);
    const fnt = fileFnt.small;
    const inFile = fnt ? fnt.ids.has(ch.codePointAt(0)) : null;
    rep.push(`  ${rel(d.file)} ${kind} ${JSON.stringify(ch)}: generated ${inGen ? 'yes' : 'NO'}${inFile === null ? '' : `, small.fnt ${inFile ? 'yes' : 'NO'}`}`);
    if (!inGen) fail(`small font lacks the ${kind} glyph ${JSON.stringify(ch)} required by ${rel(d.file)}`);
    if (inFile === false) fail(`small.fnt lacks the ${kind} glyph ${JSON.stringify(ch)} required by ${rel(d.file)}`);
  }
}
for (const b of built) {
  rep.push(`\n[${b.spec.name}] ttf=${b.spec.ttf} px/unit=${b.scale.toFixed(5)} (em ${(b.scale * 1000).toFixed(2)} px) cell=${b.cellPx || '-'} base=${b.base} lineHeight=${b.lineHeight} atlas=${ATLAS_W}x${b.atlasH} flatTop=${b.flatTop} flatH=${b.flatH}`);
  if (b.flatH !== b.spec.refH) fail(`${b.spec.name}: flat height ${b.flatH} != ${b.spec.refH}`);
  if (b.spec.tabular) {
    const digits = b.glyphs.filter((g) => g.ch >= '0' && g.ch <= '9');
    const advs = new Set(digits.map((g) => g.adv));
    rep.push(`  digit advances: ${digits.map((g) => g.ch + '=' + g.adv).join(' ')}  -> ${advs.size === 1 ? 'uniform' : 'NOT uniform'}`);
    if (advs.size !== 1) fail(`${b.spec.name}: digit advances differ`);
    if (digits.length !== 10) fail(`${b.spec.name}: not all ten digits present`);
    rep.push('  digit visible [left,right) and side margins in cell: ' + digits.map((g) => `${g.ch}:[${g.vis.x0},${g.vis.x1}) ${g.vis.x0}/${b.cellPx - g.vis.x1}`).join('  '));
    for (const g of digits) if (Math.abs(g.vis.x0 - (b.cellPx - g.vis.x1)) > 1) fail(`${b.spec.name}: digit ${g.ch} not centered in cell`);
  }
}
const time = byName.time, sm = byName.small, day = byName.day, lab = byName.label;
if (sm.spec.refH * 2 !== time.spec.refH) fail('seconds height is not half of time height');
const col = time.glyphs.find((g) => g.ch === ':');
rep.push(`\nColon (time): advance=${col.adv} visible=[${col.vis.x0},${col.vis.x1}) y=[${time.base + col.vis.y0},${time.base + col.vis.y1}) flat digit y=[${time.flatTop},${time.flatTop + time.flatH})`);
const colMid = (time.base + col.vis.y0 + time.base + col.vis.y1) / 2, digMid = time.flatTop + time.flatH / 2;
if (Math.abs(colMid - digMid) > 1) fail(`colon not vertically centered (${colMid} vs ${digMid})`);

// Date label worst cases.
const wdStrs = labelStrings.filter((s) => s.id.startsWith('Wd')), moStrs = labelStrings.filter((s) => s.id.startsWith('Mo'));
const wdM = wdStrs.map((s) => ({ s, m: measure(lab, s.text) })), moM = moStrs.map((s) => ({ s, m: measure(lab, s.text) }));
const maxWd = Math.max(...wdM.map((x) => x.m.h)), maxMo = Math.max(...moM.map((x) => x.m.h));
const maxLabW = Math.max(...[...wdM, ...moM].map((x) => x.m.w));
rep.push(`\nWeekday ink heights: ${wdM.map((x) => x.s.text + '=' + x.m.h).join(' ')}`);
rep.push(`Month ink heights: ${moM.map((x) => x.s.text + '=' + x.m.h).join(' ')}`);
rep.push(`Worst weekday ${maxWd} + worst month ${maxMo} = ${maxWd + maxMo} px within day digit height ${day.flatH} (min gap ${day.flatH - maxWd - maxMo})`);
if (maxWd + maxMo + 3 > day.flatH) fail('weekday + month do not fit next to the day number');
rep.push(`Widest date label: ${maxLabW}px; widest day number: ${measure(day, '30').w}px, cell ${day.cellPx}`);

// Group widths (worst cases) for the time row.
const hAdv = measure(time, '00:').adv;
const secUnion = (() => { const d = sm.glyphs.filter((g) => g.ch >= '0' && g.ch <= '9'); return { l: Math.min(...d.map((g) => g.vis.x0)), r: Math.max(...d.map((g) => g.vis.x1)) }; })();
rep.push(`Time row (worst): hours+colon adv=${hAdv}, minutes adv=${2 * time.cellPx}, seconds union ink [${secUnion.l}, ${sm.cellPx + secUnion.r}) -> approx width ${hAdv + 2 * time.cellPx + 3 + sm.cellPx + secUnion.r - measure(time, '0').l}`);
const lblW = labelStrings.filter((s) => s.id.startsWith('Fld')).map((s) => ({ t: s.text, w: measure(lab, s.text).w }));
rep.push(`Field labels: ${lblW.map((x) => x.t + '=' + x.w).join(' ')}`);
rep.push(`Value widths: "999 999"=${measure(sm, '999 999').w} "99,999"=${measure(sm, '99,999').w} "--"=${measure(sm, '--').w} "88,88"=${measure(sm, '88,88').w}`);
rep.push(ok ? '\nRESULT: all generator checks passed' : '\nRESULT: FAILURES PRESENT');

// The report destination is prepared before any font file is written: missing parent directories are
// created and the file is created exclusively, so an existing file is never replaced.
let reportFd = null;
if (REPORT) {
  if (CHECK) throw new Error('write attempted in --check mode: ' + REPORT);
  try { fs.mkdirSync(path.dirname(REPORT), { recursive: true }); }
  catch (e) { reportError(`report directory cannot be created: ${path.dirname(REPORT)} (${e.code || e.message})`, 3); }
  try { reportFd = fs.openSync(REPORT, 'wx'); }
  catch (e) { reportError(`report file cannot be created: ${REPORT} (${e.code || e.message})`, e.code === 'EEXIST' ? 2 : 3); }
}

// Files are written only after every check passed, and only for the selected fonts.
let writeError = null;
if (ok) {
  try {
    for (const b of built) {
      if (!selected.includes(b.spec.name)) continue;
      writeOutput(path.join(OUT_FONTS, `${b.spec.name}.png`), b.png);
      writeOutput(path.join(OUT_FONTS, `${b.spec.name}.fnt`), b.fnt);
    }
    if (WRITE_FONTS_XML) writeOutput(path.join(OUT_FONTS, 'fonts.xml'), fontsXml());
  } catch (e) {
    writeError = e;
    rep.push(`ERROR: writing the font files failed, they may be incomplete: ${e.code || e.message}`);
  }
} else {
  rep.push('Nothing written.');
}
if (reportFd !== null) {
  fs.writeFileSync(reportFd, rep.join('\n') + '\n');
  fs.closeSync(reportFd);
}
console.log(rep.join('\n'));
if (writeError) { console.error('ERROR: ' + (writeError.message || writeError)); process.exit(3); }
process.exit(ok ? 0 : 1);
