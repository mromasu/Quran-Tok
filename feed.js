// "For you" and memorization: what is remembered, how it fades, and what comes next. Knows nothing about the page, so it can be tested alone.
// P: passages {i,surah,level,cont,score[16],pre[],vs['s:v'],sec[]}. m: what is kept on this device.
{const MIN=6e4,DAY=864e5,clamp=(x,a,b)=>Math.min(b,Math.max(a,x));
const fresh=()=>({v:2,start:1,gain:0,pick:[],taste:Array(16).fill(0),len:70,mem:{},learn:[],love:[],heard:{},log:[]});
// ---- memory ----
// Each verse: [times recalled in a row, ease, wait in days, last check in minutes]. The waits follow SM-2 (P. Wozniak, 1987): 1 day, 6 days, then the last wait times the ease.
// Strength falls from 1 to 0.9 over the wait (then the check is due) and the verse stops counting as known below 0.8, about twice the wait.
const age=(e,now)=>(now-e[3]*MIN)/DAY,strength=(m,k,now)=>{const e=m.mem[k];return e&&e[2]?.9**(Math.max(0,age(e,now))/e[2]):0};
const active=(m,k,now)=>strength(m,k,now)>=.8,due=(m,k,now)=>{const e=m.mem[k];return!!e&&e[2]>0&&age(e,now)>=e[2]};
// g: 0 forgot, 1 hard, 2 knew it. A check long before its time does not lengthen the wait.
function grade(m,k,g,now){const e=m.mem[k]||[0,2.5,0,0],q=[2,3,5][g];if(!g){if(m.mem[k])m.mem[k]=[0,e[1],0,Math.round(now/MIN)];return}
 if(e[2]&&age(e,now)<e[2]*.5)return;const n=e[0]+1,ease=Math.max(1.3,e[1]+.1-(5-q)*(.08+(5-q)*.02)),w=n==1?1:n==2?6:Math.round(e[2]*e[1]);m.mem[k]=[n,+ease.toFixed(2),Math.min(w,365),Math.round(now/MIN)]}
// A surah known already: its first checks are spread over the next two weeks.
function known(m,ks,on,now){ks.forEach((k,j)=>{if(on){if(!active(m,k,now))m.mem[k]=[2,2.5,2+j*7%13,Math.round(now/MIN)]}else delete m.mem[k]})}
const part=(m,p,now)=>p.vs.filter(k=>active(m,k,now)).length/p.vs.length,done=(m,p,now)=>p.vs.every(k=>active(m,k,now));
// The next few verses to learn in a passage: up to five, or about 45 seconds.
const chunk=(m,p,now)=>{const o=[];let t=0;p.vs.forEach((k,j)=>{if(active(m,k,now)||o.length>4||o.length&&t+p.sec[j]>45)return;t+=p.sec[j];o.push(k)});return o};
// ---- taste ----
const level=m=>clamp(m.start+m.gain/60,1,4),like=(m,k)=>clamp((m.pick.includes(k)?.6:0)+m.taste[k],-.6,1.6),len=p=>p.sec.reduce((a,b)=>a+b,0);
const learn=(m,p,by)=>p.score.forEach((s,k)=>{if(s>=.3)m.taste[k]=clamp(m.taste[k]+by*s,-.6,1)});
function heard(m,p,how,now){const L=len(p),big=L>m.len*.8;if(how=='end'){learn(m,p,.05);if(!m.heard[p.i])m.gain++;m.len=clamp(m.len*(big?1.06:1.01),40,420)}
 else if(how=='skip'){learn(m,p,-.08);m.gain-=.4;m.len=clamp(m.len*(big?.9:.98),40,420)}
 m.heard[p.i]=Math.floor(now/DAY)*(how=='skip'?-1:1);m.gain=clamp(m.gain,(1-m.start)*60,(4-m.start)*60)}
const flip=(a,x,on)=>{const i=a.indexOf(x);if(on&&i<0)a.push(x);if(!on&&i>=0)a.splice(i,1);return on!=(i>=0)};
const love=(m,p,on)=>{if(flip(m.love,p.i,on))learn(m,p,on?.25:-.25)},study=(m,p,on)=>{if(flip(m.learn,p.i,on))learn(m,p,on?.1:-.1)};
// The interest a passage is shown under. "Allah" fits almost everything, so a narrower one goes first.
const topic=(m,p,ks)=>{let b=0,v=0;for(const k of ks??p.score.keys()){const s=p.score[k]*(ks?1:.6+Math.max(0,like(m,k))-(k?0:.25));if(s>v){v=s;b=k}}return b};
// ---- what comes next ----
// q: the passages already in the list, the last one newest. Returns {kind,i,play,ask,why,k}: verses to play, then verses to recall.
function next(P,m,q,now=Date.now(),rnd=Math.random){const recent=new Set(q.slice(-30)),last=m.log.at(-1),roll=rnd(),say=(kind,i,play,ask,why,ks)=>({kind,i,play,ask,why,k:topic(m,P[i],ks)});
 // 1. Keep what is known: verses whose check is due, a few at a time from one passage. The more there are, the more often they come.
 const D=[];let all=0;for(const p of P){const v=p.vs.filter(k=>due(m,k,now));if(v.length){all+=v.length;if(!q.slice(-2).includes(p.i))D.push([p,v,Math.max(...v.map(k=>age(m.mem[k],now)/m.mem[k][2]))])}}
 if(D.length&&roll<(last=='check'?.35:clamp(.4+all*.03,0,.9))){const[p,v]=D.sort((a,b)=>b[2]-a[2])[0];return say('check',p.i,[],v.slice(0,5),'check')}
 // 2. Learn: passages the listener is learning, some verses at a time. With 20 checks waiting nothing new is added, only forgotten verses.
 const S=m.learn.filter(i=>!q.slice(-2).includes(i)).map(i=>[P[i],chunk(m,P[i],now).filter(k=>all<20||m.mem[k])]).filter(x=>x[1].length);
 if(S.length&&last!='learn'&&rnd()<.6){const[p,v]=S[Math.floor(rnd()*S.length)];return say('learn',p.i,v,v,'learn')}
 // 3. Listen. A story goes on to its end unless it was skipped.
 const from=P[q.findLast((_,j)=>j==q.length-1)],on=from&&P[from.i+1];if(on?.cont&&!recent.has(on.i)&&!(m.heard[from.i]<0)&&last!='check')return say('listen',on.i,on.vs,[],'more');
 const back=i=>{while(P[i].cont&&!m.heard[i-1]&&!recent.has(i-1))i--;return i},soon=q.slice(-3).map(i=>P[i]),today=Math.floor(now/DAY);
 const L=level(m),mine=[],far=[];for(let k=0;k<16;k++)like(m,k)>=.35?mine.push(k):k&&like(m,k)>-.3&&far.push(k);
 // The graph: a passage is readier when the earlier passages it builds on are known by heart (1) or at least heard (a half). It is never closed.
 const ready=p=>p.pre.length?p.pre.reduce((s,a)=>s+(done(m,P[a],now)?1:m.heard[a]>0?.5:0),0)/p.pre.length:.5;
 const base=p=>{const h=m.heard[p.i];if(recent.has(p.i)||h&&today-Math.abs(h)<30||p.level>Math.floor(L)+1)return 0;
  const l=len(p);return(Math.exp(-(((p.level-L)/.55)**2))+(p.level<L?.03:0))*(l>m.len?Math.exp(-((Math.log(l/m.len)/.8)**2)):1)*(soon.some(x=>x.surah==p.surah)?.35:1)*(h?.4:1)*(.5+rnd())};
 const best=w=>{const c=P.map(p=>{let b=base(p);if(b)b*=w(p);return[p,b]}).filter(x=>x[1]>0).sort((a,b)=>b[1]-a[1]).slice(0,40).map(([p,b])=>[p.i,b*(.35+ready(p))]).sort((a,b)=>b[1]-a[1]).slice(0,14);let t=c.reduce((s,x)=>s+x[1],0)*rnd();for(const x of c)if((t-=x[1])<=0)return x[0];return c.at(-1)?.[0]};
 const fit=(p,ks)=>Math.max(0,...ks.map(k=>p.score[k]));
 // One in six leaves the comfort zone: a topic they have not taken up, best where it meets one they like.
 if(mine.length&&far.length&&rnd()<1/6){const i=best(p=>{const n=fit(p,far);return n<.5?0:n*n*(.25+fit(p,mine))});if(i!=null)return say('listen',back(i),P[back(i)].vs,[],'new',far)}
 const tired=soon.length==3?mine.filter(k=>soon.every(x=>x.score[k]>=.5)):[];
 const i=best(p=>{let s=0,bad=0;for(let k=0;k<16;k++){s=Math.max(s,p.score[k]*like(m,k)*(k?1:.6)*(tired.includes(k)&&mine.length>1?.4:1));if(k)bad=Math.min(bad,p.score[k]*like(m,k))}return(mine.length?.06+s*s:1)*(1+bad)});
 const j=i!=null?back(i):P.filter(p=>!recent.has(p.i)).sort((a,b)=>Math.abs(m.heard[a.i]||0)-Math.abs(m.heard[b.i]||0))[0].i;
 return say('listen',j,P[j].vs,[],'topic',mine.length&&fit(P[j],mine)>=.3?mine:undefined)}
const api={fresh,strength,active,due,grade,known,part,done,chunk,level,like,heard,love,study,topic,next,len,DAY};
if(typeof module!='undefined')module.exports=api;else globalThis.FEED=api}
