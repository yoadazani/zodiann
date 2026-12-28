// ZOD-XLS-009 pilot 2: self-test of pilot2_check.js on a synthetic log made with the real Dart encoder
// (scripts/gen_synth.dart). The clean log must pass; every corruption must fail.
// Usage: node selftest.js <synthetic clean log> <work dir>
const fs = require('fs'), cp = require('child_process'), path = require('path');
const [clean, work] = process.argv.slice(2);
fs.mkdirSync(work, { recursive: true });
const L = fs.readFileSync(clean, 'utf8').split('\n');
const fi = L.findIndex((l) => l.includes('XLS009S frames 10 '));
const ei = L.findIndex((l) => l.includes('XLS009S end'));
const cases = {
  clean: L,
  cut_line: L.map((l, i) => (i === fi ? l.slice(0, l.length - 40) : l)),
  dropped_line: L.filter((l, i) => i !== fi),
  duplicated_line: [...L.slice(0, fi), L[fi], ...L.slice(fi)],
  wrong_end_total: L.map((l, i) => (i === ei ? l.replace(/frames=\d+/, 'frames=12199') : l)),
  changed_digit: L.map((l, i) => (i === fi ? l.replace(/(\d)(,\d+;)/, (m, d, r) => ((+d + 1) % 10) + r) : l)),
  wrong_record_count: L.map((l) => (l.includes('XLS009S ftimes 3 ') ? l.replace(/ \d+ (\d+,)/, ' 30 $1') : l)),
  line_over_guard: L.map((l, i) => (i === fi ? l + ' '.repeat(200) : l)),
  end_line_missing: L.filter((l, i) => i !== ei),
};
const checker = path.join(__dirname, 'pilot2_check.js');
const rows = [];
for (const [name, lines] of Object.entries(cases)) {
  const f = path.join(work, `synth_${name}.txt`); fs.writeFileSync(f, lines.join('\n'));
  const r = cp.spawnSync('node', [checker, f, path.join(work, 'out_' + name)], { encoding: 'utf8' });
  const ok = name === 'clean' ? r.status === 0 : r.status === 1;
  rows.push(`${ok ? 'OK ' : 'BAD'} ${name.padEnd(20)} checker exit ${r.status} (${name === 'clean' ? 'expected 0' : 'expected 1: must fail'})`);
}
console.log(rows.join('\n'));
process.exit(rows.some((x) => x.startsWith('BAD')) ? 1 : 0);
