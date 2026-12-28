// ZOD-XLS-009 pilot 2: POST-HOC analysis, written AFTER pilot2_check.js reported two failed checks.
// It does not replace that verdict. It examines the two failures and the frame/callback matching.
// Usage: node posthoc_pilot2.js <raw log>
const fs = require('fs');
const raw = fs.readFileSync(process.argv[2], 'utf8').split(/\r?\n/).map((l) => (l.match(/I flutter : (XLS009S .*)$/) || [])[1]).filter(Boolean);
const win = raw.filter((p) => p.startsWith('XLS009S window')).map((p) => { const a = p.split(' '); const o = Object.fromEntries(a.slice(3).filter((x) => x.includes('=')).map((x) => x.split('='))); return { i: +a[2], cond: o.cond, block: +o.block, t0: +o.t0, span: +o.swEndUs - +o.swCallUs }; });
const dec = (k) => raw.filter((p) => p.startsWith('XLS009S ' + k + ' ')).flatMap((p) => { const h = p.lastIndexOf(' #'); const head = p.slice(0, h).split(' '); return head.slice(4).join(' ').split(';').map((r) => r.split(',').map(Number)); });
const F = dec('frames'), C = dec('ftimes'), V = F.map((r) => r[1]), T = C.map((r) => r[0]);
console.log('== A. The frame before the call, by FrameTiming (a frame with vsyncStart in [t0 - 20000, t0 - 5000])');
const before = win.map((w) => V.filter((v) => v >= w.t0 - 20000 && v <= w.t0 - 5000).length);
console.log(`windows with such a frame: ${before.filter((n) => n >= 1).length} of ${win.length}; min ${Math.min(...before)} max ${Math.max(...before)}`);
console.log('  (the plain rule of the plan, a frame in [t0 - 20000, t0], is also met by the frame at t0 itself, so it is the weaker of the two)');
console.log('\n== B. Callback frame times against FrameTiming records (matched within 2 ms)');
const matchSide = (A, B) => { const un = []; let j = 0; for (let i = 0; i < A.length; i++) { while (j < B.length && B[j] < A[i] - 2000) j++; if (!(j < B.length && Math.abs(B[j] - A[i]) <= 2000)) un.push(i); } return un; };
const unT = matchSide(T, V), unV = matchSide(V, T);
console.log(`callbacks with no FrameTiming record: ${unT.length}; FrameTiming records with no callback: ${unV.length}; callbacks ${T.length}, records ${V.length}`);
const inWin = (t) => win.some((w) => t >= w.t0 - 20000 && t <= w.t0 + 2000000);
console.log(`  callbacks without a record that fall inside a window: ${unT.filter((i) => inWin(T[i])).length}; records without a callback inside a window: ${unV.filter((i) => inWin(V[i])).length}`);
console.log('\n== C. Window lengths by Stopwatch (the nominal length is 2,000,000 us)');
const over = win.map((w) => w.span - 2000000);
console.log(`minus nominal: min ${Math.min(...over)} max ${Math.max(...over)} us; windows over +5000: ${win.filter((w) => w.span - 2000000 > 5000).map((w) => w.i + w.cond + ' (+' + (w.span - 2000000) + ')').join(', ')}`);
console.log('  the frames of a window are chosen by the engine-clock constant t0 + 2,000,000 us, not by this measured length; idle windows are a plain timer, exports end at 945 to 1052 ms and then the timer');
console.log('\n== D. Unreported frames per window type (counts, validity record only)');
const gaps = []; for (let i = 1; i < F.length; i++) if (F[i][0] !== F[i - 1][0] + 1) gaps.push({ next: F[i][1], skipped: F[i][0] - F[i - 1][0] - 1 });
const cnt = (cond) => win.filter((w) => w.cond === cond).reduce((a, w) => a + gaps.filter((g) => g.next >= w.t0 - 20000 && g.next <= w.t0 + 2000000).reduce((x, g) => x + g.skipped, 0), 0);
console.log(`export windows: ${cnt('E')} unreported frames over ${win.filter((w) => w.cond === 'E').length} windows; idle windows: ${cnt('I')} over ${win.filter((w) => w.cond === 'I').length}; gaps outside any window: ${gaps.filter((g) => !inWin(g.next)).reduce((a, g) => a + g.skipped, 0)} frames`);
