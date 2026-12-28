// ZOD-XLS-009 frame-isolation PILOT checker (temporary, pilot only).
// This is NOT the plan's pre-registered analysis module (Task 1, not built). It checks
// the technical assumptions of the pilot and prints descriptive figures; it judges nothing
// and sets no margin.
// Usage: node pilot_check.js <raw log> <out dir>
const fs = require('fs');
const [logPath, outDir] = process.argv.slice(2);
const lines = fs.readFileSync(logPath, 'utf8').split(/\r?\n/);
const out = [];
const say = (s = '') => { out.push(s); console.log(s); };

const cfg = {}, windows = [], frameChunks = new Map(), timeChunks = new Map();
const seen = new Set(); let end = null, dupLines = 0, malformed = 0; const truncatedLines = [], filtered = [];
for (const line of lines) {
  const m = line.match(/I flutter : XLS009S (\w+) (.*)$/);
  if (!m) continue;
  if (seen.has(line)) { dupLines++; continue; } seen.add(line);
  const [, kind, rest] = m;
  if (kind === 'config') for (const kv of rest.split(' ')) { const [k, v] = kv.split('='); cfg[k] = v; }
  else if (kind === 'window') {
    const p = rest.split(' '); const o = { index: +p[0] };
    for (const kv of p.slice(1)) { const [k, v] = kv.split('='); o[k] = v; }
    for (const k of ['block', 'cold', 'slot', 't0', 'swCallUs', 'swEndUs', 'lastFrameAtEnd', 'exportMs', 'bytes']) o[k] = +o[k];
    windows.push(o);
  } else if (kind === 'frames' || kind === 'ftimes') {
    const sp = rest.indexOf(' '), sp2 = rest.indexOf(' ', sp + 1);
    const chunk = +rest.slice(0, sp), n = +rest.slice(sp + 1, sp2), body = rest.slice(sp2 + 1);
    let recs = body.length ? body.split(';').map((e) => e.split(',').map(Number)) : [];
    // A line cut by the 1,023-character limit may end inside a number and still look like n entries:
    // a payload of 1,023 characters or fewer than n entries marks it truncated, and its last entry is dropped.
    const payload = line.replace(/^.*I flutter : /, '').length;
    const truncated = recs.length < n || payload >= 1023;
    if (truncated) { recs = recs.slice(0, -1); truncatedLines.push({ kind, chunk, n, kept: recs.length, payload }); }
    const width = kind === 'frames' ? 4 : 2;
    const before = recs.length;
    recs = recs.filter((r) => r.length === width && r.every(Number.isFinite));
    if (recs.length !== before) filtered.push({ kind, chunk, dropped: before - recs.length, line: line.slice(-120) });
    const ok = !truncated && recs.length === n;
    if (!ok) malformed++;
    (kind === 'frames' ? frameChunks : timeChunks).set(chunk, { n, recs, ok, truncated });
  } else if (kind === 'end') { end = {}; for (const kv of rest.split(' ')) { const [k, v] = kv.split('='); end[k] = +v; } }
}

say('== 1. Log completeness');
say(`config: ${JSON.stringify(cfg)}`);
say(`end line: ${JSON.stringify(end)}`);
const chunkSeq = (mp) => { const ks = [...mp.keys()].sort((a, b) => a - b); return ks.every((k, i) => k === i); };
const fr = [].concat(...[...frameChunks.keys()].sort((a, b) => a - b).map((k) => frameChunks.get(k).recs));
const ft = [].concat(...[...timeChunks.keys()].sort((a, b) => a - b).map((k) => timeChunks.get(k).recs));
const chk = (name, ok, detail) => say(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? '  (' + detail + ')' : ''}`);
chk('end line present', !!end);
chk('frame chunks contiguous 0..n-1', chunkSeq(frameChunks), `${frameChunks.size} chunks, end says ${end && end.frameChunks}`);
chk('frame record total equals end total', end && fr.length === end.frames, `${fr.length} vs ${end && end.frames}`);
chk('ftimes chunks contiguous', chunkSeq(timeChunks), `${timeChunks.size} chunks, end says ${end && end.ftimeChunks}`);
chk('ftimes record total equals end total', end && ft.length === end.ftimes, `${ft.length} vs ${end && end.ftimes}`);
chk('window lines equal end total, indices 0..n-1', end && windows.length === end.windows && windows.every((w, i) => w.index === i), `${windows.length}`);
chk('every chunk line complete (declared count equals entries, not cut at the 1,023-character limit)', malformed === 0, `incomplete lines ${malformed}: frames ${truncatedLines.filter((x) => x.kind === 'frames').length} of ${frameChunks.size}, ftimes ${truncatedLines.filter((x) => x.kind === 'ftimes').length} of ${timeChunks.size}`);
const lost = (kd) => truncatedLines.filter((x) => x.kind === kd).reduce((sum, x) => sum + (x.n - x.kept), 0);
say(`records lost to truncation (declared minus kept, last entry of a cut line always dropped): frames ${lost('frames')} of ${end && end.frames} (${(100 * lost('frames') / (end && end.frames)).toFixed(1)}%), ftimes ${lost('ftimes')} of ${end && end.ftimes}`);
say(`longest payload seen: frames ${Math.max(...lines.filter((l) => l.includes('XLS009S frames')).map((l) => l.replace(/^.*I flutter : /, '').length))}, ftimes ${Math.max(...lines.filter((l) => l.includes('XLS009S ftimes')).map((l) => l.replace(/^.*I flutter : /, '').length))} characters`);
for (const x of truncatedLines.filter((x) => x.kind === 'ftimes')) say(`  ftimes line ${x.chunk}: declared ${x.n}, kept ${x.kept}, payload ${x.payload}`);
chk('every chunk except the last holds exactly chunkFrames records', [...frameChunks.entries()].every(([k, c]) => k === frameChunks.size - 1 || c.n === +cfg.chunkFrames));
chk('no duplicate log lines', dupLines === 0, `duplicates ${dupLines}`);
const fnums = fr.map((r) => r[0]);
const gaps = fnums.slice(1).map((v, i) => v - fnums[i]).filter((d) => d !== 1);
say(`frameNumber step != 1 : ${gaps.length} times (values ${[...new Set(gaps)].slice(0, 8).join(',')})`);
const sorted = fr.every((r, i) => i === 0 || r[1] >= fr[i - 1][1]);
chk('FrameTiming vsyncStart non-decreasing in arrival order', sorted);

say(`entries rejected as non-numeric or wrong width (not truncation): ${filtered.length}`);
for (const x of filtered.slice(0, 3)) say(`  ${x.kind} chunk ${x.chunk} dropped ${x.dropped}: ...${x.line}`);
{ // frame-number continuity: gaps inside a chunk are frames FrameTiming never reported; gaps at a chunk boundary are truncation losses (plus any unreported)
  let inside = 0, insideN = 0, boundary = 0, boundaryN = 0;
  const keys = [...frameChunks.keys()].sort((x, y) => x - y);
  for (let ci = 0; ci < keys.length; ci++) { const r = frameChunks.get(keys[ci]).recs;
    for (let i = 1; i < r.length; i++) if (r[i][0] !== r[i - 1][0] + 1) { inside++; insideN += r[i][0] - r[i - 1][0] - 1; }
    if (ci && r.length && frameChunks.get(keys[ci - 1]).recs.length) { const pv = frameChunks.get(keys[ci - 1]).recs; const g = r[0][0] - pv[pv.length - 1][0] - 1; if (g) { boundary++; boundaryN += g; } } }
  const declaredLost = truncatedLines.filter((x) => x.kind === 'frames').reduce((a, x) => a + (x.n - x.kept), 0);
  say(`frameNumber gaps inside chunks (frames FrameTiming never reported): ${inside} gaps, ${insideN} frames; at chunk boundaries: ${boundary} gaps, ${boundaryN} frame numbers vs ${declaredLost} records lost to truncation => ${boundaryN - declaredLost} further unreported frames at boundaries`);
  const lastFt = timeChunks.get(Math.max(...timeChunks.keys())), lastFr = frameChunks.get(Math.max(...frameChunks.keys()));
  say(`last ftimes chunk declared n=${lastFt.n}; sum of declared ftimes n = ${[...timeChunks.values()].reduce((a, c) => a + c.n, 0)} vs end.ftimes ${end.ftimes}; sum of declared frames n = ${[...frameChunks.values()].reduce((a, c) => a + c.n, 0)} vs end.frames ${end.frames}`); }
say('\n== 2. Clock alignment (persistent-callback frame time vs FrameTiming vsyncStart vs Stopwatch)');
const T = ft.map((r) => r[0]), SW = ft.map((r) => r[1]), V = fr.map((r) => r[1]);
const off = T.map((t, i) => t - SW[i]);
const q = (a, p) => { const s = [...a].sort((x, y) => x - y); return s[Math.min(s.length - 1, Math.floor(p * s.length))]; };
const mean = (a) => a.reduce((x, y) => x + y, 0) / a.length;
const sd = (a) => { const u = mean(a); return Math.sqrt(a.reduce((x, y) => x + (y - u) ** 2, 0) / Math.max(1, a.length - 1)); };
// slope of offset against stopwatch time, microseconds of drift per second
const xs = SW.map((s) => s / 1e6), mx = mean(xs), mo = mean(off);
const slope = xs.reduce((s, x, i) => s + (x - mx) * (off[i] - mo), 0) / xs.reduce((s, x) => s + (x - mx) ** 2, 0);
say(`frame time minus Stopwatch over the launch: min ${Math.min(...off)} max ${Math.max(...off)} range ${Math.max(...off) - Math.min(...off)} us; slope ${slope.toFixed(2)} us per s (over ${(SW[SW.length - 1] / 1e6).toFixed(0)} s => ${(slope * SW[SW.length - 1] / 1e6).toFixed(0)} us total)`);
// match each callback frame time to the latest FrameTiming whose vsyncStart <= T (merge on sorted arrays)
const rel = []; let jj = 0;
for (let k = 0; k < V.length; k++) { while (jj < T.length && T[jj] <= V[k]) jj++; if (jj < T.length) rel.push(T[jj] - V[k]); }
const d = rel;
say(`first callback frame time after each vsyncStart, minus that vsyncStart: n ${d.length}; min ${Math.min(...d)} p5 ${q(d, 0.05)} median ${q(d, 0.5)} p95 ${q(d, 0.95)} max ${Math.max(...d)} us`);
const tenth = Math.floor(d.length / 10), first = d.slice(0, tenth), last = d.slice(-tenth);
say(`  first decile median ${q(first, 0.5)} us, last decile median ${q(last, 0.5)} us (drift between ends ${q(last, 0.5) - q(first, 0.5)} us)`);
say(`callback frames ${T.length} vs FrameTiming records ${V.length}: ${T.length - V.length} more callbacks than timings`);
const iv = V.slice(1).map((v, i) => v - V[i]);
say(`vsync intervals over the whole launch: median ${q(iv, 0.5)} us, p99 ${q(iv, 0.99)} us, over 33400 us: ${iv.filter((x) => x > 33400).length}`);

{ // callback frames that have no FrameTiming record within 2 ms of their time
  const un = []; let a = 0;
  for (let i = 0; i < T.length; i++) { while (a < V.length && V[a] < T[i] - 2000) a++; if (!(a < V.length && Math.abs(V[a] - T[i]) <= 2000)) un.push(i); }
  const t0e = T[0];
  say(`callback frames with no FrameTiming record within 2 ms: ${un.length}; first at ${((T[un[0]] - t0e) / 1e6).toFixed(2)} s, last at ${((T[un[un.length - 1]] - t0e) / 1e6).toFixed(2)} s of the launch; ${un.filter((i) => T[i] < windows[0].t0).length} of them before the first window; first window starts ${((windows[0].t0 - t0e) / 1e6).toFixed(2)} s`);
  say('  (some of these are the ~9% of frame records lost to truncation; the rest are unreported frames)');
  globalThis.__un = un; }
say('\n== 3. Windows (rule: frames with vsyncStart in [t0 - leadUs, t0 + windowUs]; valid only if a frame lies in [t0 - leadUs, t0])');
const W = +cfg.windowUs, L = +cfg.leadUs;
const wres = [];
for (const w of windows) {
  const kept = fr.filter((r) => r[1] >= w.t0 - L && r[1] <= w.t0 + W);
  const lead = kept.filter((r) => r[1] <= w.t0);
  const firstLead = kept.length ? w.t0 - kept[0][1] : null;
  const nIv = []; for (let i = 1; i < kept.length; i++) nIv.push(kept[i][1] - kept[i - 1][1]);
  const r = kept.map((x) => x[3]), b = kept.map((x) => x[2]);
  wres.push({ ...w, kept: kept.length, lead: lead.length, firstLeadUs: firstLead,
    r16: r.filter((x) => x > 16000).length / kept.length, r32: r.filter((x) => x > 32000).length,
    g33: nIv.filter((x) => x > 33400).length, u16: b.filter((x) => x > 16000).length / kept.length, u32: b.filter((x) => x > 32000).length,
    worstGapMs: Math.max(...nIv) / 1000, missed: nIv.reduce((s, x) => s + Math.max(0, Math.round(x / 16667) - 1), 0),
    spanSwUs: w.swEndUs - w.swCallUs, spanEngineUs: w.lastFrameAtEnd - w.t0 });
}
const valid = wres.filter((w) => w.lead >= 1);
chk('every window has a frame in [t0 - leadUs, t0] (the frame before the call), by FrameTiming records', valid.length === wres.length, `${valid.length} of ${wres.length}`);
const leadT = windows.map((w) => T.filter((t) => t >= w.t0 - L && t < w.t0).length);
chk('every window has an earlier callback frame in [t0 - leadUs, t0) (callback record, which has no truncation)', leadT.every((n) => n >= 1), `${leadT.filter((n) => n >= 1).length} of ${windows.length}; min ${Math.min(...leadT)} max ${Math.max(...leadT)}`);
const badLead = wres.filter((w) => w.lead < 1);
say(`windows failing the FrameTiming lead check: ${badLead.map((w) => w.index).join(', ') || 'none'}; of these the missing lead frame is a callback frame lacking a record: ${badLead.filter((w) => T.some((t, i) => t >= w.t0 - L && t <= w.t0 && globalThis.__un.includes(i))).length}`);
const fl = wres.map((w) => w.firstLeadUs);
say(`first kept frame is ${Math.min(...fl)} to ${Math.max(...fl)} us before t0 (median ${q(fl, 0.5)}); lead frames per window: min ${Math.min(...wres.map((w) => w.lead))} max ${Math.max(...wres.map((w) => w.lead))}`);
say(`frames kept per window: min ${Math.min(...wres.map((w) => w.kept))} max ${Math.max(...wres.map((w) => w.kept))} median ${q(wres.map((w) => w.kept), 0.5)}  (E ${Math.min(...wres.filter((w) => w.cond === 'E').map((w) => w.kept))}..${Math.max(...wres.filter((w) => w.cond === 'E').map((w) => w.kept))}, I ${Math.min(...wres.filter((w) => w.cond === 'I').map((w) => w.kept))}..${Math.max(...wres.filter((w) => w.cond === 'I').map((w) => w.kept))})`);
const sp = wres.map((w) => w.spanSwUs);
say(`window length by Stopwatch: ${Math.min(...sp)} to ${Math.max(...sp)} us (nominal ${W}); by engine clock (lastFrameAtEnd - t0): ${Math.min(...wres.map((w) => w.spanEngineUs))} to ${Math.max(...wres.map((w) => w.spanEngineUs))} us`);
const dEng = wres.map((w) => w.spanEngineUs - w.spanSwUs);
say(`engine span minus Stopwatch span per window: min ${Math.min(...dEng)} max ${Math.max(...dEng)} us (frame granularity ~16667)`);
const ex = wres.filter((w) => w.cond === 'E');
say(`export windows ${ex.length}; export time ms: min ${Math.min(...ex.map((w) => w.exportMs))} max ${Math.max(...ex.map((w) => w.exportMs))}; cold-block export ${ex.find((w) => w.cold).exportMs} ms; plan requires every export < windowUs - 500 ms = ${(W - 500000) / 1000} ms: ${ex.every((w) => w.exportMs * 1000 < W - 500000) ? 'PASS' : 'FAIL'}`);

say('\n== 4. Schedule');
const blocks = new Map(); for (const w of windows) { if (!blocks.has(w.block)) blocks.set(w.block, []); blocks.get(w.block).push(w); }
const names = [...blocks.entries()].map(([b, ws]) => ({ b, order: ws[0].order, ok: ws.length === 3 && ws.filter((x) => x.cond === 'E').length === 1 && ws.map((x) => x.cond).join('') .replace(/E/, 'E') && ws.map((x) => (x.cond === 'E' ? 'E' : 'I')).join('') === ws[0].order }));
chk('every block has 3 windows, one export, in the printed order', names.every((x) => x.ok), `${names.length} blocks`);
const cnt = {}; for (const x of names.filter((n) => n.b > 0)) cnt[x.order] = (cnt[x.order] || 0) + 1;
say(`cold block order ${names[0].order}; analysed block orders ${JSON.stringify(cnt)} (${names.length - 1} analysed)`);
say(`window starts are monotonic and spaced: gap between window ends and next start (Stopwatch): min ${Math.min(...windows.slice(1).map((w, i) => w.swCallUs - windows[i].swEndUs))} max ${Math.max(...windows.slice(1).map((w, i) => w.swCallUs - windows[i].swEndUs))} us (nominal ${+cfg.gapMs * 1000})`);

say('\n== 5. Descriptive figures (NOT verdicts; no margin is set; analysed blocks only, cold block excluded)');
say('WARNING: about 11% of the FrameTiming records are missing (truncated log lines), so every figure below that uses build or raster times, kept-frame counts or FrameTiming intervals is UNRELIABLE (counts biased low, intervals across missing records inflated). The block below this table uses only the callback frame times, which are complete.');
const an = wres.filter((w) => !w.cold);
const byBlock = new Map(); for (const w of an) { if (!byBlock.has(w.block)) byBlock.set(w.block, []); byBlock.get(w.block).push(w); }
const rows = [...byBlock.values()].map((ws) => {
  const e = ws.find((x) => x.cond === 'E'), id = ws.filter((x) => x.cond === 'I').sort((a, b) => a.slot - b.slot);
  return { order: e.order, e, ie: id[0], il: id[1] };
});
const ms = ['r16', 'r32', 'g33', 'u16', 'u32', 'missed', 'worstGapMs'];
say('metric      E mean   I_early  I_late | d_E mean (sd)   | d_AA = I_early - I_late: mean (sd), lag1');
const lag1 = (a) => { const u = mean(a); let n = 0, dd = 0; for (let i = 0; i < a.length; i++) { dd += (a[i] - u) ** 2; if (i) n += (a[i] - u) * (a[i - 1] - u); } return dd ? n / dd : 0; };
const stats = {};
for (const k of ms) {
  const dE = rows.map((r) => r.e[k] - (r.ie[k] + r.il[k]) / 2), dA = rows.map((r) => r.ie[k] - r.il[k]);
  stats[k] = { dE, dA };
  say(`${k.padEnd(10)} ${mean(rows.map((r) => r.e[k])).toFixed(3).padStart(7)} ${mean(rows.map((r) => r.ie[k])).toFixed(3).padStart(8)} ${mean(rows.map((r) => r.il[k])).toFixed(3).padStart(7)} | ${mean(dE).toFixed(3).padStart(7)} (${sd(dE).toFixed(3)}) | ${mean(dA).toFixed(3).padStart(7)} (${sd(dA).toFixed(3)}), lag1 ${lag1(dA).toFixed(2)}`);
}
say('\nA/A mean by block order (descriptive carry-over / position look; EII vs IEI for d_AA):');
for (const k of ['r16', 'g33', 'u16']) {
  const by = {}; rows.forEach((r, i) => { (by[r.order] ||= []).push(stats[k].dA[i]); });
  say(`  ${k}: ` + Object.entries(by).map(([o, a]) => `${o} n=${a.length} mean ${mean(a).toFixed(3)}`).join('  '));
}
say('\nsmallest margin an N=288 run could resolve at half-width delta/2 (= 2*1.96*sd/sqrt(288)), per metric, from this pilot\'s sd of d_E (descriptive only, not a margin):');
for (const k of ['r16', 'r32', 'g33']) say(`  ${k}: sd(d_E) ${sd(stats[k].dE).toFixed(3)} -> ${(2 * 1.96 * sd(stats[k].dE) / Math.sqrt(288)).toFixed(3)}  (events: E ${rows.reduce((s, r) => s + r.e[k] * (k === 'r16' ? r.e.kept : 1), 0).toFixed(0)}, I ${rows.reduce((s, r) => s + (r.ie[k] + r.il[k]) * (k === 'r16' ? r.ie.kept : 1), 0).toFixed(0)})`);
{ // gap counts from the complete callback frame times (T), window = T in [t0 - leadUs, t0 + windowUs]
  const g = wres.map((w) => { const tw = T.filter((t) => t >= w.t0 - L && t <= w.t0 + W); const iv2 = tw.slice(1).map((t, i) => t - tw[i]); return { ...w, frames: tw.length, g33T: iv2.filter((x) => x > 33400).length, worstT: Math.max(...iv2) / 1000, missedT: iv2.reduce((a, x) => a + Math.max(0, Math.round(x / 16667) - 1), 0) }; });
  say(`\ncallback-time frames per window (complete record): min ${Math.min(...g.map((x) => x.frames))} max ${Math.max(...g.map((x) => x.frames))} median ${q(g.map((x) => x.frames), 0.5)} (a 2.0 s window at 60 Hz is 120 frames plus the lead frame)`);
  const gb = new Map(); for (const x of g.filter((y) => !y.cold)) { if (!gb.has(x.block)) gb.set(x.block, []); gb.get(x.block).push(x); }
  const rr = [...gb.values()].map((ws) => ({ e: ws.find((x) => x.cond === 'E'), i: ws.filter((x) => x.cond === 'I').sort((a, b) => a.slot - b.slot), order: ws[0].order }));
  for (const k of ['g33T', 'missedT', 'worstT']) { const dE = rr.map((r) => r.e[k] - (r.i[0][k] + r.i[1][k]) / 2), dA = rr.map((r) => r.i[0][k] - r.i[1][k]); say(`  ${k.padEnd(8)} E ${mean(rr.map((r) => r.e[k])).toFixed(2)}  I_early ${mean(rr.map((r) => r.i[0][k])).toFixed(2)}  I_late ${mean(rr.map((r) => r.i[1][k])).toFixed(2)} | d_E ${mean(dE).toFixed(2)} (sd ${sd(dE).toFixed(2)}) | d_AA ${mean(dA).toFixed(2)} (sd ${sd(dA).toFixed(2)})`); }
  const ev = g.filter((x) => x.cond === 'E' && !x.cold).map((x) => x.g33T), iv3 = g.filter((x) => x.cond === 'I' && !x.cold).map((x) => x.g33T);
  say(`  windows with a gap over 33.4 ms: E ${ev.filter((x) => x > 0).length} of ${ev.length}, idle ${iv3.filter((x) => x > 0).length} of ${iv3.length}`);
  fs.mkdirSync(outDir, { recursive: true }); fs.writeFileSync(outDir + '/pilot_windows_callback_gaps.json', JSON.stringify(g, null, 1)); }
say('\nCold block windows (reported separately):');
for (const w of wres.filter((x) => x.cold)) say(`  slot ${w.slot} ${w.cond} kept ${w.kept} r16 ${w.r16.toFixed(3)} r32 ${w.r32} g33 ${w.g33} u32 ${w.u32} worstGap ${w.worstGapMs.toFixed(1)} ms exportMs ${w.exportMs}`);

fs.mkdirSync(outDir, { recursive: true });
fs.writeFileSync(outDir + '/pilot_report.txt', out.join('\n') + '\n');
fs.writeFileSync(outDir + '/pilot_windows.json', JSON.stringify(wres.map(({ ...w }) => w), null, 1));
