const {pids,pairs}=JSON.parse(require('fs').readFileSync(process.env.SP+'/pairs.json','utf8'));
const sel=(v,Ls)=>pairs.filter(p=>p.a.variant.startsWith(v)&&p.b&&Ls.includes(p.L));
const med=a=>{const s=[...a].sort((x,y)=>x-y);const m=s.length>>1;return s.length%2?s[m]:(s[m-1]+s[m])/2};
const cnt=(rs,f)=>rs.filter(f).length;
function report(name,P){
 const E=P.map(p=>p.a),B=P.map(p=>p.b),N=P.length;
 console.log(`\n## ${name}: ${N} export windows, ${N} paired idle windows`);
 const conds=[['UI p99<=16',r=>r.bp99<=16],['UI worst<=32',r=>r.bw<=32],['Raster p99<=16',r=>r.rp99<=16],['Raster worst<=32',r=>r.rw<=32],['worst gap<=33.4',r=>r.wi<=33.4],['no interval>33.4 (n==0)',r=>r.n===0],['no gap >= 25 ms (no dropped frame)',r=>r.wi<25]];
 console.log('condition'.padEnd(38),'export pass','idle pass');
 for(const [c,f] of conds) console.log(c.padEnd(38),String(cnt(E,f)).padStart(6)+'/'+N,String(cnt(B,f)).padStart(8)+'/'+N);
 const a=P.filter(({a:e})=>e.bp99<=16&&e.bw<=32&&e.rp99<=16&&e.rw<=32).length;
 const b=P.filter(({a:e,b:i})=>e.wi<=Math.max(33.4,i.wi)&&e.n<=i.n).length;
 const both=P.filter(({a:e,b:i})=>(e.bp99<=16&&e.bw<=32&&e.rp99<=16&&e.rw<=32)&&(e.wi<=Math.max(33.4,i.wi)&&e.n<=i.n)).length;
 console.log(`ORIGINAL D5 per pair: (a) durations ${a}/${N}; (b) gap rule ${b}/${N}; both ${both}/${N}`);
 const idleA=B.filter(i=>i.bp99<=16&&i.bw<=32&&i.rp99<=16&&i.rw<=32).length;
 console.log(`idle windows that pass D5(a) on their own: ${idleA}/${N}`);
 const cmp=(k)=>{let w=0,t=0,l=0;for(const p of P){const d=p.a[k]-p.b[k];if(d>0)w++;else if(d<0)l++;else t++;}return `export>idle in ${w}, equal ${t}, export<idle in ${l}`};
 for(const [k,l] of [['bp99','UI p99'],['bw','UI worst'],['rp99','Raster p99'],['rw','Raster worst'],['wi','worst gap'],['n','gaps>33.4']]) console.log(`pairs ${l.padEnd(11)}: ${cmp(k)}; median export ${med(E.map(r=>r[k])).toFixed(1)} vs idle ${med(B.map(r=>r[k])).toFixed(1)}; max export ${Math.max(...E.map(r=>r[k])).toFixed(1)} vs idle ${Math.max(...B.map(r=>r[k])).toFixed(1)}`);
 console.log('sum of gaps>33.4: export',E.reduce((s,r)=>s+r.n,0),'idle',B.reduce((s,r)=>s+r.n,0));
}
report('REAL EXPORT, all valid launches (L2..L6)',sel('export',['L2','L3','L4','L5','L6']));
report('REAL EXPORT, after the window-start fix only (L6)',sel('export',['L6']));
report('REAL EXPORT, before the window-start fix (L2..L5)',sel('export',['L2','L3','L4','L5']));
report('CPU spin (L4)',sel('spin',['L4']));
report('Export without file write (L5)',sel('bytes',['L5']));
