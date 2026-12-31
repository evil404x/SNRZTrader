/// ئامرازەکانی کێشان لەسەر چارت (بۆ هەر جووتە دراوێک جیا پاشەکەوت دەکرێن)
enum ChartDrawing {
    static let js = #"""
const TOOLS={path:['',99],measure:['',2],ellipse:['',2],ray:['',1],short:['',2],text:['',1],trend:['',2],prange:['',2],hline:['',1],rect:['',2],curve:['',2],long:['',2],highlight:['',99],rrect:['',2],arrow:['',2],ext:['',2],vline:['',1],channel:['',2],fib:['',2],brush:['',99]};
let color=localStorage.getItem('dc')||'#2962ff',lw=2,dash=0,op=.18,magnet=false,lockAll=false,hidden=false,past=[],future=[];
const DEF={zb:'#5b74b8',zs:'#808287',up:'#5b74b8',dn:'#464646',bg:'#dbdbdb'};
let theme={...DEF,...JSON.parse(localStorage.getItem('theme2')||'{}')};
let tool=null,cur=null,sel=-1,shapes=[],ruler=null,sym='',drag=null,html='',svg,bar,acts;
function applyTheme(){localStorage.setItem('theme2',JSON.stringify(theme));
  s.applyOptions({upColor:theme.up,downColor:theme.dn,wickUpColor:theme.up,wickDownColor:theme.dn});
  chart.applyOptions({layout:{background:{color:theme.bg}},grid:{vertLines:{color:'#ffffff80',style:1},horzLines:{color:'#ffffff80',style:1}}});
  zones.forEach(([e,o])=>{const k=o.buy?theme.zb:theme.zs;e.style.background=k+'40'})}
const el=(tag,css,par)=>{const e=document.createElement(tag);e.style.cssText=css;(par||document.body).appendChild(e);return e};
const btn=(label,par,fn)=>{const b=el('button','flex:none;border:0;border-radius:8px;padding:8px 10px;background:#1b2234;color:#fff;font:600 12px -apple-system',par);b.textContent=label;b.onclick=()=>fn(b);return b};
const save=()=>{const k='draw|'+sym,v=JSON.stringify(shapes),o=localStorage.getItem(k)||'[]';if(o!==v){past.push(o);future=[];if(past.length>50)past.shift();localStorage.setItem(k,v)}};
const put=v=>{shapes=JSON.parse(v);sel=-1;localStorage.setItem('draw|'+sym,v)};
const undo=()=>{if(past.length){future.push(JSON.stringify(shapes));put(past.pop())}};
const redo=()=>{if(future.length){past.push(JSON.stringify(shapes));put(future.pop())}};
function snap(x,y){const q=point(x,y);if(!magnet)return q;const b=bars[Math.round((x-x0())/gap())];if(!b)return q;
  const p=[b.open,b.high,b.low,b.close].reduce((m,v)=>Math.abs(s.priceToCoordinate(v)-y)<Math.abs(s.priceToCoordinate(m)-y)?v:m);
  return Math.abs(s.priceToCoordinate(p)-y)<25?{t:b.time,p}:q}
const x0=()=>chart.timeScale().logicalToCoordinate(0), gap=()=>chart.timeScale().logicalToCoordinate(1)-x0();
function toTime(L){const n=times.length-1,i=Math.floor(L);if(i<0)return times[0]+L*step;if(i>=n)return times[n]+(L-n)*step;return times[i]+(L-i)*(times[i+1]-times[i])}
function toIdx(t){const n=times.length-1;if(t<=times[0])return (t-times[0])/step;if(t>=times[n])return n+(t-times[n])/step;let a=0,b=n;while(b-a>1){const h=(a+b)>>1;times[h]<=t?a=h:b=h}return a+(t-times[a])/(times[b]-times[a])}
const X=q=>x0()+toIdx(q.t)*gap(), Y=q=>s.priceToCoordinate(q.p);
const point=(x,y)=>({t:toTime((x-x0())/gap()),p:s.coordinateToPrice(y)});
const fmt=v=>v.toFixed(Math.abs(v)<20?5:2);
function pick(k){tool=k;cur=null;ruler=null;sel=-1;svg.style.pointerEvents=k?'all':'none';[...bar.children].forEach(b=>b.style.background=b.dataset.k===k?'#2f55e0':'')}
function finish(){if(cur){Object.assign(cur,{c:color,w:lw,d:dash,o:op});if(cur.k==='channel'&&cur.pts.length===2){const a=cur.pts[0];cur.pts.push(point(X(a),Y(a)-50))}if((cur.k==='curve'||cur.k==='rrect')&&cur.pts.length===2){const a=cur.pts[0],b=cur.pts[1];cur.pts.push(cur.k==='curve'?point((X(a)+X(b))/2,(Y(a)+Y(b))/2-60):point(X(b),Y(b)+50))}if(cur.k==='measure')ruler=cur;else if(TOOLS[cur.k][1]!==99||cur.pts.length>1){shapes.push(cur);save()}}const r=ruler;pick(null);ruler=r}
function create(k,x,y){
  const a=snap(x,y),o={k,pts:[a],c:color,w:lw,d:dash,o:op};
  if(k==='long'||k==='short'){const d=k==='long'?-1:1;o.pts=[a,point(x+110,y+d*70),point(x,y-d*35)]}
  return o}
function ask(done){const box=el('div','position:absolute;z-index:6;top:30%;left:10%;right:10%;display:flex;gap:6px'),i=el('input','flex:1;min-width:0;font-size:16px;padding:8px;border-radius:8px;border:0',box);btn('OK',box,()=>{box.remove();done(i.value.trim())});i.focus()}
const CSS=`.tv{position:absolute;box-sizing:border-box;color:#dbdbdb;font:15px -apple-system,sans-serif;-webkit-user-select:none}
.tv button{border:0;background:transparent;color:inherit;font:inherit;padding:0;display:flex;align-items:center;justify-content:center;flex:none;-webkit-tap-highlight-color:transparent}
.pnl{background:#1f1f1f;border-radius:10px;box-shadow:0 2px 10px #0006;z-index:6}
.tb{left:0;top:96px;width:38px;bottom:116px;display:flex;flex-direction:column;align-items:center;overflow-y:auto;border-radius:0 9px 9px 0;scrollbar-width:none;touch-action:pan-y}
.tb button{width:36px;height:34px;border-radius:7px;color:#c9c9c9}
.fl{left:30px;right:22px;top:44px;height:40px;display:flex;align-items:center;justify-content:space-around}
.fl button{min-width:28px;height:34px;border-radius:7px;flex-direction:column}
.sw{display:block;width:20px;height:3px;border-radius:2px;margin-top:-1px}
.cp{right:10px;top:90px;width:262px;padding:12px;display:none}
.grid{display:grid;grid-template-columns:repeat(10,1fr);gap:5px}
.tv .grid button{height:20px;border-radius:3px}
.tv .grid button.on{outline:2px solid #ddd;outline-offset:1px}
.sheet{inset:0;z-index:9;background:#000;padding:18px 18px 74px;overflow:auto;display:none}
.sheet h2{font-size:22px;margin:0 0 20px;display:flex;justify-content:space-between;align-items:center}
.tabs{display:flex;gap:22px;border-bottom:4px solid #444;margin-bottom:16px}
.tv .tabs button{font-weight:600;padding-bottom:10px;margin-bottom:-4px;border-bottom:4px solid transparent}
.tv .tabs button.on{border-color:#fff}
.row{display:flex;align-items:center;gap:12px;margin:14px 0}.row span{width:128px}
.row input,.row select{background:#000;color:#ddd;border:1px solid #444;border-radius:8px;font-size:16px;padding:9px;min-width:0;flex:1}
.row input[type=checkbox]{flex:none;width:22px;height:22px;accent-color:#eee}
.row input[type=color]{flex:none;width:44px;height:40px;padding:4px}
.acts{position:absolute;right:18px;bottom:16px;display:flex;gap:12px}
.tv .acts button{border:1px solid #eee;border-radius:9px;padding:9px 22px;font-weight:600}
.tv .acts button.ok{background:#f2f2f2;color:#000}
.foot{left:0;right:0;bottom:0;height:56px;background:#1a1a1a;z-index:5;display:flex;align-items:center;justify-content:space-between;padding:0 18px}
.pill{display:flex;align-items:center;gap:6px;height:44px;padding:0 6px;border-radius:22px;background:linear-gradient(#333,#2a2a2a);border:1px solid #484848}
.tv .pill button{min-width:40px;height:34px;border-radius:17px}
.round{z-index:6;width:42px;height:42px;border-radius:21px;background:#a6a6a6cc!important;color:#fff!important;border:1px solid #bbb!important;bottom:68px;left:6px;display:flex}`;
const svgI=(d,n=25)=>'<svg width="'+n+'" height="'+n+'" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.15" stroke-linecap="round" stroke-linejoin="round">'+d+'</svg>';
const dot=(x,y)=>'<circle cx="'+x+'" cy="'+y+'" r="1.8"/>';
const IC={prange:'<path d="M3 4h18M3 20h18M12 20V7m-4 4l4-4 4 4"/>',curve:'<path d="M4 20Q5 5 20 4"/>'+dot(4,20)+dot(20,4),highlight:'<path d="M5 15l9-11 6 6-11 9H5zM3 22h10"/>',rrect:'<path d="M2 14L14 2l8 8-12 12z"/>'+dot(2,14)+dot(14,2)+dot(22,10)+dot(10,22),trend:'<path d="M5 19L19 5"/>'+dot(4,20)+dot(20,4),ray:'<path d="M6 12H22"/>'+dot(4,12),ext:'<path d="M2 22L22 2"/>'+dot(9,15)+dot(15,9),hline:'<path d="M2 12h8M14 12h8"/>'+dot(12,12),vline:'<path d="M12 2v8M12 14v8"/>'+dot(12,12),channel:'<path d="M3 16L16 3M8 21L21 8"/>',fib:'<path d="M3 5h18M3 10h18M3 14h18M3 19h18"/>',rect:'<path d="M5 5h14v14H5z"/>'+dot(5,5)+dot(19,5)+dot(5,19)+dot(19,19),ellipse:'<circle cx="12" cy="12" r="9"/>'+dot(21,12),brush:'<path d="M4 20l3-7L17 3l4 4-10 10z"/>',path:'<path d="M2 18l6-8 7 6 7-11M16 5h6v6"/>',arrow:'<path d="M4 20L20 4M11 4h9v9"/>',text:'<path d="M5 6V4h14v2M12 4v16M9 20h6"/>',measure:'<path d="M3 16L16 3l5 5L8 21zM7 12l2 2M11 8l2 2"/>',long:'<path d="M3 5h18M6 14h15M3 20h18"/>'+dot(3,5)+dot(3,20)+'<text x="9" y="12" font-size="8" fill="currentColor">L</text>',short:'<path d="M3 5h18M6 14h15M3 20h18"/>'+dot(3,5)+dot(3,20)+'<text x="9" y="12" font-size="8" fill="currentColor">S</text>',
magnet:'<path d="M5 21V10a7 7 0 0114 0v11h-4V10a3 3 0 00-6 0v11z"/>',eye:'<path d="M2 12q10-13 20 0q-10 13-20 0z"/><circle cx="12" cy="12" r="3"/>',lock:'<path d="M6 11h12v10H6zM9 11V7a3 3 0 016 0v4"/>',trash:'<path d="M4 6h16M9 6V3h6v3M6 6l1 15h10l1-15"/>',pen:'<path d="M4 20l1-5L16 4l4 4L9 19z"/>',fill:'<path d="M4 12l8-8 7 7-8 8zM4 12h15M20 15q4 6 0 6t0-6"/>',undo:'<path d="M9 5L4 10l5 5M4 10h10a6 6 0 016 6v3"/>'};
const mix=(h,w,t)=>'#'+[1,3,5].map(i=>Math.round(parseInt(h.slice(i,i+2),16)*(1-t)+w*t).toString(16).padStart(2,'0')).join('');
const BASE=['#f23645','#ff9800','#ffeb3b','#4caf50','#089981','#00bcd4','#2962ff','#673ab7','#9c27b0','#e91e63'];
const PAL=['#ffffff','#dbdbdb','#b8b8b8','#9c9c9c','#808080','#636363','#464646','#2e2e2e','#141414','#000000',...BASE,...[[255,.72],[255,.5],[255,.25],[0,.25],[0,.45]].flatMap(([w,t])=>BASE.map(c=>mix(c,w,t)))];
function toast(t){let e=document.getElementById('tst');if(!e){e=el('div','position:absolute;z-index:8;left:50px;right:14px;top:92px;background:#1f1f1f;color:#eee;border-radius:12px;padding:12px;font:13px -apple-system;direction:rtl;white-space:pre-line');e.id='tst';e.onclick=()=>e.style.display='none'}e.textContent=t;e.style.display='block';clearTimeout(e.h);e.h=setTimeout(()=>e.style.display='none',7000)}
function why(o){const n=o.name,r=[];
  if(n.includes('تەچ زۆرە'))r.push('زۆنەکە زیاتر لە ڕێژەی ڕێگەپێدراو تەچ کراوە.');
  if(n.includes('کۆنفێرم نەبوو'))r.push('نرخ گەیشتە زۆنەکە بەڵام M5 کۆنفێرمی نەدا.');
  if(n.includes('دژی ترێند'))r.push('ئاراستەی زۆنەکە پێچەوانەی ترێندە.');
  if(n.includes('waiting pullback'))r.push('چاوەڕێی گەڕانەوەی نرخە بۆ زۆنەکە.');
  return n+'\n'+(r.join('\n')||'هیچ هۆکاری ڕەتکردنەوە تۆمار نەکراوە، چاوەڕێی مەرجەکانی سیگنالە.')}
function compare(){const mine=shapes.filter(q=>q.k==='rect');if(!mine.length)return toast('سەرەتا بە Rectangle زۆنی خۆت بکێشە.');
  toast(mine.map((q,i)=>{const hi=Math.max(q.pts[0].p,q.pts[1].p),lo=Math.min(q.pts[0].p,q.pts[1].p);
    const m=data.zones.map(z=>({z,v:(Math.min(hi,z.top)-Math.max(lo,z.bot))/(Math.max(hi,z.top)-Math.min(lo,z.bot))})).sort((a,b)=>b.v-a.v)[0];
    if(!m||m.v<=0)return 'زۆنی '+(i+1)+': مەکینە لێرە زۆنی نییە.';
    return 'زۆنی '+(i+1)+': '+Math.round(m.v*100)+'% وەک '+m.z.name+'\nسەرەوە: تۆ '+fmt(hi)+' / مەکینە '+fmt(m.z.top)+'\nخوارەوە: تۆ '+fmt(lo)+' / مەکینە '+fmt(m.z.bot)}).join('\n\n'))}
function DInit(){
  chart.subscribeClick(e=>{if(!e.point||!data||tool)return;const p=s.coordinateToPrice(e.point.y),z=data.zones.find(z=>p<=z.top&&p>=z.bot);if(z)toast(why(z))});
  const NS='http://www.w3.org/2000/svg';svg=document.createElementNS(NS,'svg');
  svg.style.cssText='position:absolute;left:0;top:0;width:100%;height:calc(100% - 56px);z-index:3;pointer-events:none;touch-action:none';document.body.appendChild(svg);
  el('style','').textContent=CSS;
  const div=(cls,par)=>{const e=el('div','',par);e.className=cls;return e};
  const ib=(h,par,fn)=>{const b=el('button','',par);b.innerHTML=h[0]==='<'&&!h.startsWith('<svg')&&!h.startsWith('<span')?svgI(h):h;b.onclick=()=>fn&&fn(b);return b};
  const set=(k,v)=>{if(shapes[sel]){shapes[sel][k]=v;save()}};
  const wm=el('div','position:absolute;z-index:4;top:8px;left:10px;color:#111;font:15px -apple-system;pointer-events:none');wm.textContent='David FX';
  bar=div('tv pnl tb');
  const grip=el('div','color:#666;letter-spacing:2px;line-height:6px;padding:6px 0 4px;text-align:center',bar);grip.innerHTML='•••<br>•••';
  for(const k in TOOLS){const b=ib(IC[k],bar,()=>pick(tool===k?null:k));b.dataset.k=k;b.setAttribute('aria-label',k)}
  const fl=div('tv pnl fl'),cp=div('tv pnl cp');
  const colors=(key,def)=>{if(cp.style.display==='block'&&cp.dataset.k===key){cp.style.display='none';return}
    const o=shapes[sel];cp.dataset.k=key;cp.innerHTML='';cp.style.display='block';
    const g=div('grid',cp);PAL.forEach(v=>{const b=ib(' ',g,()=>{set(key,v);[...g.children].forEach(x=>x.className=x===b?'on':'')});b.style.background=v;if((o[key]||def)===v)b.className='on'});
    el('div','margin:14px 0 6px;color:#999;border-top:1px solid #444;padding-top:10px',cp).textContent='Opacity';
    const r=div('row',cp);r.style.margin=0;const i=el('input','flex:1;accent-color:#eee',r);i.type='range';i.min=0;i.max=100;i.value=Math.round((o.o??.3)*100);
    const pc=el('b','font-weight:500;width:44px;text-align:right',r);pc.textContent=i.value+'%';
    i.oninput=()=>{pc.textContent=i.value+'%';o.o=op=i.value/100};i.onchange=save};
  const sw=(icon,key,def)=>{const b=ib(svgI(icon,22)+'<span class="sw"></span>',fl,()=>colors(key,def));return [b.lastChild,key,def]};
  ib('<path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM17 14v6m-3-3h6"/>',fl,()=>{const o=JSON.parse(JSON.stringify(shapes[sel]));o.pts=o.pts.map(q=>point(X(q)+18,Y(q)+18));sel=shapes.push(o)-1;save()});
  const sws=[sw(IC.pen,'c','#2962ff'),sw(IC.fill,'f','#808287'),sw(IC.text,'tc','#464646')];
  const wb=ib('<span>1px</span>',fl,()=>set('w',(shapes[sel].w||1)%4+1));
  const ds=ib('<path d="M3 12h18"/>',fl,()=>{set('d',((shapes[sel].d||0)+1)%3);ds.firstChild.style.strokeDasharray=['none','6 4','2 3'][shapes[sel].d]});
  const lk=ib(IC.lock,fl,()=>set('lock',!shapes[sel].lock));
  ib(IC.trash,fl,()=>{shapes.splice(sel,1);sel=-1;save()});
  ib('<span style="letter-spacing:1px">ooo</span>',fl,()=>dialog(0));
  const sheet=div('tv sheet');let before;
  function dialog(tab){
    const o=shapes[sel];if(!o)return;if(sheet.style.display!=='block')before=JSON.stringify(o);
    cp.style.display='none';sheet.style.display='block';sheet.innerHTML='';
    const close=ok=>{if(!ok&&shapes[sel])shapes[sel]=JSON.parse(before);save();sheet.style.display='none'};
    const h=el('h2','',sheet);h.textContent=o.k==='rect'?'Rectangle':o.k[0].toUpperCase()+o.k.slice(1);ib('<path d="M5 5l14 14M19 5L5 19"/>',h,()=>close(false));
    const tabs=div('tabs',sheet);['Style','Text','Coordinates','Visibility'].forEach((n,i)=>{const b=ib(n,tabs,()=>dialog(i));if(i===tab)b.className='on'});
    const field=(label,type,val,fn)=>{const r=div('row',sheet);el('span','',r).textContent=label;const i=el('input','',r);i.type=type;type==='checkbox'?i.checked=val:i.value=val;i.onchange=()=>fn(type==='checkbox'?i.checked:i.value)};
    if(tab===0){field('Extend right','checkbox',o.ex,v=>o.ex=v);field('Border','color',o.c&&o.c[0]==='#'?o.c:'#000000',v=>o.c=v);field('Middle line','checkbox',o.mid,v=>o.mid=v);field('Background','color',o.f||'#808287',v=>o.f=v)}
    if(tab===1){field('Text','text',o.text||'',v=>o.text=v);field('Text color','color',o.tc||'#464646',v=>o.tc=v)}
    if(tab===2)o.pts.forEach((q,i)=>field('#'+(i+1)+' (price)','number',fmt(q.p),v=>{if(+v)q.p=+v}));
    if(tab===3)[['m','Minutes'],['h','Hours'],['d','Days']].forEach(([k,n])=>field(n,'checkbox',o.vis?.[k]!==false,v=>(o.vis=o.vis||{})[k]=v));
    const a=div('acts',sheet);ib('Cancel',a,()=>close(false));ib('Ok',a,()=>close(true)).className='ok'}
  const foot=div('tv foot'),P=()=>div('pill',foot),A=P(),B=P(),C=P(),D=P();
  const gold='<span style="width:32px;height:32px;border-radius:16px;background:#cf9b2e;display:flex;align-items:center;justify-content:center;color:#fff">'+svgI('<path d="M9 7h6l2 5H7zM4 13h6l2 5H2zM14 13h6l2 5H12z" fill="#fff"/>',20)+'</span>';
  const name=ib('<span></span>',A);name.innerHTML=gold+'<b style="margin:0 10px;font-size:16px"></b>';name.style.marginLeft='-4px';
  ib(IC.pen,B,()=>bar.style.display=bar.style.display==='none'?'flex':'none');
  ib('<span style="font-size:13px;font-weight:600">EMA</span>',B,toggleEMA);
  ib('•••',B,()=>panel.style.display=panel.style.display==='none'?'block':'none');
  ib('<path d="M15 5l-7 7 7 7"/>',C,()=>{pick(null);sel=-1;ruler=null});
  const cur_=ib(IC.rect,C);cur_.style.background='#4a4a4a';
  const tog=(icon,fn)=>ib(icon,D,b=>b.style.background=fn()?'#555':'transparent');
  tog(IC.magnet,()=>magnet=!magnet);tog(IC.eye,()=>{sel=-1;return hidden=!hidden});tog(IC.lock,()=>lockAll=!lockAll);
  const un=ib(IC.undo,document.body,undo);un.className='tv round';
  const ok=ib('<path d="M5 12l5 5 9-10"/>',document.body,finish);ok.className='tv round';ok.style.left='56px';
  const panel=div('tv pnl');panel.style.cssText='right:14px;bottom:64px;padding:8px 14px;display:none';
  for(const [k,l] of [['zb','زۆنی بای'],['zs','زۆنی سێڵ'],['up','کاندڵی بەرزبوونەوە'],['dn','کاندڵی دابەزین'],['bg','باکگراوند']]){
    const r=div('row',panel);r.style.cssText='direction:rtl;margin:6px 0';el('span','',r).textContent=l;const i=el('input','',r);i.type='color';i.value=theme[k];i.oninput=()=>{theme[k]=i.value;applyTheme()}}
  const cmp=ib('<span style="font-size:13px">بەراوردی زۆنی من</span>',panel,compare);cmp.style.padding='10px 0';
  let state='';
  acts={show:()=>{const o=sel>=0?shapes[sel]:null,mode=o||tool;
    const t=sym.replace('/','')+'  '+(step<3600?step/60+'m':step<86400?step/3600+'h':'D');
    const next=[!!o,mode?1:0,tool||o?.k,cur?.k,t,o?.w,o?.c,o?.f,o?.tc,o?.lock].join();if(next===state)return;state=next;
    fl.style.display=o?'flex':'none';if(!o)cp.style.display='none';
    A.style.display=B.style.display=mode?'none':'flex';C.style.display=D.style.display=mode?'flex':'none';
    if(mode)cur_.innerHTML=svgI(IC[tool||o.k]);
    if(o){wb.textContent=(o.w||1)+'px';lk.style.background=o.lock?'#555':'';sws.forEach(([e,k,d])=>e.style.background=o[k]&&o[k]!=='transparent'?o[k]:d)}
    ok.style.display=cur&&cur.k==='path'?'flex':'none';if(step)name.querySelector('b').textContent=t}};
  svg.addEventListener('pointerdown',e=>{
    if(!times.length)return;const x=e.clientX,y=e.clientY;svg.setPointerCapture(e.pointerId);
    if(tool){
      ruler=null;
      if(cur&&cur.k!=='path'){cur.pts[1]=snap(x,y);finish();return}
      if(cur){cur.pts.push(snap(x,y));return}
      const o=create(tool,x,y);if(tool==='rect'){o.f='#808287';o.o=.3;o.c='transparent'}
      if(tool==='text'){pick(null);ask(v=>{if(v){o.text=v;shapes.push(o);save()}});return}
      cur=o;if(tool==='brush'||tool==='highlight'){drag={brush:true};return}
      if(TOOLS[tool][1]===2){cur.pts.push(point(x,y));drag={make:true,x,y}}else if(tool!=='path')finish();
      return}
    const i=e.target.dataset.i,h=e.target.dataset.h;if(i===undefined)return;
    sel=+i;const o=shapes[sel];color=o.c||color;op=o.o??.3;lw=o.w||2;dash=o.d||0;
    if(o.lock||lockAll)return;
    drag={x,y,h:h===undefined?null:+h,from:o.pts.map(q=>[X(q),Y(q)])}});
  svg.addEventListener('pointermove',e=>{
    if(!drag)return;const x=e.clientX,y=e.clientY;
    if(drag.brush){if(cur)cur.pts.push(point(x,y));return}
    if(drag.make){if(cur)cur.pts[1]=snap(x,y);return}
    const o=shapes[sel];if(!o)return;const dx=x-drag.x,dy=y-drag.y,F=drag.from;
    if(o.k==='rect'&&drag.h!==null){const n=F.map(f=>[...f]),[hx,hy]=HD[drag.h];if(hx!==null)n[hx][0]=F[hx][0]+dx;if(hy!==null)n[hy][1]=F[hy][1]+dy;o.pts=n.map(f=>point(...f));return}
    o.pts=F.map((f,j)=>drag.h===j?snap(f[0]+dx,f[1]+dy):drag.h===null?point(f[0]+dx,f[1]+dy):point(f[0],f[1]));
    if(o.k==='long'||o.k==='short'){if(drag.h===0)o.pts[2].t=o.pts[0].t;if(drag.h===2)o.pts[0].t=o.pts[2].t}});
  svg.addEventListener('pointerup',e=>{
    if(drag&&drag.brush)finish();else if(drag&&drag.make){if(Math.hypot(e.clientX-drag.x,e.clientY-drag.y)>10)finish()}else if(drag)save();
    drag=null});
  c.addEventListener('pointerdown',()=>sel=-1);
}
// هەر دەسکێک: [کام خاڵ X دەگۆڕێت, کام خاڵ Y]
const HD=[[0,0],[null,0],[1,0],[1,null],[1,1],[null,1],[0,1],[0,null]];
function rectSVG(o,i,a,b,hit){
  if(o.vis&&o.vis[step<3600?'m':step<86400?'h':'d']===false)return '';
  const axis=innerWidth-chart.priceScale('right').width(),x1=Math.min(a[0],b[0]),x2=o.ex?axis:Math.max(a[0],b[0]),y1=Math.min(a[1],b[1]),y2=Math.max(a[1],b[1]),ym=(y1+y2)/2;
  let out='<rect x="'+x1+'" y="'+y1+'" width="'+Math.max(0,x2-x1)+'" height="'+(y2-y1)+'" fill="'+(o.f||o.c||color)+'" fill-opacity="'+(o.o??.3)+'" stroke="'+(o.c||'transparent')+'" stroke-width="'+(o.w||1)+'" stroke-dasharray="'+(['','8 5','2 4'][o.d||0])+'"'+hit+'/>';
  if(o.mid)out+='<path d="M'+x1+' '+ym+'H'+x2+'" stroke="#808080" stroke-dasharray="6 4"/>';
  if(o.text)out+='<text x="'+(x2-4)+'" y="'+(ym+4)+'" text-anchor="end" font-size="10" fill="'+(o.tc||'#464646')+'">'+o.text.replace(/&/g,'&amp;').replace(/</g,'&lt;')+'</text>';
  if(i>=0&&i===sel){
    const tag=(x,y,w,t)=>'<rect x="'+x+'" y="'+(y-11)+'" width="'+w+'" height="22" rx="4" fill="#2f55e0"/><text x="'+(x+w/2)+'" y="'+(y+4)+'" text-anchor="middle" font-family="-apple-system" font-size="11" fill="#fff">'+t+'</text>';
    o.pts.forEach(q=>out+=tag(axis,Y(q),innerWidth-axis,fmt(q.p)));
    const date=t=>new Date(t*1000).toISOString().slice(5,16).replace('T',' '),ty=svg.clientHeight-13;
    out+=tag(x1-40,ty,80,date(o.pts[a[0]<b[0]?0:1].t))+tag(x2-40,ty,80,date(o.pts[a[0]<b[0]?1:0].t));
    const P=[a,b];HD.forEach(([hx,hy],h)=>{const x=hx===null?(a[0]+b[0])/2:P[hx][0],y=hy===null?ym:P[hy][1],corner=hx!==null&&hy!==null;
      out+='<rect x="'+(x-9)+'" y="'+(y-9)+'" width="18" height="18" rx="'+(corner?9:4)+'" fill="#fff" stroke="#2f55e0" stroke-width="2.5" data-i="'+i+'" data-h="'+h+'" style="pointer-events:all"/>'})}
  return out}
function shapeSVG(o,i){
  const P=o.pts.map(q=>[X(q),Y(q)]);if(P.some(p=>p[1]===null))return '';
  const [a,b=a,d=a]=P,W=innerWidth,col=o.c||'#4c8dff',hit=i<0?'':' data-i="'+i+'" style="pointer-events:all"';
  const line=(x1,y1,x2,y2,cl)=>{const g='x1="'+x1+'" y1="'+y1+'" x2="'+x2+'" y2="'+y2+'"';return '<line '+g+' stroke="'+(cl||col)+'" stroke-width="'+(o.w||2)+'"'+(o.d?' stroke-dasharray="'+(o.d===1?'8 5':'2 4')+'"':'')+'/><line '+g+' stroke="transparent" stroke-width="20"'+hit+'/>'};
  const box=(p,q,fill,f=1)=>'<rect x="'+Math.min(p[0],q[0])+'" y="'+Math.min(p[1],q[1])+'" width="'+Math.abs(q[0]-p[0])+'" height="'+Math.abs(q[1]-p[1])+'" fill="'+fill+'" fill-opacity="'+f+'"'+hit+'/>';
  const label=(x,y,t,cl)=>'<text x="'+x+'" y="'+y+'" fill="'+(cl||'#fff')+'" font="" font-size="12" font-family="-apple-system"'+hit+'>'+t.replace(/&/g,'&amp;').replace(/</g,'&lt;')+'</text>';
  if(o.k==='rect')return rectSVG(o,i,a,b,hit);
  let out='';
  if(o.k==='hline')out=line(0,a[1],W,a[1])+label(8,a[1]-5,fmt(o.pts[0].p),col);
  else if(o.k==='ray')out=line(a[0],a[1],Math.max(W,a[0]),a[1])+label(a[0]+6,a[1]-5,fmt(o.pts[0].p),col);
  else if(o.k==='vline')out=line(a[0],0,a[0],innerHeight);
  else if(o.k==='arrow'){const g=Math.atan2(b[1]-a[1],b[0]-a[0]);out=line(...a,...b)+[-0.5,0.5].map(d=>line(b[0],b[1],b[0]-12*Math.cos(g+d),b[1]-12*Math.sin(g+d))).join('')}
  else if(o.k==='channel'){const m=(b[0]-a[0])?(b[1]-a[1])/(b[0]-a[0]):0,h=d[1]-(a[1]+m*(d[0]-a[0]));out=line(...a,...b)+line(a[0],a[1]+h,b[0],b[1]+h)}
  else if(o.k==='fib'){const p=o.pts[0].p,q=o.pts[1].p,l=Math.min(a[0],b[0]),r=Math.max(a[0],b[0]);out=[0,.236,.382,.5,.618,.786,1].map(f=>{const v=q+(p-q)*f,y=Y({p:v});return line(l,y,r,y)+label(l,y-3,f+'  '+fmt(v),col)}).join('')}
  else if(o.k==='ext'){const m=(b[1]-a[1])/(b[0]-a[0]);out=b[0]===a[0]?line(a[0],0,a[0],innerHeight):line(0,a[1]-m*a[0],W,a[1]+m*(W-a[0]))}
  else if(o.k==='ellipse')out='<ellipse cx="'+(a[0]+b[0])/2+'" cy="'+(a[1]+b[1])/2+'" rx="'+Math.abs(b[0]-a[0])/2+'" ry="'+Math.abs(b[1]-a[1])/2+'" fill="'+col+'" fill-opacity="'+(o.o??.18)+'" stroke="'+col+'" stroke-width="'+(o.w||2)+'"'+hit+'/>';
  else if(o.k==='brush'){const g='<polyline fill="none" points="'+P.join(' ')+'" ';out=g+'stroke="'+col+'" stroke-width="'+(o.w||2)+'"/>'+g+'stroke="transparent" stroke-width="20"'+hit.replace(':all',':stroke')+'/>'}
  else if(o.k==='trend')out=line(...a,...b);
  else if(o.k==='rect')out=box(a,b,col,o.o??.18)+line(a[0],a[1],b[0],a[1])+line(a[0],b[1],b[0],b[1])+line(a[0],a[1],a[0],b[1])+line(b[0],a[1],b[0],b[1]);
  else if(o.k==='path'){out=P.slice(1).map((p,j)=>line(...P[j],...p)).join('');if(P.length>1){const u=P[P.length-2],v=P[P.length-1],g=Math.atan2(v[1]-u[1],v[0]-u[0]);out+=[-.5,.5].map(k=>line(v[0],v[1],v[0]-12*Math.cos(g+k),v[1]-12*Math.sin(g+k))).join('')}}
  else if(o.k==='highlight')out='<polyline fill="none" points="'+P.join(' ')+'" stroke="'+col+'" stroke-opacity=".35" stroke-width="'+(8+4*(o.w||2))+'" stroke-linecap="round" stroke-linejoin="round"'+hit.replace(':all',':stroke')+'/>';
  else if(o.k==='curve')out='<path fill="none" stroke="'+col+'" stroke-width="'+(o.w||2)+'" d="M'+a+'Q'+d+' '+b+'"'+hit.replace(':all',':stroke')+'/>';
  else if(o.k==='rrect'){const dx=b[0]-a[0],dy=b[1]-a[1],L=Math.hypot(dx,dy)||1,nx=-dy/L,ny=dx/L,h=(d[0]-a[0])*nx+(d[1]-a[1])*ny;out='<polygon points="'+[a,b,[b[0]+nx*h,b[1]+ny*h],[a[0]+nx*h,a[1]+ny*h]].join(' ')+'" fill="'+(o.f||col)+'" fill-opacity="'+(o.o??.2)+'" stroke="'+col+'" stroke-width="'+(o.w||2)+'"'+hit+'/>'}
  else if(o.k==='prange'){const x=(a[0]+b[0])/2,v=o.pts[1].p-o.pts[0].p,k=v<0?1:-1;out=line(a[0],a[1],b[0],a[1])+line(a[0],b[1],b[0],b[1])+line(x,a[1],x,b[1])+line(x,b[1],x-5,b[1]+8*k)+line(x,b[1],x+5,b[1]+8*k)+label(x+8,(a[1]+b[1])/2,fmt(v),col)}
  else if(o.k==='text')out=label(a[0],a[1],o.text||'');
  else if(o.k==='measure'){const v=o.pts[1].p-o.pts[0].p,cl=v<0?'#ff5d73':'#2ee6a8';
    out=box(a,b,v<0?'#ff5d732e':'#2ee6a82e')+label(Math.min(a[0],b[0]),Math.min(a[1],b[1])-6,fmt(v)+' ('+(v/o.pts[0].p*100).toFixed(2)+'%), '+Math.round(toIdx(o.pts[1].t)-toIdx(o.pts[0].t))+' bars',cl)}
  else{const e=o.pts[0].p,tp=o.pts[1].p,sl=o.pts[2].p,right=b[0];
    out=box(a,[right,b[1]],'#2ee6a838')+box(a,[right,d[1]],'#ff5d7338')+line(a[0],a[1],right,a[1],'#ddd')
      +label(a[0]+4,b[1]+14,'TP '+fmt(tp)+' ('+(Math.abs(tp-e)/e*100).toFixed(2)+'%)')+label(a[0]+4,d[1]-5,'SL '+fmt(sl)+' ('+(Math.abs(sl-e)/e*100).toFixed(2)+'%)')
      +label(a[0]+4,a[1]-5,(o.k==='long'?'Long ':'Short ')+fmt(e)+', R:R '+(Math.abs(tp-e)/Math.abs(e-sl)||0).toFixed(2))}
  if(i>=0&&i===sel&&o.k!=='brush'&&o.k!=='highlight')out+=P.map((p,j)=>'<circle cx="'+p[0]+'" cy="'+p[1]+'" r="9" fill="#fff" stroke="#2962ff" stroke-width="2" data-i="'+i+'" data-h="'+j+'" style="pointer-events:all"/>').join('');
  return out}
function DRender(){
  if(!svg)return;
  const name=data?data.key.split('|')[0]:'';
  if(name&&name!==sym){sym=name;past=[];sel=-1;cur=null;ruler=null;try{shapes=JSON.parse(localStorage.getItem('draw|'+sym))||[]}catch(e){shapes=[]}}
  acts.show();
  let out='';
  if(times.length>1&&step){out=hidden?'':shapes.map(shapeSVG).join('');if(cur)out+=shapeSVG(cur,-1);if(ruler)out+=shapeSVG(ruler,-1)}
  if(out!==html){html=out;svg.innerHTML=out}
}
"""#
}
