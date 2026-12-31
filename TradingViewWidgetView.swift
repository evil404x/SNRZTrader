import SwiftUI
import WebKit

/// TradingView Lightweight Charts — داتا، سیگنال و زۆنەکانی ئەپەکە لەسەر یەک چارت
struct TradingViewWidgetView: UIViewRepresentable {
    @ObservedObject var vm: TradingViewModel
    let symbol: String
    let resetToken: Int

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let web = WKWebView()
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.isScrollEnabled = false
        web.navigationDelegate = context.coordinator
        context.coordinator.web = web
        web.loadHTMLString(Self.html, baseURL: URL(string: "https://localhost"))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        let c = context.coordinator
        let offset = TimeZone.current.secondsFromGMT()
        func sec(_ ms: Int64) -> Int { Int(ms / 1000) + offset }

        let payload: [String: Any] = [
            "key": "\(symbol)|\(vm.selectedTimeframe.displayName)",
            "candles": vm.chartCandles.map { ["time": sec($0.time), "open": $0.open, "high": $0.high, "low": $0.low, "close": $0.close] },
            "signals": vm.visibleSignals.filter { vm.outcome($0) == 0 }.map { ["time": sec($0.time), "buy": $0.isBuy, "entry": $0.entry, "sl": $0.sl, "tp": $0.tp] },
            "zones": vm.zones.filter { !$0.dead }.map { ["top": $0.top, "bot": $0.bot, "buy": $0.dir == 1, "name": $0.name(), "from": sec($0.from)] }
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
           let json = String(data: data, encoding: .utf8), json != c.last {
            c.last = json
            c.push()
        }
        if resetToken != c.resetToken {
            c.resetToken = resetToken
            web.evaluateJavaScript("window.resetView && resetView()", completionHandler: nil)
        }
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        weak var web: WKWebView?
        var last = ""
        var resetToken = 0
        var ready = false

        func push() {
            guard ready, !last.isEmpty else { return }
            web?.evaluateJavaScript("update(\(last))", completionHandler: nil)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            ready = true
            push()
        }

        // ئەگەر iOS پڕۆسەی چارتەکەی داخست (شاشەی ڕەش / وەستان)، دووبارە بار دەبێتەوە
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            ready = false
            webView.loadHTMLString(TradingViewWidgetView.html, baseURL: URL(string: "https://localhost"))
        }
    }

    static var html: String { """
    <!DOCTYPE html><html><head>
    <meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">
    <style>
    html,body,#c{margin:0;height:100%;width:100%;background:#dbdbdb;overflow:hidden;touch-action:none}
    #c{height:calc(100% - 56px)}
    #z{position:absolute;inset:0;pointer-events:none;z-index:2;overflow:hidden}
    #z div{position:absolute;left:0;right:64px;font:10px -apple-system;color:#55585f;text-align:right;display:flex;align-items:center;justify-content:flex-end;padding-right:4px;box-sizing:border-box}
    #m{position:absolute;top:40%;width:100%;text-align:center;color:#555;font:13px -apple-system}
    </style></head><body>
    <div id="c"></div><div id="z"></div><div id="cd" style="position:absolute;right:0;z-index:4;color:#fff;text-align:center;font:11px ui-monospace;padding:2px 0;pointer-events:none;display:none"></div><div id="lg" style="position:absolute;top:30px;left:10px;z-index:2;color:#555;font:10px ui-monospace;pointer-events:none"></div><div id="m">\(L("چارت بار دەبێت..."))</div>
    <script>
    const G={60:'M1',300:'M5',600:'M5',900:'M15',1200:'M5',1800:'M30',3600:'H1',14400:'H4',86400:'D',604800:'W'}, hist={}, off=-new Date().getTimezoneOffset()*60; let step=0;
    let chart, s, data, key, lines=[], zones=[], times=[], bars=[], e20, e50, hover=null, ema=localStorage.getItem('ema')==='1';
    function calcEma(k,n){let v=k.length?k[0].close:0;return k.map(x=>({time:x.time,value:v+=(x.close-v)*2/(n+1)}))}
    function drawEma(){e20.setData(ema?calcEma(bars,20):[]);e50.setData(ema?calcEma(bars,50):[])}
    function toggleEMA(){ema=!ema;localStorage.setItem('ema',ema?'1':'0');drawEma()}
    function agg(a,st){if(st!==600&&st!==1200)return a;const o=[];for(const r of a){const t=Math.floor(r[0]/st)*st,l=o[o.length-1];if(l&&l[0]===t){l[2]=Math.max(l[2],r[2]);l[3]=Math.min(l[3],r[3]);l[4]=r[4]}else o.push([t,r[1],r[2],r[3],r[4]])}return o}
    \(ChartDrawing.js)
    function load(){
      const t=document.createElement('script');
      t.src='https://cdn.jsdelivr.net/npm/lightweight-charts@4.2.3/dist/lightweight-charts.standalone.production.js';
      t.onload=init;
      t.onerror=()=>{t.remove();m.textContent='\(L("ئینتەرنێت نییە، دووبارە هەوڵ دەدرێت..."))';setTimeout(load,3000)};
      document.head.appendChild(t);
    }
    function init(){
      chart=LightweightCharts.createChart(c,{autoSize:true,
        layout:{background:{color:'#dbdbdb'},textColor:'#8a8a8a',attributionLogo:false},
        grid:{vertLines:{color:'#ffffff80',style:1},horzLines:{color:'#ffffff80',style:1}},
        crosshair:{mode:0},
        rightPriceScale:{borderVisible:false},
        timeScale:{timeVisible:true,secondsVisible:false,rightOffset:6,borderVisible:false},
        handleScroll:{vertTouchDrag:true}});
      s=chart.addCandlestickSeries({upColor:'#2ee6a8',downColor:'#ff5d73',wickUpColor:'#2ee6a8',wickDownColor:'#ff5d73',borderVisible:false});
      // دوای دەستلێدان، نرخ ئازاد دەجوڵێت و لە شوێنی خۆی دەمێنێتەوە
      c.addEventListener('touchstart',()=>chart.priceScale('right').applyOptions({autoScale:false}),{passive:true});
      const lo={lineWidth:1,priceLineVisible:false,lastValueVisible:false,crosshairMarkerVisible:false};
      e20=chart.addLineSeries({...lo,color:'#f2c45a'});e50=chart.addLineSeries({...lo,color:'#4c8dff'});
      chart.subscribeCrosshairMove(p=>hover=p.time?p.seriesData.get(s):null);
      applyTheme(); draw(); DInit(); frame();
    }
    function update(d){data=d; if(s)draw();}
    function resetView(){if(!s)return;chart.priceScale('right').applyOptions({autoScale:true});chart.timeScale().resetTimeScale();chart.timeScale().scrollToRealTime();}
    function draw(){
      if(!data)return;
      let k=data.candles; const hk=data.key;
      step=0; for(let i=Math.max(1,k.length-20);i<k.length;i++){const d=k[i].time-k[i-1].time; if(d>0&&(!step||d<step))step=d;}
      if(k.length&&G[step]&&!hist[hk]){hist[hk]=[];const st=step;
        fetch('\(apiURL)?a=candles&count=3000&g='+G[step]+'&symbol='+encodeURIComponent(hk.split('|')[0])).then(r=>r.json()).then(a=>{
          if(!Array.isArray(a)){delete hist[hk];return;}
          hist[hk]=agg(a,st).map(r=>({time:r[0]+off,open:r[1],high:r[2],low:r[3],close:r[4]})); key=null; draw();
        }).catch(()=>setTimeout(()=>delete hist[hk],10000));}
      if(k.length&&hist[hk]) k=hist[hk].filter(x=>x.time<k[0].time).concat(k);
      const fresh=data.key!==key;
      m.textContent=k.length?'':'\(L("داتا بار دەبێت..."))';
      if(!k.length){s.setData([]);times=[];key=null;}
      else{
        const n=times.length;
        const tail=!fresh&&n&&k.length>=n&&k[0].time===times[0]&&k[n-1].time===times[n-1];
        if(tail){for(let i=n-1;i<k.length;i++)s.update(k[i]);}
        else{
          const p=k[k.length-1].close, dp=p<20?5:p<500?3:2;
          s.applyOptions({priceFormat:{type:'price',precision:dp,minMove:Math.pow(10,-dp)}});
          s.setData(k);
        }
        times=k.map(x=>x.time); bars=k; key=data.key; drawEma();
        if(fresh)resetView();
      }
      const marks=[];
      for(const g of data.signals){
        let t=null; for(const x of times){if(x<=g.time)t=x;else break;}
        if(t!==null)marks.push({time:t,position:g.buy?'belowBar':'aboveBar',color:g.buy?'#26a69a':'#ef5350',shape:g.buy?'arrowUp':'arrowDown',text:g.buy?'BUY':'SELL'});
      }
      s.setMarkers(marks.sort((a,b)=>a.time-b.time));
      lines.forEach(l=>s.removePriceLine(l)); lines=[];
      const g=data.signals[0];
      if(g)[['ENTRY',g.entry,'#434651'],['SL',g.sl,'#ef5350'],['TP +100',g.tp,'#26a69a']].forEach(a=>lines.push(s.createPriceLine({title:a[0],price:a[1],color:a[2],lineStyle:2,lineWidth:1})));
      z.innerHTML='';
      zones=data.zones.map(o=>{
        const e=document.createElement('div'), col=o.buy?theme.zb:theme.zs;
        e.style.background=col+'40'; e.textContent=o.name+'  '+fmt(o.buy?o.top:o.bot);
        z.appendChild(e); return [e,o];
      });
    }
    function frame(){
      for(const [e,o] of zones){
        const a=s.priceToCoordinate(o.top), b=s.priceToCoordinate(o.bot), x=times.length>1&&step?x0()+toIdx(o.from)*gap()-gap()/2:0, ok=a!==null&&b!==null&&times.length>1&&x<innerWidth-chart.priceScale('right').width();
        e.style.left=Math.max(0,x)+'px';
        e.style.display=ok?'block':'none';
        if(ok){e.style.top=a+'px';e.style.height=Math.max(b-a,2)+'px';e.style.right=chart.priceScale('right').width()+'px';}
      }
      const left=times.length&&step?Math.ceil(times[times.length-1]+step-(Date.now()/1000+off)):0;
      const last=bars[bars.length-1], y=last?s.priceToCoordinate(last.close):null;
      const show=left>0&&left<=step&&y!==null&&times.length;
      cd.style.display=show?'block':'none';
      const o=hover||last; lg.textContent=o&&times.length?'O '+fmt(o.open)+'  H '+fmt(o.high)+'  L '+fmt(o.low)+'  C '+fmt(o.close):'';
      if(show){cd.style.top=(y+10)+'px';cd.style.width=chart.priceScale('right').width()+'px';cd.style.background=last.close>=last.open?'#1c9c72':'#c9465a';const p=n=>String(n).padStart(2,'0');cd.textContent=(left>=3600?Math.floor(left/3600)+':':'')+p(Math.floor(left%3600/60))+':'+p(left%60);}
      z.style.bottom=(chart.timeScale().height()+56)+'px';
      DRender();
      requestAnimationFrame(frame);
    }
    load();
    </script></body></html>
    """ }
}
