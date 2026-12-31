/// ئامرازەکانی کێشان لەسەر چارت (بۆ هەر جووتە دراوێک جیا پاشەکەوت دەکرێن)
enum ChartDrawing {
    static let js = #"""
const TOOLS={trend:['╱',2],ray:['⟶',1],ext:['⟷',2],hline:['―',1],vline:['│',1],channel:['∥',2],fib:['≣',2],rect:['▭',2],ellipse:['◯',2],brush:['〰',99],path:['⌇',99],arrow:['➚',2],text:['T',1],measure:['📏',2],long:['🟩',1],short:['🟥',1]};
let color=localStorage.getItem('dc')||'#2962ff',lw=2,dash=0,op=.18,magnet=false,lockAll=false,hidden=false,past=[],future=[];
const DEF={zb:'#26a69a',zs:'#ff9800',up:'#2ee6a8',dn:'#ff5d73',bg:'#000000'};
let theme={...DEF,...JSON.parse(localStorage.getItem('theme')||'{}')};
let tool=null,cur=null,sel=-1,shapes=[],ruler=null,sym='',drag=null,html='',svg,bar,acts;
function applyTheme(){localStorage.setItem('theme',JSON.stringify(theme));
  s.applyOptions({upColor:theme.up,downColor:theme.dn,wickUpColor:theme.up,wickDownColor:theme.dn});
  chart.applyOptions({layout:{background:{color:theme.bg}},grid:{vertLines:{color:'#8882'},horzLines:{color:'#8882'}}});
  zones.forEach(([e,o])=>{const k=o.buy?theme.zb:theme.zs;e.style.background=k+'2b';e.style.color=k;e.style.borderLeftColor=k})}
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
function pick(k){tool=k;cur=null;ruler=null;sel=-1;svg.style.pointerEvents=k?'all':'none';[...bar.children].forEach(b=>b.style.background=b.dataset.k===k?'#2962ff':'#1b2234')}
function finish(){if(cur){Object.assign(cur,{c:color,w:lw,d:dash,o:op});if(cur.k==='channel'&&cur.pts.length===2){const a=cur.pts[0];cur.pts.push(point(X(a),Y(a)-50))}if(cur.k==='measure')ruler=cur;else if(TOOLS[cur.k][1]!==99||cur.pts.length>1){shapes.push(cur);save()}}const r=ruler;pick(null);ruler=r}
function create(k,x,y){
  const a=snap(x,y),o={k,pts:[a],c:color,w:lw,d:dash,o:op};
  if(k==='long'||k==='short'){const d=k==='long'?-1:1;o.pts=[a,point(x+110,y+d*70),point(x,y-d*35)]}
  return o}
function ask(done){const box=el('div','position:absolute;z-index:6;top:30%;left:10%;right:10%;display:flex;gap:6px'),i=el('input','flex:1;min-width:0;font-size:16px;padding:8px;border-radius:8px;border:0',box);btn('OK',box,()=>{box.remove();done(i.value.trim())});i.focus()}
function DInit(){
  const NS='http://www.w3.org/2000/svg';svg=document.createElementNS(NS,'svg');
  svg.style.cssText='position:absolute;left:0;top:0;width:100%;height:100%;z-index:3;pointer-events:none;touch-action:none';document.body.appendChild(svg);
  const row=css=>el('div','position:absolute;z-index:5;display:flex;gap:4px;'+css);
  const top=row('top:4px;right:70px'),props=row('top:36px;left:6px;right:70px;overflow-x:auto;align-items:center');
  bar=row('flex-direction:column;top:84px;left:4px;bottom:34px;overflow-y:auto;touch-action:pan-y;display:none');
  const set=(k,v)=>{if(shapes[sel])shapes[sel][k]=v};
  const picker=(par,val,fn)=>{const i=el('input','flex:none;width:34px;height:32px;border:0;padding:0;background:none',par);i.type='color';i.value=val;i.oninput=()=>fn(i.value);i.onchange=()=>{fn(i.value);save()};return i};
  for(const k in TOOLS){const b=btn('',bar,()=>pick(tool===k?null:k));b.innerHTML=TOOLS[k][0]+'<br><small style="font-size:8px">'+k+'</small>';b.dataset.k=k}
  btn('Clear',bar,b=>{if(b.textContent==='Clear'){b.textContent='Sure?';setTimeout(()=>b.textContent='Clear',2500)}else{shapes=[];sel=-1;ruler=null;save();b.textContent='Clear'}});
  const ok=btn('✓',top,finish);btn('↶',top,undo);btn('↷',top,redo);
  const tog=(l,fn)=>btn(l,top,b=>b.style.background=fn()?'#2962ff':'#1b2234');
  tog('🧲',()=>magnet=!magnet);tog('🔒',()=>lockAll=!lockAll);tog('🙈',()=>{sel=-1;return hidden=!hidden});
  btn('⚙',top,()=>panel.style.display=panel.style.display==='none'?'block':'none');
  btn('EMA',top,toggleEMA);
  btn('✏️',top,()=>{const show=bar.style.display==='none';bar.style.display=show?'flex':'none';if(!show){pick(null);ruler=null}});
  const col=picker(props,color,v=>{color=v;localStorage.setItem('dc',v);set('c',v)});
  ['#2962ff','#089981','#f23645','#ff9800','#ffffff','#000000'].forEach(v=>{const b=btn('',props,()=>{color=col.value=v;set('c',v);save()});b.style.cssText+=';width:24px;height:24px;border-radius:12px;padding:0;border:1px solid #777;background:'+v});
  btn('━',props,()=>{lw=lw%4+1;set('w',lw);save()});btn('┅',props,()=>{dash=(dash+1)%3;set('d',dash);save()});
  const al=el('input','flex:none;width:70px',props);al.type='range';al.min=0;al.max=1;al.step=.05;al.value=op;al.oninput=()=>{op=+al.value;set('o',op)};al.onchange=save;
  const one=[btn('🔐',props,()=>{set('lock',!shapes[sel].lock);save()}),
    btn('⧉',props,()=>{const o=JSON.parse(JSON.stringify(shapes[sel]));o.pts=o.pts.map(q=>point(X(q)+18,Y(q)+18));o.lock=false;sel=shapes.push(o)-1;save()}),
    btn('🗑',props,()=>{shapes.splice(sel,1);sel=-1;save()})];
  const panel=el('div','position:absolute;z-index:7;top:72px;right:70px;display:none;background:#131722;color:#fff;border-radius:12px;padding:10px;font:13px -apple-system');
  const inputs={};
  for(const [k,l] of [['zb','زۆنی بای'],['zs','زۆنی سێڵ'],['up','کاندڵی بەرزبوونەوە'],['dn','کاندڵی دابەزین'],['bg','باکگراوند']]){
    const r=el('label','display:flex;gap:10px;align-items:center;justify-content:space-between;direction:rtl',panel);r.textContent=l;inputs[k]=picker(r,theme[k],v=>{theme[k]=v;applyTheme()})}
  btn('گەڕانەوە بۆ بنەڕەت',panel,()=>{theme={...DEF};for(const k in inputs)inputs[k].value=DEF[k];applyTheme()});
  acts={show:()=>{const one_=sel>=0&&shapes[sel];props.style.display=bar.style.display!=='none'||one_?'flex':'none';one.forEach(b=>b.style.display=one_?'':'none');ok.style.display=cur&&cur.k==='path'?'':'none'}};
  svg.addEventListener('pointerdown',e=>{
    if(!times.length)return;const x=e.clientX,y=e.clientY;svg.setPointerCapture(e.pointerId);
    if(tool){
      ruler=null;
      if(cur&&cur.k!=='path'){cur.pts[1]=snap(x,y);finish();return}
      if(cur){cur.pts.push(snap(x,y));return}
      const o=create(tool,x,y);
      if(tool==='text'){pick(null);ask(v=>{if(v){o.text=v;shapes.push(o);save()}});return}
      cur=o;if(tool==='brush'){drag={brush:true};return}
      if(TOOLS[tool][1]===2){cur.pts.push(point(x,y));drag={make:true,x,y}}else if(tool!=='path')finish();
      return}
    const i=e.target.dataset.i,h=e.target.dataset.h;if(i===undefined)return;
    sel=+i;const o=shapes[sel];col.value=color=o.c||color;al.value=op=o.o??.18;lw=o.w||2;dash=o.d||0;
    if(o.lock||lockAll)return;
    drag={x,y,h:h===undefined?null:+h,from:o.pts.map(q=>[X(q),Y(q)])}});
  svg.addEventListener('pointermove',e=>{
    if(!drag)return;const x=e.clientX,y=e.clientY;
    if(drag.brush){if(cur)cur.pts.push(point(x,y));return}
    if(drag.make){if(cur)cur.pts[1]=snap(x,y);return}
    const o=shapes[sel];if(!o)return;const dx=x-drag.x,dy=y-drag.y,pos=o.k==='long'||o.k==='short';
    o.pts=drag.from.map((f,j)=>drag.h===j?snap(f[0]+dx,f[1]+dy):drag.h===null?point(f[0]+dx,f[1]+dy):point(f[0],f[1]));
    if(pos&&drag.h===0){o.pts[2].t=o.pts[0].t}if(pos&&drag.h===2){o.pts[0].t=o.pts[2].t}});
  svg.addEventListener('pointerup',e=>{
    if(drag&&drag.brush)finish();else if(drag&&drag.make){if(Math.hypot(e.clientX-drag.x,e.clientY-drag.y)>10)finish()}else if(drag)save();
    drag=null});
  c.addEventListener('pointerdown',()=>sel=-1);
}
function shapeSVG(o,i){
  const P=o.pts.map(q=>[X(q),Y(q)]);if(P.some(p=>p[1]===null))return '';
  const [a,b=a,d=a]=P,W=innerWidth,col=o.c||'#4c8dff',hit=i<0?'':' data-i="'+i+'" style="pointer-events:all"';
  const line=(x1,y1,x2,y2,cl)=>{const g='x1="'+x1+'" y1="'+y1+'" x2="'+x2+'" y2="'+y2+'"';return '<line '+g+' stroke="'+(cl||col)+'" stroke-width="'+(o.w||2)+'"'+(o.d?' stroke-dasharray="'+(o.d===1?'8 5':'2 4')+'"':'')+'/><line '+g+' stroke="transparent" stroke-width="20"'+hit+'/>'};
  const box=(p,q,fill,f=1)=>'<rect x="'+Math.min(p[0],q[0])+'" y="'+Math.min(p[1],q[1])+'" width="'+Math.abs(q[0]-p[0])+'" height="'+Math.abs(q[1]-p[1])+'" fill="'+fill+'" fill-opacity="'+f+'"'+hit+'/>';
  const label=(x,y,t,cl)=>'<text x="'+x+'" y="'+y+'" fill="'+(cl||'#fff')+'" font="" font-size="12" font-family="-apple-system"'+hit+'>'+t.replace(/&/g,'&amp;').replace(/</g,'&lt;')+'</text>';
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
  else if(o.k==='path')out=P.slice(1).map((p,j)=>line(...P[j],...p)).join('');
  else if(o.k==='text')out=label(a[0],a[1],o.text||'');
  else if(o.k==='measure'){const v=o.pts[1].p-o.pts[0].p,cl=v<0?'#ff5d73':'#2ee6a8';
    out=box(a,b,v<0?'#ff5d732e':'#2ee6a82e')+label(Math.min(a[0],b[0]),Math.min(a[1],b[1])-6,fmt(v)+' ('+(v/o.pts[0].p*100).toFixed(2)+'%), '+Math.round(toIdx(o.pts[1].t)-toIdx(o.pts[0].t))+' bars',cl)}
  else{const e=o.pts[0].p,tp=o.pts[1].p,sl=o.pts[2].p,right=b[0];
    out=box(a,[right,b[1]],'#2ee6a838')+box(a,[right,d[1]],'#ff5d7338')+line(a[0],a[1],right,a[1],'#ddd')
      +label(a[0]+4,b[1]+14,'TP '+fmt(tp)+' ('+(Math.abs(tp-e)/e*100).toFixed(2)+'%)')+label(a[0]+4,d[1]-5,'SL '+fmt(sl)+' ('+(Math.abs(sl-e)/e*100).toFixed(2)+'%)')
      +label(a[0]+4,a[1]-5,(o.k==='long'?'Long ':'Short ')+fmt(e)+', R:R '+(Math.abs(tp-e)/Math.abs(e-sl)||0).toFixed(2))}
  if(i>=0&&i===sel&&o.k!=='brush')out+=P.map((p,j)=>'<circle cx="'+p[0]+'" cy="'+p[1]+'" r="9" fill="#fff" stroke="#2962ff" stroke-width="2" data-i="'+i+'" data-h="'+j+'" style="pointer-events:all"/>').join('');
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
