// ZOD-XLS-009 frame-isolation PILOT 2 checker (technical validity only).
// It checks the instrument and prints no performance metric and no margin.
// It is NOT the plan's pre-registered analysis module (Task 1, not built).
// Usage: node pilot2_check.js <raw log> <out dir>
//
// The line format and the checksum are those of
// apps/astro_mobile/integration_test/support/frame_study_log.dart:
//   XLS009S <kind> <chunk> <n> <rec>;<rec>;... #<checksum>
//   checksum = sum of every integer of the line's records modulo 1,000,000,007
const fs = require('fs');
const [logPath, outDir] = process.argv.slice(2);
const MOD = 1000000007, LIMIT = 1023, GUARD = 900;
const out = [], fails = [];
const say = (s = '') => { out.push(s); console.log(s); };
const chk = (name, ok, detail) => { say(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? '  (' + detail + ')' : ''}`); if (!ok) fails.push(name); };
const crc = (recs) => recs.reduce((a, r) => r.reduce((b, v) => (b + (v % MOD)) % MOD, a), 0);
// the same vectors as the Dart test
if (crc([[1, 2], [3, 4]]) !== 10 || crc([[1000000006, 2]]) !== 1) { console.error('checksum self-test failed'); process.exit(2); }

const raw = fs.readFileSync(logPath, 'utf8').split(/\r?\n/);
const payloads = [];
for (const line of raw) { const m = line.match(/I flutter : (XLS009S .*)$/); if (m) payloads.push(m[1]); }
say('== 1. Line integrity');
say(`XLS009S lines: ${payloads.length}`);
const longest = Math.max(...payloads.map((p) => p.length));
chk('no payload reaches the 1,023-character cut', payloads.every((p) => p.length < LIMIT), `longest ${longest}`);
chk(`no payload passes the ${GUARD}-character guard`, payloads.every((p) => p.length <= GUARD), `longest ${longest}`);
const dupes = payloads.length - new Set(payloads).size;
chk('no duplicate lines', dupes === 0, `duplicates ${dupes}`);

const kinds = { config: [], window: [], frames: [], ftimes: [], end: [] }, badLines = [];
payloads.forEach((p, i) => { const k = p.split(' ')[1]; if (kinds[k]) kinds[k].push({ p, i }); else badLines.push(p.slice(0, 60)); });
chk('every line is of a known kind', badLines.length === 0, badLines.join(' | '));
chk('exactly one config line and one end line, and the end line is the last', kinds.config.length === 1 && kinds.end.length === 1 && kinds.end[0].i === payloads.length - 1);
const kv = (s) => Object.fromEntries(s.split(' ').filter((x) => x.includes('=')).map((x) => x.split('=')).map(([k, v]) => [k, +v === +v ? +v : v]));
const cfg = kinds.config.length ? kv(kinds.config[0].p) : {}, end = kinds.end.length ? kv(kinds.end[0].p) : {};
say(`config: ${JSON.stringify(cfg)}`);
say(`end:    ${JSON.stringify(end)}`);

function decode(p) {
  if (p.length >= LIMIT) throw new Error('may be cut');
  const h = p.lastIndexOf(' #'); if (h < 0) throw new Error('no checksum');
  const head = p.slice(0, h).split(' '); if (head.length < 4) throw new Error('bad header');
  const chunk = +head[2], n = +head[3], body = head.slice(4).join(' ');
  const recs = body === '' ? [] : body.split(';').map((r) => r.split(',').map((v) => { if (!/^-?\d+$/.test(v)) throw new Error('not an integer'); return Number(v); }));
  if (recs.length !== n) throw new Error(`declared ${n}, found ${recs.length}`);
  if (crc(recs) !== +p.slice(h + 2)) throw new Error('checksum mismatch');
  return { chunk, recs };
}
const sets = {};
for (const kind of ['frames', 'ftimes']) {
  const bad = [], seen = new Map(); let total = 0, sum = 0;
  for (const { p } of kinds[kind]) { try { const d = decode(p); if (seen.has(d.chunk)) bad.push(`duplicate chunk ${d.chunk}`); seen.set(d.chunk, d.recs); total += d.recs.length; sum = (sum + crc(d.recs)) % MOD; } catch (e) { bad.push(`${p.slice(0, 40)}...: ${e.message}`); } }
  const ordered = [...seen.keys()].sort((a, b) => a - b), contiguous = ordered.every((c, i) => c === i);
  sets[kind] = ordered.flatMap((c) => seen.get(c));
  const lines = kinds[kind].length, key = kind === 'frames' ? ['frames', 'frameLines', 'framesCrc'] : ['ftimes', 'ftimeLines', 'ftimesCrc'];
  chk(`${kind}: every line decodes (count, checksum, integers)`, bad.length === 0, bad.length ? bad.slice(0, 3).join(' ; ') : `${lines} lines`);
  chk(`${kind}: chunks contiguous from 0, none missing or duplicated`, contiguous && seen.size === lines, `${seen.size} chunks, ${lines} lines`);
  chk(`${kind}: line count equals the end line`, lines === end[key[1]], `${lines} vs ${end[key[1]]}`);
  chk(`${kind}: record total equals the end line`, total === end[key[0]], `${total} vs ${end[key[0]]}`);
  chk(`${kind}: checksum equals the end line`, sum === end[key[2]], `${sum} vs ${end[key[2]]}`);
  chk(`${kind}: at most ${cfg.maxRecords} records per line`, kinds[kind].every(({ p }) => { try { return decode(p).recs.length <= cfg.maxRecords; } catch { return false; } }));
}
// windows
const windows = kinds.window.map(({ p }) => { const a = p.split(' '); const o = kv(a.slice(3).join(' ')); const f = Object.fromEntries(a.slice(3).filter((x) => x.includes('=')).map((x) => x.split('='))); return { index: +a[2], block: o.block, cold: o.cold, order: f.order, slot: o.slot, cond: f.cond, t0: o.t0, swCallUs: o.swCallUs, swEndUs: o.swEndUs, lastFrameAtEnd: o.lastFrameAtEnd, exportMs: o.exportMs }; });
chk('window lines: count equals the end line and the config schedule, indices 0..n-1', windows.length === end.windows && windows.length === cfg.scheduleBlocks * 3 && windows.every((w, i) => w.index === i), `${windows.length}`);
chk('counters: lateCallbacks is reported and swTotalUs present', Number.isFinite(end.lateCallbacks) && end.swTotalUs > 0, `lateCallbacks ${end.lateCallbacks} (frame callbacks after recording stopped; not in the totals)`);

const F = sets.frames, C = sets.ftimes;
const fn = F.map((r) => r[0]), V = F.map((r) => r[1]), B = F.map((r) => r[2]), R = F.map((r) => r[3]), RF = F.map((r) => r[4]);
const T = C.map((r) => r[0]), SW = C.map((r) => r[1]);
say('\n== 2. Frame records');
chk('frameNumber strictly increasing', fn.every((v, i) => i === 0 || v > fn[i - 1]));
chk('vsyncStart non-decreasing', V.every((v, i) => i === 0 || v >= V[i - 1]));
chk('callback frame times non-decreasing', T.every((v, i) => i === 0 || v >= T[i - 1]));
chk('every record has positive build and raster time and a raster finish after the vsync', F.every((r) => r[2] >= 0 && r[3] > 0 && r[4] > r[1]));
// unreported frames: frameNumber gaps (record count itself is complete, so a gap is a frame never reported)
const gaps = []; for (let i = 1; i < fn.length; i++) if (fn[i] !== fn[i - 1] + 1) gaps.push({ i, skipped: fn[i] - fn[i - 1] - 1, prevV: V[i - 1], nextV: V[i], prevRasterFinish: RF[i - 1], prevRaster: R[i - 1] });
const skipped = gaps.reduce((a, g) => a + g.skipped, 0);
say(`unreported frames (frameNumber gaps; every record is present, so these are frames FrameTiming never reported): ${gaps.length} gaps, ${skipped} frames of ${fn.length + skipped} (${(100 * skipped / (fn.length + skipped)).toFixed(2)}%). REPORTED, not a capture failure, never imputed.`);
if (gaps.length) {
  const late = gaps.map((g) => (g.prevRasterFinish - (g.prevV + 16667)) / 1000);
  const allLate = F.slice(0, -1).map((r, i) => (r[4] - (r[1] + 16667)) / 1000);
  const med = (a) => [...a].sort((x, y) => x - y)[a.length >> 1];
  say(`  hypothesis check (not a finding): the frame before a gap finished raster this many ms after the next vsync slot began: median ${med(late).toFixed(1)} ms over the gaps, against ${med(allLate).toFixed(1)} ms over all frames; before a gap the raster time was over 16 ms in ${gaps.filter((g) => g.prevRaster > 16000).length} of ${gaps.length}, over all frames in ${(100 * R.filter((x) => x > 16000).length / R.length).toFixed(1)}%`);
  say(`  skipped per gap: ${JSON.stringify(gaps.reduce((o, g) => { o[g.skipped] = (o[g.skipped] || 0) + 1; return o; }, {}))}`);
}
say(`callback frames ${T.length}, FrameTiming records ${F.length}, unreported by frameNumber ${skipped}: callbacks minus (records + unreported) = ${T.length - F.length - skipped} (informational: no expected value is defined for it, and it is not claimed to reconcile)`);
const lastW = windows[windows.length - 1];
chk('FrameTiming records reach past the end of the last window (a record with vsyncStart after t0 + windowUs)', V.some((v) => v > lastW.t0 + cfg.windowUs));

say('\n== 3. Clock alignment');
const mean = (a) => a.reduce((x, y) => x + y, 0) / a.length;
const off = T.map((t, i) => t - SW[i]), xs = SW.map((s) => s / 1e6), mx = mean(xs), mo = mean(off);
const slope = xs.reduce((s, x, i) => s + (x - mx) * (off[i] - mo), 0) / xs.reduce((s, x) => s + (x - mx) ** 2, 0), spanS = (SW[SW.length - 1] - SW[0]) / 1e6;
say(`frame time minus Stopwatch: slope ${slope.toFixed(2)} us per s, over ${spanS.toFixed(0)} s = ${(slope * spanS).toFixed(0)} us total; range ${Math.max(...off) - Math.min(...off)} us (late callbacks make it wide)`);
chk('engine clock and Stopwatch agree within 1 ms over the launch (a technical tolerance for this check, not an acceptance threshold)', Math.abs(slope * spanS) <= 1000);
// phase between callback frame time and the nearest vsyncStart
const phase = []; let j = 0;
for (const t of T) { while (j + 1 < V.length && V[j + 1] <= t + 8333) j++; if (Math.abs(V[j] - t) <= 8333) phase.push([t, t - V[j]]); }
const q = (a, p) => [...a].sort((x, y) => x - y)[Math.min(a.length - 1, Math.floor(p * a.length))];
const pd = phase.map((x) => x[1]), tenth = Math.floor(pd.length / 10);
say(`callback frame time minus the nearest vsyncStart: n ${pd.length}; p5 ${q(pd, 0.05)} median ${q(pd, 0.5)} p95 ${q(pd, 0.95)} us; first decile median ${q(pd.slice(0, tenth), 0.5)} us, last decile median ${q(pd.slice(-tenth), 0.5)} us`);
chk('callback frame time and vsyncStart stay in phase within 1 ms, and do not drift by more than 1 ms between the first and last tenth (technical tolerance)', Math.max(Math.abs(q(pd, 0.05)), Math.abs(q(pd, 0.95))) <= 1000 && Math.abs(q(pd.slice(-tenth), 0.5) - q(pd.slice(0, tenth), 0.5)) <= 1000);

say('\n== 4. Windows (rule: frames with vsyncStart in [t0 - leadUs, t0 + windowUs]; valid only if a frame lies in [t0 - leadUs, t0])');
// A gap is attributed to the window containing the reported frame that FOLLOWS it.
const gapNext = gaps.map((g) => ({ ...g, nextV: V[g.i], skipped: g.skipped }));
const W = cfg.windowUs, L = cfg.leadUs, wr = windows.map((w) => {
  const kept = F.filter((r) => r[1] >= w.t0 - L && r[1] <= w.t0 + W), lead = kept.filter((r) => r[1] <= w.t0).length;
  const leadCb = T.filter((t) => t >= w.t0 - L && t < w.t0).length;
  const unrep = gapNext.filter((g) => g.nextV >= w.t0 - L && g.nextV <= w.t0 + W).reduce((a, g) => a + g.skipped, 0);
  const cb = T.filter((t) => t >= w.t0 - L && t <= w.t0 + W).length;
  return { ...w, kept: kept.length, lead, leadCb, unreported: unrep, callbacks: cb, swSpan: w.swEndUs - w.swCallUs };
});
chk('every window has a FrameTiming record with vsyncStart in [t0 - leadUs, t0] (the frame before the call)', wr.every((w) => w.lead >= 1), `${wr.filter((w) => w.lead >= 1).length} of ${wr.length}; failing windows ${wr.filter((w) => w.lead < 1).map((w) => w.index).join(',') || 'none'}`);
chk('every window has an earlier callback frame in [t0 - leadUs, t0)', wr.every((w) => w.leadCb >= 1), `${wr.filter((w) => w.leadCb >= 1).length} of ${wr.length}`);
say(`lead frames per window (FrameTiming): min ${Math.min(...wr.map((w) => w.lead))} max ${Math.max(...wr.map((w) => w.lead))}; frames kept per window: min ${Math.min(...wr.map((w) => w.kept))} max ${Math.max(...wr.map((w) => w.kept))}; callback frames per window: min ${Math.min(...wr.map((w) => w.callbacks))} max ${Math.max(...wr.map((w) => w.callbacks))}`);
chk('window length by Stopwatch is the nominal length within 5 ms', wr.every((w) => Math.abs(w.swSpan - W) <= 5000), `${Math.min(...wr.map((w) => w.swSpan))} to ${Math.max(...wr.map((w) => w.swSpan))} us`);
const ex = wr.filter((w) => w.cond === 'E');
chk('every export finished inside windowUs - 500 ms (plan)', ex.every((w) => w.exportMs * 1000 < W - 500000), `${Math.min(...ex.map((w) => w.exportMs))} to ${Math.max(...ex.map((w) => w.exportMs))} ms over ${ex.length} exports; cold ${ex.find((w) => w.cold).exportMs} ms`);
const unrE = wr.filter((w) => w.cond === 'E').reduce((a, w) => a + w.unreported, 0), unrI = wr.filter((w) => w.cond === 'I').reduce((a, w) => a + w.unreported, 0);
say(`unreported frames inside windows (counts, for the validity record): export windows ${unrE} over ${ex.length} windows, idle windows ${unrI} over ${wr.length - ex.length} windows; windows containing at least one: ${wr.filter((w) => w.unreported > 0).map((w) => w.index + w.cond).join(' ') || 'none'}`);

say('\n== 5. Schedule');
const byBlock = new Map(); for (const w of wr) { if (!byBlock.has(w.block)) byBlock.set(w.block, []); byBlock.get(w.block).push(w); }
const names = [...byBlock.entries()].map(([b, ws]) => ({ b, order: ws[0].order, ok: ws.length === 3 && ws.filter((x) => x.cond === 'E').length === 1 && ws.map((x) => (x.cond === 'E' ? 'E' : 'I')).join('') === ws[0].order }));
chk('every block has 3 windows, exactly one export, in its printed order', names.every((x) => x.ok), `${names.length} blocks`);
const cnt = {}; for (const x of names.filter((n) => n.b > 0)) cnt[x.order] = (cnt[x.order] || 0) + 1;
chk('the analysed blocks use the three orders equally often', Object.keys(cnt).length === 3 && new Set(Object.values(cnt)).size === 1, `${JSON.stringify(cnt)}; cold block ${names[0].order}`);
const gapsUs = windows.slice(1).map((w, i) => w.swCallUs - windows[i].swEndUs);
chk('windows are monotonic and the gaps are the nominal 1.5 s within 10 ms', windows.every((w, i) => i === 0 || w.swCallUs > windows[i - 1].swEndUs) && gapsUs.every((g) => Math.abs(g - cfg.gapMs * 1000) <= 10000), `${Math.min(...gapsUs)} to ${Math.max(...gapsUs)} us`);

say(`\n== OVERALL: ${fails.length === 0 ? 'ALL TECHNICAL CHECKS PASS' : 'FAILED: ' + fails.length + ' check(s): ' + fails.join(' | ')}`);
fs.mkdirSync(outDir, { recursive: true });
fs.writeFileSync(outDir + '/pilot2_report.txt', out.join('\n') + '\n');
fs.writeFileSync(outDir + '/pilot2_windows.json', JSON.stringify(wr, null, 1));
process.exit(fails.length ? 1 : 0);
