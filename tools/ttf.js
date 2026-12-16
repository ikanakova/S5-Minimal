'use strict';
// Minimal dependency-free TrueType reader and anti-aliased rasterizer.
// Supports glyf (simple + composite), cmap (formats 4 and 12), head, hhea, hmtx, maxp, loca.
// Used only to prepare Connect IQ bitmap font resources (development tool, not compiled into the application).

const fs = require('fs');

function parseTtf(path) {
  const buf = fs.readFileSync(path);
  const numTables = buf.readUInt16BE(4);
  const tables = {};
  for (let i = 0; i < numTables; i++) {
    const o = 12 + i * 16;
    tables[buf.toString('ascii', o, o + 4)] = { offset: buf.readUInt32BE(o + 8), length: buf.readUInt32BE(o + 12) };
  }
  const head = tables.head.offset;
  const font = {
    buf, tables,
    unitsPerEm: buf.readUInt16BE(head + 18),
    locaFormat: buf.readInt16BE(head + 50),
    numGlyphs: buf.readUInt16BE(tables.maxp.offset + 4),
    numHMetrics: buf.readUInt16BE(tables.hhea.offset + 34),
    ascender: buf.readInt16BE(tables.hhea.offset + 4),
    descender: buf.readInt16BE(tables.hhea.offset + 6),
    cache: new Map(),
  };
  font.cmap = parseCmap(font);
  return font;
}

function parseCmap(font) {
  const { buf, tables } = font;
  const base = tables.cmap.offset;
  const n = buf.readUInt16BE(base + 2);
  let best = null;
  for (let i = 0; i < n; i++) {
    const pid = buf.readUInt16BE(base + 4 + i * 8);
    const eid = buf.readUInt16BE(base + 6 + i * 8);
    const off = base + buf.readUInt32BE(base + 8 + i * 8);
    const fmt = buf.readUInt16BE(off);
    const unicode = pid === 0 || (pid === 3 && (eid === 1 || eid === 10));
    if (unicode && (fmt === 4 || fmt === 12) && (!best || fmt === 12)) best = { off, fmt };
  }
  if (!best) throw new Error('No usable Unicode cmap');
  const map = new Map();
  const off = best.off;
  if (best.fmt === 12) {
    const groups = buf.readUInt32BE(off + 12);
    for (let g = 0; g < groups; g++) {
      const s = buf.readUInt32BE(off + 16 + g * 12);
      const e = buf.readUInt32BE(off + 20 + g * 12);
      const gid = buf.readUInt32BE(off + 24 + g * 12);
      for (let c = s; c <= e; c++) map.set(c, gid + (c - s));
    }
  } else {
    const segX2 = buf.readUInt16BE(off + 6);
    const seg = segX2 / 2;
    const endO = off + 14;
    const startO = endO + segX2 + 2;
    const deltaO = startO + segX2;
    const rangeO = deltaO + segX2;
    for (let i = 0; i < seg; i++) {
      const end = buf.readUInt16BE(endO + i * 2);
      const start = buf.readUInt16BE(startO + i * 2);
      const delta = buf.readInt16BE(deltaO + i * 2);
      const ro = buf.readUInt16BE(rangeO + i * 2);
      for (let c = start; c <= end && c !== 0xFFFF; c++) {
        let gid;
        if (ro === 0) gid = (c + delta) & 0xFFFF;
        else {
          const p = rangeO + i * 2 + ro + (c - start) * 2;
          gid = buf.readUInt16BE(p);
          if (gid !== 0) gid = (gid + delta) & 0xFFFF;
        }
        if (gid !== 0) map.set(c, gid);
      }
    }
  }
  return map;
}

function glyphRange(font, gid) {
  const { buf, tables } = font;
  const lo = tables.loca.offset;
  let a, b;
  if (font.locaFormat === 0) { a = buf.readUInt16BE(lo + gid * 2) * 2; b = buf.readUInt16BE(lo + gid * 2 + 2) * 2; }
  else { a = buf.readUInt32BE(lo + gid * 4); b = buf.readUInt32BE(lo + gid * 4 + 4); }
  return [tables.glyf.offset + a, tables.glyf.offset + b];
}

// Returns array of contours; each contour is an array of {x, y, on}.
function glyphContours(font, gid, depth = 0) {
  if (font.cache.has(gid)) return font.cache.get(gid);
  const { buf } = font;
  const [start, end] = glyphRange(font, gid);
  let result = [];
  if (end > start) {
    const nc = buf.readInt16BE(start);
    if (nc >= 0) result = simpleGlyph(buf, start, nc);
    else {
      if (depth > 8) throw new Error('Composite glyph nesting too deep');
      let p = start + 10;
      let more = true;
      while (more) {
        const flags = buf.readUInt16BE(p);
        const cg = buf.readUInt16BE(p + 2);
        p += 4;
        let dx, dy;
        if (flags & 1) { dx = buf.readInt16BE(p); dy = buf.readInt16BE(p + 2); p += 4; }
        else { dx = buf.readInt8(p); dy = buf.readInt8(p + 1); p += 2; }
        if (!(flags & 2)) throw new Error('Composite point matching not supported (gid ' + gid + ')');
        let a = 1, b = 0, c = 0, d = 1;
        const f2 = (o) => buf.readInt16BE(o) / 16384;
        if (flags & 8) { a = d = f2(p); p += 2; }
        else if (flags & 0x40) { a = f2(p); d = f2(p + 2); p += 4; }
        else if (flags & 0x80) { a = f2(p); b = f2(p + 2); c = f2(p + 4); d = f2(p + 6); p += 8; }
        const sub = glyphContours(font, cg, depth + 1);
        for (const contour of sub) {
          result.push(contour.map((pt) => ({ x: a * pt.x + c * pt.y + dx, y: b * pt.x + d * pt.y + dy, on: pt.on })));
        }
        more = (flags & 0x20) !== 0;
      }
    }
  }
  font.cache.set(gid, result);
  return result;
}

function simpleGlyph(buf, start, nc) {
  if (nc === 0) return [];
  let p = start + 10;
  const ends = [];
  for (let i = 0; i < nc; i++) { ends.push(buf.readUInt16BE(p)); p += 2; }
  const np = ends[nc - 1] + 1;
  const il = buf.readUInt16BE(p); p += 2 + il;
  const flags = [];
  while (flags.length < np) {
    const f = buf.readUInt8(p++);
    flags.push(f);
    if (f & 8) { let r = buf.readUInt8(p++); while (r-- > 0) flags.push(f); }
  }
  const xs = [], ys = [];
  let v = 0;
  for (let i = 0; i < np; i++) {
    const f = flags[i];
    if (f & 2) { const d = buf.readUInt8(p++); v += (f & 16) ? d : -d; }
    else if (!(f & 16)) { v += buf.readInt16BE(p); p += 2; }
    xs.push(v);
  }
  v = 0;
  for (let i = 0; i < np; i++) {
    const f = flags[i];
    if (f & 4) { const d = buf.readUInt8(p++); v += (f & 32) ? d : -d; }
    else if (!(f & 32)) { v += buf.readInt16BE(p); p += 2; }
    ys.push(v);
  }
  const contours = [];
  let s = 0;
  for (let c = 0; c < nc; c++) {
    const pts = [];
    for (let i = s; i <= ends[c]; i++) pts.push({ x: xs[i], y: ys[i], on: (flags[i] & 1) !== 0 });
    contours.push(pts);
    s = ends[c] + 1;
  }
  return contours;
}

function advanceOf(font, gid) {
  const { buf, tables } = font;
  const i = gid < font.numHMetrics ? gid : font.numHMetrics - 1;
  return buf.readUInt16BE(tables.hmtx.offset + i * 4);
}

// Flatten TrueType quadratic contours into polygons (arrays of [x, y]) scaled to pixels, y down.
function flatten(contours, scale, ox, oy) {
  const polys = [];
  for (const raw of contours) {
    if (raw.length < 2) continue;
    const pts = [];
    for (let i = 0; i < raw.length; i++) {
      const cur = raw[i], nxt = raw[(i + 1) % raw.length];
      pts.push(cur);
      if (!cur.on && !nxt.on) pts.push({ x: (cur.x + nxt.x) / 2, y: (cur.y + nxt.y) / 2, on: true });
    }
    const first = pts.findIndex((q) => q.on);
    if (first < 0) continue;
    const ordered = pts.slice(first).concat(pts.slice(0, first));
    const T = (q) => [ox + q.x * scale, oy - q.y * scale];
    const poly = [T(ordered[0])];
    let i = 1;
    let prev = ordered[0];
    while (i <= ordered.length) {
      const cur = ordered[i % ordered.length];
      if (cur.on) { poly.push(T(cur)); prev = cur; i++; }
      else {
        const end = ordered[(i + 1) % ordered.length];
        const steps = 24;
        for (let s = 1; s <= steps; s++) {
          const t = s / steps, u = 1 - t;
          poly.push(T({ x: u * u * prev.x + 2 * u * t * cur.x + t * t * end.x, y: u * u * prev.y + 2 * u * t * cur.y + t * t * end.y }));
        }
        prev = end;
        i += 2;
      }
    }
    polys.push(poly);
  }
  return polys;
}

// Rasterize polygons to a coverage buffer (Float32 0..1), width x height, non-zero winding.
function rasterize(polys, width, height, sub = 16) {
  const cov = new Float32Array(width * height);
  const edges = [];
  for (const poly of polys) {
    for (let i = 0; i < poly.length; i++) {
      const a = poly[i], b = poly[(i + 1) % poly.length];
      if (a[1] === b[1]) continue;
      edges.push(a[1] < b[1]
        ? { x0: a[0], y0: a[1], x1: b[0], y1: b[1], dir: 1 }
        : { x0: b[0], y0: b[1], x1: a[0], y1: a[1], dir: -1 });
    }
  }
  for (let py = 0; py < height; py++) {
    for (let s = 0; s < sub; s++) {
      const y = py + (s + 0.5) / sub;
      const xs = [];
      for (const e of edges) {
        if (y >= e.y0 && y < e.y1) xs.push({ x: e.x0 + ((y - e.y0) / (e.y1 - e.y0)) * (e.x1 - e.x0), dir: e.dir });
      }
      xs.sort((p, q) => p.x - q.x);
      let wind = 0;
      for (let k = 0; k < xs.length - 1; k++) {
        wind += xs[k].dir;
        if (wind !== 0) {
          const a = Math.max(0, xs[k].x), b = Math.min(width, xs[k + 1].x);
          if (b <= a) continue;
          let ix = Math.floor(a);
          while (ix < b && ix < width) {
            const l = Math.max(a, ix), r = Math.min(b, ix + 1);
            cov[py * width + ix] += (r - l) / sub;
            ix++;
          }
        }
      }
    }
  }
  for (let i = 0; i < cov.length; i++) if (cov[i] > 1) cov[i] = 1;
  return cov;
}

module.exports = { parseTtf, glyphContours, advanceOf, flatten, rasterize };
