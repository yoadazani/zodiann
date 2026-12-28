const fs=require('fs');
const dir=process.env.TEMP;
const files=['xls009_log.txt','xls009_run2.txt','xls009_run3.txt','xls009_diag.txt','xls009_diag2.txt','xls009_final.txt'];
const seen=new Set(), rows=[];
for(const f of files){ if(!fs.existsSync(dir+'/'+f)) continue;
 for(const line of fs.readFileSync(dir+'/'+f,'utf8').split(/\r?\n/)){
  const m=line.match(/^(\d\d-\d\d \d\d:\d\d:\d\d\.\d+)\s+(\d+)\s+\d+ I flutter : XLS009 frames (?:(export|spin|bytes) )?(\d+) (export|baseline) window (\d+) ms (\{.*\})/);
  if(!m||seen.has(line)) continue; seen.add(line);
  const j=JSON.parse(m[7]);
  rows.push({ts:m[1],pid:m[2],variant:m[3]||'export(old name)',pair:+m[4],kind:m[5],len:+m[6],
   fc:j.frame_count,bp99:j['99th_percentile_frame_build_time_millis'],bw:j.worst_frame_build_time_millis,
   rp99:j['99th_percentile_frame_rasterizer_time_millis'],rw:j.worst_frame_rasterizer_time_millis,
   wi:j.worst_interval_ms,n:j.intervals_over_33_4ms});
 }}
rows.sort((a,b)=>a.ts<b.ts?-1:1);
const pids=[...new Set(rows.map(r=>r.pid))]; const launch=p=>'L'+(pids.indexOf(p)+1);
// pair export+baseline: consecutive lines with same pid, variant, pair
const pairs=[]; for(let i=0;i<rows.length;i++){ const a=rows[i]; if(a.kind!=='export') continue; const b=rows.find(r=>r.pid===a.pid&&r.variant===a.variant&&r.pair===a.pair&&r.kind==='baseline'); pairs.push({a,b,L:launch(a.pid)}); }
fs.writeFileSync(process.env.SP+'/pairs.json',JSON.stringify({pids,pairs}));
const f1=x=>x.toFixed(1).padStart(5);
console.log('launches by pid order:',pids.length);
console.log('L  variant pair | kind   frames  UIp99 UIworst  Rp99 Rworst  worstGap n>33.4 | passes: UIp99<=16 UIw<=32 Rp99<=16 Rw<=32 gap<=33.4');
for(const {a,b,L} of pairs){ for(const r of [a,b]){ if(!r) continue;
 const ok=(c)=>c?'Y':'-';
 console.log(L,r.variant.padEnd(16),String(r.pair).padStart(2),'|',r.kind.padEnd(8),String(r.fc).padStart(4),f1(r.bp99),f1(r.bw),f1(r.rp99),f1(r.rw),f1(r.wi),String(r.n).padStart(3),'|',ok(r.bp99<=16),ok(r.bw<=32),ok(r.rp99<=16),ok(r.rw<=32),ok(r.wi<=33.4)); }}
