/// ئامرازەکانی کێشان لەسەر چارت (بۆ هەر جووتە دراوێک جیا پاشەکەوت دەکرێن)
enum ChartDrawing {
    static let js = #"""
const TOOLS={trend:['╱',2],ray:['⟶',1],ext:['⟷',2],hline:['―',1],vline:['│',1],channel:['∥',2],fib:['≣',2],rect:['▭',2],ellipse:['◯',2],brush:['〰',99],path:['⌇',99],arrow:['➚',2],text:['T',1],measure:['📏',2],long:['🟩',1],short:['🟥',1]};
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
function pick(k){tool=k;cur=null;ruler=null;sel=-1;svg.style.pointerEvents=k?'all':'none';[...bar.children].forEach(b=>b.style.background=b.dataset.k===k?'#2f55e0':'transparent')}
function finish(){if(cur){Object.assign(cur,{c:color,w:lw,d:dash,o:op});if(cur.k==='channel'&&cur.pts.length===2){const a=cur.pts[0];cur.pts.push(point(X(a),Y(a)-50))}if(cur.k==='measure')ruler=cur;else if(TOOLS[cur.k][1]!==99||cur.pts.length>1){shapes.push(cur);save()}}const r=ruler;pick(null);ruler=r}
function create(k,x,y){
  const a=snap(x,y),o={k,pts:[a],c:color,w:lw,d:dash,o:op};
  if(k==='long'||k==='short'){const d=k==='long'?-1:1;o.pts=[a,point(x+110,y+d*70),point(x,y-d*35)]}
  return o}
function ask(done){const box=el('div','position:absolute;z-index:6;top:30%;left:10%;right:10%;display:flex;gap:6px'),i=el('input','flex:1;min-width:0;font-size:16px;padding:8px;border-radius:8px;border:0',box);btn('OK',box,()=>{box.remove();done(i.value.trim())});i.focus()}
const svgI=d=>'<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.4">'+d+'</svg>';
const dot=(x,y)=>'<circle cx="'+x+'" cy="'+y+'" r="2"/>';
const IC={trend:'<path d="M5 19L19 5"/>'+dot(4,20)+dot(20,4),ray:'<path d="M6 12H22"/>'+dot(4,12),ext:'<path d="M2 22L22 2"/>'+dot(9,15)+dot(15,9),hline:'<path d="M2 12h8M14 12h8"/>'+dot(12,12),vline:'<path d="M12 2v8M12 14v8"/>'+dot(12,12),channel:'<path d="M3 16L16 3M8 21L21 8"/>',fib:'<path d="M3 5h18M3 10h18M3 14h18M3 19h18"/>',rect:'<path d="M5 5h14v14H5z"/>'+dot(5,5)+dot(19,5)+dot(5,19)+dot(19,19),ellipse:'<circle cx="12" cy="12" r="9"/>'+dot(21,12),brush:'<path d="M4 20l3-7L17 3l4 4-10 10z"/>',path:'<path d="M3 18l6-8 6 5 6-10"/>',arrow:'<path d="M4 20L20 4M11 4h9v9"/>',text:'<path d="M5 6V4h14v2M12 4v16M9 20h6"/>',measure:'<path d="M3 16L16 3l5 5L8 21zM7 12l2 2M11 8l2 2"/>',long:'<path d="M4 4h16M4 14h16M4 20h16M12 14V6l-3 3m3-3l3 3"/>',short:'<path d="M4 4h16M4 10h16M4 20h16M12 10v8l-3-3m3 3l3-3"/>',
magnet:'<path d="M5 21V10a7 7 0 0114 0v11h-4V10a3 3 0 00-6 0v11z"/>',eye:'<path d="M2 12q10-13 20 0q-10 13-20 0z"/><circle cx="12" cy="12" r="3"/>',lock:'<path d="M6 11h12v10H6zM9 11V7a3 3 0 016 0v4"/>',trash:'<path d="M4 6h16M9 6V3h6v3M6 6l1 15h10l1-15"/>',pen:'<path d="M4 20l1-5L16 4l4 4L9 19z"/>',fill:'<path d="M4 12l8-8 7 7-8 8zM4 12h15M20 15q4 6 0 6t0-6"/>',undo:'<path d="M9 5L4 10l5 5M4 10h10a6 6 0 016 6v3"/>'};
const PAL=['#ffffff','#dbdbdb','#b8b8b8','#9c9c9c','#808080','#636363','#464646','#222222','#000000','#f23645','#ff9800','#ffeb3b','#4caf50','#089981','#00bcd4','#2962ff','#673ab7','#9c27b0','#e91e63','#5b74b8'];
function DInit(){
  const NS='http://www.w3.org/2000/svg';svg=document.createElementNS(NS,'svg');
  svg.style.cssText='position:absolute;left:0;top:0;width:100%;height:calc(100% - 56px);z-index:3;pointer-events:none;touch-action:none';document.body.appendChild(svg);
  const dark='position:absolute;z-index:6;background:#1e1e1e;color:#d6d6d6;box-shadow:0 4px 14px #0005;';
  const ib=(icon,par,fn)=>{const b=btn('',par,fn);b.innerHTML=icon[0]==='<'?svgI(icon):icon;b.style.cssText='flex:none;border:0;border-radius:8px;min-width:36px;height:34px;background:transparent;color:inherit;font:14px -apple-system;display:flex;align-items:center;justify-content:center';return b};
  const set=(k,v)=>{if(shapes[sel]){shapes[sel][k]=v;save()}};
  const wm=el('div','position:absolute;z-index:4;top:8px;left:10px;color:#111;font:15px -apple-system;pointer-events:none');wm.textContent='David FX';
  bar=el('div',dark+'flex-direction:column;top:52px;left:0;bottom:104px;width:40px;border-radius:0 10px 10px 0;overflow-y:auto;touch-action:pan-y;display:none');bar.style.display='none';
  for(const k in TOOLS){const b=ib(IC[k],bar,()=>pick(tool===k?null:k));b.dataset.k=k}
  const props=el('div',dark+'top:44px;left:44px;right:6px;border-radius:10px;padding:4px;display:none;align-items:center;justify-content:space-between;overflow-x:auto');
  const pop=el('div',dark+'top:92px;right:8px;width:250px;border-radius:12px;padding:12px;display:none');
  const colors=key=>{if(pop.style.display==='block'&&pop.dataset.k===key){pop.style.display='none';return}pop.dataset.k=key;pop.innerHTML='';pop.style.display='block';
    const g=el('div','display:grid;grid-template-columns:repeat(5,1fr);gap:8px',pop);
    PAL.forEach(v=>{const b=btn('',g,()=>{set(key,v);if(key==='c')color=v;pop.style.display='none'});b.style.cssText='height:28px;border-radius:5px;border:1px solid #555;background:'+v});
    el('div','margin:10px 0 4px;font:12px -apple-system;color:#999',pop).textContent='Opacity';
    const r=el('input','width:100%',pop);r.type='range';r.min=0;r.max=1;r.step=.05;r.value=shapes[sel]?.o??op;r.oninput=()=>{op=+r.value;set('o',op)}};
  ib(IC.pen,props,()=>colors('c'));ib(IC.fill,props,()=>colors('f'));ib(IC.text,props,()=>dialog(1));
  const wb=ib('2px',props,()=>{lw=lw%4+1;set('w',lw)});
  ib('―',props,()=>{dash=(dash+1)%3;set('d',dash)});
  ib(IC.lock,props,()=>set('lock',!shapes[sel].lock));
  ib(IC.trash,props,()=>{shapes.splice(sel,1);sel=-1;pop.style.display='none';save()});
  ib('•••',props,()=>dialog(0));
  const dlg=el('div','position:absolute;inset:0;z-index:9;background:#000;color:#ddd;padding:16px;overflow:auto;display:none;font:14px -apple-system');
  function dialog(tab){
    const o=shapes[sel];if(!o)return;pop.style.display='none';dlg.style.display='block';dlg.innerHTML='';
    const row=()=>el('div','display:flex;gap:10px;align-items:center;margin:14px 0',dlg);
    el('div','font:700 22px -apple-system',dlg).textContent=o.k==='rect'?'Rectangle':o.k;
    const tabs=row();['Style','Text','Coordinates','Visibility'].forEach((n,i)=>{const b=ib(n,tabs,()=>dialog(i));if(i===tab)b.style.borderBottom='3px solid #fff'});
    const field=(label,type,val,fn)=>{const r=row();el('span','width:120px',r).textContent=label;const i=el('input','font-size:16px;background:#000;color:#ddd;border:1px solid #444;border-radius:8px;padding:8px;'+(type==='checkbox'?'width:22px;height:22px':type==='color'?'width:52px;height:40px':'flex:1;min-width:0'),r);i.type=type;if(type==='checkbox')i.checked=val;else i.value=val;i.onchange=()=>{fn(type==='checkbox'?i.checked:i.value);save()}};
    if(tab===0){field('Extend right','checkbox',o.ex,v=>o.ex=v);field('Border','color',o.c||color,v=>o.c=v);field('Middle line','checkbox',o.mid,v=>o.mid=v);field('Background','color',o.f||'#808287',v=>o.f=v)}
    if(tab===1){field('Text','text',o.text||'',v=>o.text=v);field('Text color','color',o.tc||'#464646',v=>o.tc=v)}
    if(tab===2)o.pts.forEach((q,i)=>field('#'+(i+1)+' price','number',fmt(q.p),v=>{if(+v)q.p=+v}));
    if(tab===3)[['m','Minutes'],['h','Hours'],['d','Days+']].forEach(([k,n])=>field(n,'checkbox',o.vis?.[k]!==false,v=>(o.vis=o.vis||{})[k]=v));
    const end=row();end.style.justifyContent='flex-end';ib('Ok',end,()=>dlg.style.display='none').style.cssText+=';background:#fff;color:#000;padding:0 18px'}
  const foot=el('div','position:absolute;z-index:5;left:0;right:0;bottom:0;height:56px;background:#1c1c1c;display:flex;align-items:center;justify-content:space-between;padding:0 12px;color:#ddd');
  const pill=()=>el('div','display:flex;gap:4px;align-items:center;background:#2c2c2e;border-radius:24px;padding:4px 8px',foot);
  const left=pill(),right=pill();
  const name=ib('',left,()=>{});name.style.font='600 15px -apple-system';
  ib(IC.pen,left,()=>{const show=bar.style.display==='none';bar.style.display=show?'flex':'none';if(!show){pick(null);ruler=null}});
  const tog=(icon,fn)=>ib(icon,right,b=>b.style.background=fn()?'#555':'transparent');
  tog(IC.magnet,()=>magnet=!magnet);tog(IC.eye,()=>{sel=-1;return hidden=!hidden});tog(IC.lock,()=>lockAll=!lockAll);
  ib('EMA',right,toggleEMA);
  ib('⚙',right,()=>panel.style.display=panel.style.display==='none'?'block':'none');
  const round=';position:absolute;z-index:6;left:8px;bottom:'+(56+34)+'px;width:40px;height:40px;border-radius:20px;background:#9999;color:#fff';
  const un=ib(IC.undo,document.body,undo);un.style.cssText+=round;
  const ok=ib('✓',document.body,finish);ok.style.cssText+=round+';left:56px;background:#2f55e0';
  const panel=el('div',dark+'bottom:64px;right:10px;display:none;border-radius:12px;padding:10px;font:13px -apple-system');
  for(const [k,l] of [['zb','زۆنی بای'],['zs','زۆنی سێڵ'],['up','کاندڵی بەرزبوونەوە'],['dn','کاندڵی دابەزین'],['bg','باکگراوند']]){
    const r=el('label','display:flex;gap:10px;justify-content:space-between;direction:rtl',panel);r.textContent=l;const i=el('input','',r);i.type='color';i.value=theme[k];i.oninput=()=>{theme[k]=i.value;applyTheme()}}
  acts={show:()=>{const one=sel>=0&&shapes[sel];props.style.display=one?'flex':'none';if(!one)pop.style.display='none';else wb.textContent=(one.w||2)+'px';
    ok.style.display=cur&&cur.k==='path'?'flex':'none';
    const t=sym.replace('/','')+'  '+(step<3600?step/60+'m':step<86400?step/3600+'h':'D');if(step&&name.textContent!==t)name.textContent=t}};
  svg.addEventListener('pointerdown',e=>{
    if(!times.length)return;const x=e.clientX,y=e.clientY;svg.setPointerCapture(e.pointerId);
    if(tool){
      ruler=null;
      if(cur&&cur.k!=='path'){cur.pts[1]=snap(x,y);finish();return}
      if(cur){cur.pts.push(snap(x,y));return}
      const o=create(tool,x,y);if(tool==='rect'){o.f='#808287';o.o=.3;o.c='transparent'}
      if(tool==='text'){pick(null);ask(v=>{if(v){o.text=v;shapes.push(o);save()}});return}
      cur=o;if(tool==='brush'){drag={brush:true};return}
      if(TOOLS[tool][1]===2){cur.pts.push(point(x,y));drag={make:true,x,y}}else if(tool!=='path')finish();
      return}
    const i=e.target.dataset.i,h=e.target.dataset.h;if(i===undefined)return;
    sel=+i;pop.style.display='none';const o=shapes[sel];color=o.c||color;op=o.o??.3;lw=o.w||2;dash=o.d||0;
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
    const tag=(x,y,w,t)=>'<rect x="'+x+'" y="'+(y-11)+'" width="'+w+'" height="22" rx="4" fill="#2f55e0"/><text x="'+(x+w/2)+'" y="'+(y+4)+'" text-anchor="middle" font-size="11" fill="#fff">'+t+'</text>';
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
