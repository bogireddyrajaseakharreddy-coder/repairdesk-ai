// JavaScript copy of the Apex algorithm, used to measure accuracy offline.
const fs=require('fs'),path=require('path');
const LEVEL={Routine:0,Urgent:1,Emergency:2};
const STOP=new Set('a an the and or of to in on at is are was it its i my me we our you have has had be been this that with for from as so'.split(' '));
const load=f=>fs.readFileSync(path.join(__dirname,'../data',f),'utf8').trim().split('\n').map(l=>{const[type,urgency,text]=l.split('|');return{type,urgency,text}});
const clean=t=>(t||'').toLowerCase().replace(/['’]/g,'').replace(/[^a-z0-9]+/g,' ').trim();
function tokens(t){const w=clean(t).split(' ').filter(x=>x.length>1&&!STOP.has(x)).map(x=>x.length>3&&x.endsWith('s')&&!x.endsWith('ss')?x.slice(0,-1):x);
 const o=[...w];for(let i=1;i<w.length;i++)o.push(w[i-1]+'_'+w[i]);return o}
function train(rows,key){const m={docs:0,labels:{},vocab:{}};for(const r of rows){m.docs++;const L=m.labels[r[key]]??={docs:0,total:0,counts:{}};L.docs++;
 for(const t of tokens(r.text)){L.total++;L.counts[t]=(L.counts[t]||0)+1;m.vocab[t]=1}}return m}
const ALPHA=0.3;
function predict(m,text){const V=Object.keys(m.vocab).length,ts=tokens(text).filter(t=>m.vocab[t]),s={};
 for(const[l,L]of Object.entries(m.labels)){s[l]=Math.log(L.docs/m.docs);for(const t of ts)s[l]+=Math.log(((L.counts[t]||0)+ALPHA)/(L.total+ALPHA*V))}
 const mx=Math.max(...Object.values(s));let z=0,best,bv=-1;for(const l in s){s[l]=Math.exp(s[l]-mx);z+=s[l]}
 for(const l in s)if(s[l]>bv){bv=s[l];best=l}return{label:best,confidence:ts.length?bv/z:0}}
const rules=JSON.parse(fs.readFileSync(path.join(__dirname,'../data/rules.json')));
function triage(tm,um,text){const c=clean(text),t=predict(tm,text),u=predict(um,text);let type=t.confidence?t.label:null,conf=t.confidence,urg=u.confidence?u.label:'Urgent';const why=[];
 if(urg==='Emergency'&&u.confidence<0.5)urg='Urgent';
 let forced=false;for(const r of rules){if(!new RegExp(r.pattern).test(c)||(r.also&&!new RegExp(r.also).test(c)))continue;why.push(r.reason);
  if(LEVEL[r.urgency]>LEVEL[urg])urg=r.urgency;if(r.type&&!forced){type=r.type;conf=1;forced=true}}
 return{type,confidence:conf,urgency:urg,why}}
function score(rows,run){let ty=0,ur=0,em=0,emHit=0,falseEm=0,auto=0,autoOk=0;const miss=[];for(const r of rows){const p=run(r);const a=p.type===r.type,b=p.urgency===r.urgency;ty+=a;ur+=b;
 if(r.urgency==='Emergency'){em++;emHit+=p.urgency==='Emergency'}else falseEm+=p.urgency==='Emergency';
 if(p.confidence>=THRESH){auto++;autoOk+=a}if(!a||!b)miss.push(`${r.type}/${r.urgency} -> ${p.type}/${p.urgency} ${p.confidence.toFixed(2)} | ${r.text}`)}
 return{n:rows.length,type:ty,urgency:ur,emergencies:`${emHit}/${em}`,falseEm,auto,autoOk,miss}}
const THRESH=0.8;
module.exports={load,train,predict,triage,score,tokens};
if(require.main===module){const tr=load('train.txt');
 const cv=score(tr,r=>{const rest=tr.filter(x=>x!==r);return triage(train(rest,'type'),train(rest,'urgency'),r.text)});
 const {miss,...c}=cv;console.log('Leave-one-out on training data',c);
 const tm=train(tr,'type'),um=train(tr,'urgency');
 for(const f of process.argv.slice(2).length?process.argv.slice(2):['test.txt']){const s=score(load(f),r=>triage(tm,um,r.text));const{miss:m,...x}=s;console.log(f,x);console.log(m.join('\n'))}}
