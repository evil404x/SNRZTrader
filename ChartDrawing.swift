/// ئامرازەکانی کێشان لەسەر چارت (بۆ هەر جووتە دراوێک جیا پاشەکەوت دەکرێن)
enum ChartDrawing {
    static let js = #"""
const TOOLS={ray:['Horizontal ray',1],trend:['Trendline',2],hline:['Horizontal line',1],rect:['Rectangle',2],path:['Path',99],long:['Long position',1],short:['Short position',1],text:['Text',1],measure:['Measure',2]};
let tool=null,cur=null,sel=-1,shapes=[],ruler=null,sym='',drag=null,html='',svg,bar,acts;
const el=(tag,css,par)=>{const e=document.createElement(tag);e.style.cssText=css;(par||document.body).appendChild(e);return e};
const btn=(label,par,fn)=>{const b=el('button','flex:none;border:0;border-radius:8px;padding:8px 10px;background:#1b2234;color:#fff;font:600 12px -apple-system',par);b.textContent=label;b.onclick=()=>fn(b);return b};
const save=()=>localStorage.setItem('draw|'+sym,JSON.stringify(shapes));
const x0=()=>chart.timeScale().logicalToCoordinate(0), gap=()=>chart.timeScale().logicalToCoordinate(1)-x0();
function toTime(L){const n=times.length-1,i=Math.floor(L);if(i<0)return times[0]+L*step;if(i>=n)return times[n]+(L-n)*step;return times[i]+(L-i)*(times[i+1]-times[i])}
function toIdx(t){const n=times.length-1;if(t<=times[0])return (t-times[0])/step;if(t>=times[n])return n+(t-times[n])/step;let a=0,b=n;while(b-a>1){const h=(a+b)>>1;times[h]<=t?a=h:b=h}return a+(t-times[a])/(times[b]-times[a])}
const X=q=>x0()+toIdx(q.t)*gap(), Y=q=>s.priceToCoordinate(q.p);
const point=(x,y)=>({t:toTime((x-x0())/gap()),p:s.coordinateToPrice(y)});
const fmt=v=>v.toFixed(Math.abs(v)<20?5:2);
function pick(k){tool=k;cur=null;ruler=null;sel=-1;svg.style.pointerEvents=k?'all':'none';[...bar.children].forEach(b=>b.style.background=b.dataset.k===k?'#2962ff':'#1b2234')}
function finish(){if(cur){if(cur.k==='measure')ruler=cur;else if(cur.k!=='path'||cur.pts.length>1){shapes.push(cur);save()}}const r=ruler;pick(null);ruler=r}
function create(k,x,y){
  const a=point(x,y),o={k,pts:[a]};
  if(k==='long'||k==='short'){const d=k==='long'?-1:1;o.pts=[a,point(x+110,y+d*70),point(x,y-d*35)]}
  return o}
function ask(done){const box=el('div','position:absolute;z-index:6;top:30%;left:10%;right:10%;display:flex;gap:6px'),i=el('input','flex:1;min-width:0;font-size:16px;padding:8px;border-radius:8px;border:0',box);btn('OK',box,()=>{box.remove();done(i.value.trim())});i.focus()}
function DInit(){
  const NS='http://www.w3.org/2000/svg';svg=document.createElementNS(NS,'svg');
  svg.style.cssText='position:absolute;left:0;top:0;width:100%;height:100%;z-index:3;pointer-events:none;touch-action:none';document.body.appendChild(svg);
  bar=el('div','position:absolute;top:36px;left:6px;right:70px;z-index:5;display:none;gap:5px;overflow-x:auto;touch-action:pan-x');
  for(const k in TOOLS)btn(TOOLS[k][0],bar,()=>pick(tool===k?null:k)).dataset.k=k;
  const top=el('div','position:absolute;top:4px;right:70px;z-index:5;display:flex;gap:5px');
  acts=top;
  const ok=btn('✓',top,finish), del=btn('🗑',top,()=>{if(sel>=0){shapes.splice(sel,1);sel=-1;save()}});
  const all=btn('Clear',top,b=>{if(b.textContent==='Clear'){b.textContent='Sure?';setTimeout(()=>b.textContent='Clear',2500)}else{shapes=[];sel=-1;ruler=null;save();b.textContent='Clear'}});
  btn('✏️',top,()=>{const show=bar.style.display==='none';bar.style.display=show?'flex':'none';if(!show){pick(null);ruler=null}});
  acts.show=()=>{const open=bar.style.display!=='none';ok.style.display=cur&&cur.k==='path'?'':'none';del.style.display=sel>=0?'':'none';all.style.display=open?'':'none'};
  svg.addEventListener('pointerdown',e=>{
    if(!times.length)return;const x=e.clientX,y=e.clientY;svg.setPointerCapture(e.pointerId);
    if(tool){
      ruler=null;
      if(cur&&cur.k!=='path'){cur.pts[1]=point(x,y);finish();return}
      if(cur){cur.pts.push(point(x,y));return}
      const o=create(tool,x,y);
      if(tool==='text'){pick(null);ask(v=>{if(v){o.text=v;shapes.push(o);save()}});return}
      cur=o;if(TOOLS[tool][1]===2){cur.pts.push(point(x,y));drag={make:true,x,y}}else if(tool!=='path')finish();
      return}
    const i=e.target.dataset.i,h=e.target.dataset.h;if(i===undefined)return;
    sel=+i;drag={x,y,h:h===undefined?null:+h,from:shapes[sel].pts.map(q=>[X(q),Y(q)])}});
  svg.addEventListener('pointermove',e=>{
    if(!drag)return;const x=e.clientX,y=e.clientY;
    if(drag.make){if(cur)cur.pts[1]=point(x,y);return}
    const o=shapes[sel];if(!o)return;const dx=x-drag.x,dy=y-drag.y,pos=o.k==='long'||o.k==='short';
    o.pts=drag.from.map((f,j)=>drag.h===null||drag.h===j?point(f[0]+dx,f[1]+dy):point(f[0],f[1]));
    if(pos&&drag.h===0){o.pts[2].t=o.pts[0].t}if(pos&&drag.h===2){o.pts[0].t=o.pts[2].t}});
  svg.addEventListener('pointerup',e=>{
    if(drag&&drag.make){if(Math.hypot(e.clientX-drag.x,e.clientY-drag.y)>10)finish()}else if(drag)save();
    drag=null});
  c.addEventListener('pointerdown',()=>sel=-1);
}
function shapeSVG(o,i){
  const P=o.pts.map(q=>[X(q),Y(q)]);if(P.some(p=>p[1]===null))return '';
  const [a,b=a,d=a]=P,W=innerWidth,col=i===sel?'#f2c45a':'#4c8dff',hit=i<0?'':' data-i="'+i+'" style="pointer-events:all"';
  const line=(x1,y1,x2,y2,cl)=>{const g='x1="'+x1+'" y1="'+y1+'" x2="'+x2+'" y2="'+y2+'"';return '<line '+g+' stroke="'+(cl||col)+'" stroke-width="2"/><line '+g+' stroke="transparent" stroke-width="20"'+hit+'/>'};
  const box=(p,q,fill)=>'<rect x="'+Math.min(p[0],q[0])+'" y="'+Math.min(p[1],q[1])+'" width="'+Math.abs(q[0]-p[0])+'" height="'+Math.abs(q[1]-p[1])+'" fill="'+fill+'"'+hit+'/>';
  const label=(x,y,t,cl)=>'<text x="'+x+'" y="'+y+'" fill="'+(cl||'#fff')+'" font="" font-size="12" font-family="-apple-system"'+hit+'>'+t.replace(/&/g,'&amp;').replace(/</g,'&lt;')+'</text>';
  let out='';
  if(o.k==='hline')out=line(0,a[1],W,a[1])+label(8,a[1]-5,fmt(o.pts[0].p),col);
  else if(o.k==='ray')out=line(a[0],a[1],Math.max(W,a[0]),a[1])+label(a[0]+6,a[1]-5,fmt(o.pts[0].p),col);
  else if(o.k==='trend')out=line(...a,...b);
  else if(o.k==='rect')out=box(a,b,'#4c8dff2e')+line(a[0],a[1],b[0],a[1])+line(a[0],b[1],b[0],b[1])+line(a[0],a[1],a[0],b[1])+line(b[0],a[1],b[0],b[1]);
  else if(o.k==='path')out=P.slice(1).map((p,j)=>line(...P[j],...p)).join('');
  else if(o.k==='text')out=label(a[0],a[1],o.text||'');
  else if(o.k==='measure'){const v=o.pts[1].p-o.pts[0].p,cl=v<0?'#ff5d73':'#2ee6a8';
    out=box(a,b,v<0?'#ff5d732e':'#2ee6a82e')+label(Math.min(a[0],b[0]),Math.min(a[1],b[1])-6,fmt(v)+' ('+(v/o.pts[0].p*100).toFixed(2)+'%), '+Math.round(toIdx(o.pts[1].t)-toIdx(o.pts[0].t))+' bars',cl)}
  else{const e=o.pts[0].p,tp=o.pts[1].p,sl=o.pts[2].p,right=b[0];
    out=box(a,[right,b[1]],'#2ee6a838')+box(a,[right,d[1]],'#ff5d7338')+line(a[0],a[1],right,a[1],'#ddd')
      +label(a[0]+4,b[1]+14,'TP '+fmt(tp)+' ('+(Math.abs(tp-e)/e*100).toFixed(2)+'%)')+label(a[0]+4,d[1]-5,'SL '+fmt(sl)+' ('+(Math.abs(sl-e)/e*100).toFixed(2)+'%)')
      +label(a[0]+4,a[1]-5,(o.k==='long'?'Long ':'Short ')+fmt(e)+', R:R '+(Math.abs(tp-e)/Math.abs(e-sl)||0).toFixed(2))}
  if(i>=0&&i===sel)out+=P.map((p,j)=>'<circle cx="'+p[0]+'" cy="'+p[1]+'" r="9" fill="#fff" stroke="#2962ff" stroke-width="2" data-i="'+i+'" data-h="'+j+'" style="pointer-events:all"/>').join('');
  return out}
function DRender(){
  if(!svg)return;
  const name=data?data.key.split('|')[0]:'';
  if(name&&name!==sym){sym=name;sel=-1;cur=null;ruler=null;try{shapes=JSON.parse(localStorage.getItem('draw|'+sym))||[]}catch(e){shapes=[]}}
  acts.show();
  let out='';
  if(times.length>1&&step){out=shapes.map(shapeSVG).join('');if(cur)out+=shapeSVG(cur,-1);if(ruler)out+=shapeSVG(ruler,-1)}
  if(out!==html){html=out;svg.innerHTML=out}
}
"""#
}
