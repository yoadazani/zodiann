// ZOD-XLS-009 pilot 1: where do the frames that FrameTiming never reported fall?
// Uses only gaps INSIDE an intact (not cut) record run, so truncation cannot explain them.
// Usage: node missing_frames_analysis.js <raw log>
const fs = require('fs');
const lines = fs.readFileSync(process.argv[2], 'utf8').split(/\r?\n/);
const win = [], frameLines = new Map(), ft = [];
for (const line of lines) {
  const m = line.match(/I flutter : XLS009S (\w+) (.*)$/); if (!m) continue;
  const [, kind, rest] = m;
  if (kind === 'window') { const o = { }; for (const kv of rest.split(' ').slice(1)) { const [k, v] = kv.split('='); o[k] = v; } win.push({ t0: +o.t0, cond: o.cond, cold: +o.cold, block: +o.block, slot: +o.slot, idx: +rest.split(' ')[0] }); }
  else if (kind === 'frames') { const a = rest.split(' '); const chunk = +a[0], n = +a[1]; let recs = a.slice(2).join(' ').split(';').map((e) => e.split(',').map(Number)); const cut = recs.length < n || line.replace(/^.*I flutter : /, '').length >= 1023; if (cut) recs = recs.slice(0, -1); frameLines.set(chunk, recs.filter((r) => r.length === 4)); }
  else if (kind === 'ftimes') for (const e of rest.split(' ').slice(2).join(' ').split(';')) { const r = e.split(',').map(Number); if (r.length === 2) ft.push(r[0]); }
}
const T = ft;
const gaps = [];
for (const [chunk, r] of frameLines) for (let i = 1; i < r.length; i++) if (r[i][0] !== r[i - 1][0] + 1) {
  const skipped = r[i][0] - r[i - 1][0] - 1, dt = r[i][1] - r[i - 1][1];
  const cbs = T.filter((t) => t > r[i - 1][1] + 1000 && t < r[i][1] - 1000).length; // callbacks strictly between the neighbours
  const inW = win.find((w) => r[i - 1][1] >= w.t0 - 20000 && r[i - 1][1] <= w.t0 + 2000000);
  gaps.push({ chunk, prevFn: r[i - 1][0], skipped, dtMs: dt / 1000, cbsBetween: cbs, prevRasterMs: r[i - 1][3] / 1000, prevBuildMs: r[i - 1][2] / 1000, nextRasterMs: r[i][3] / 1000, window: inW ? `${inW.idx}${inW.cond}${inW.cold ? 'c' : ''}` : 'gap/warm' });
}
console.log(`gaps inside intact runs: ${gaps.length}; skipped frame numbers: ${gaps.reduce((a, g) => a + g.skipped, 0)}`);
console.log('skipped per gap:', JSON.stringify(gaps.reduce((o, g) => { o[g.skipped] = (o[g.skipped] || 0) + 1; return o; }, {})));
const byW = gaps.reduce((o, g) => { const k = g.window === 'gap/warm' ? 'outside' : (g.window.includes('E') ? 'E window' : 'I window'); o[k] = (o[k] || 0) + g.skipped; return o; }, {});
console.log('skipped frames by where they fall (previous frame in window):', JSON.stringify(byW));
const eT = win.filter((w) => w.cond === 'E').length * 2, iT = win.filter((w) => w.cond === 'I').length * 2;
console.log(`window time: E ${eT} s, I ${iT} s of 2 s windows; the rest of the launch is gaps and warm-up`);
const med = (a) => a.sort((x, y) => x - y)[a.length >> 1];
console.log(`interval between the neighbours (ms): median ${med(gaps.map((g) => g.dtMs)).toFixed(1)}, min ${Math.min(...gaps.map((g) => g.dtMs)).toFixed(1)}, max ${Math.max(...gaps.map((g) => g.dtMs)).toFixed(1)} (one frame is 16.7)`);
console.log(`callback frames between the neighbours: ${JSON.stringify(gaps.reduce((o, g) => { o[g.cbsBetween] = (o[g.cbsBetween] || 0) + 1; return o; }, {}))} ; strictly between the neighbours, the normal count equals the skipped count (one callback per skipped slot)`);
console.log(`raster time (ms) of the frame before the gap: median ${med(gaps.map((g) => g.prevRasterMs)).toFixed(1)}, over 16 ms in ${gaps.filter((g) => g.prevRasterMs > 16).length} of ${gaps.length}; of all frames ${(100 * [...frameLines.values()].flat().filter((r) => r[3] > 16000).length / [...frameLines.values()].flat().length).toFixed(1)}% exceed 16 ms`);
for (const g of gaps.slice(0, 12)) console.log(JSON.stringify(g));
