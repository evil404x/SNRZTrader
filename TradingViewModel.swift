private func processSNRZ() {
    guard m30Candles.count > 25, h1Candles.count > 25 else { return }
    applySettingsToEngines()

    let confirmedM30 = m30Candles.count > 1 ? Array(m30Candles.dropLast()) : m30Candles
    let confirmedH1 = h1Candles.count > 1 ? Array(h1Candles.dropLast()) : h1Candles

    let m30ATR = Indicators.atr(candles: confirmedM30, period: 14)
    let h1ATR = Indicators.atr(candles: confirmedH1, period: 14)
    let m30RSI = Indicators.rsi(candles: confirmedM30, period: 14)

    var h1Idx = 0
    var rawSignals: [Signal] = []
    var confirmedSignals: [Signal] = []

    // Chronological replay — وەک Pine:
    // هەر M30 bar: H1 بارەکانی نوێ feed دەکرێن، پاشان M30،
    // پاشان trend، SL/TP، signal detection.
    for i in 0..<confirmedM30.count {
        let mc = confirmedM30[i]

        // 1) H1 bars کە تا ئەم M30 bar تەواو بوون
        while h1Idx < confirmedH1.count && confirmedH1[h1Idx].time <= mc.time {
            let hc = confirmedH1[h1Idx]
            if h1ATR[h1Idx] > 0 {
                engine.runEngine(tf: "H1", candle: hc, atr: h1ATR[h1Idx])
            }
            h1Idx += 1
        }

        // 2) M30 zone state machine
        if m30ATR[i] > 0 {
            engine.runEngine(tf: "M30", candle: mc, atr: m30ATR[i])
        }

        // 3) Trend لەسەر chart TF (M30) — وەک Pine
        engine.updateTrend(candles: Array(confirmedM30.prefix(i + 1)))

        // 4) SL/TP check لەسەر M30 bar
        engine.checkSLTP(candle: mc)

        // 5) Signal detection لەسەر M30 bar (هەموو زۆنەکان)
        if let sig = engine.detectSignal(candle: mc, atr: m30ATR[i]) {
            rawSignals.append(sig)
            let rsi = m30RSI[i]
            if confirm.confirm(signal: sig, lowerTFCandle: mc, rsi: rsi,
                               newsSafe: newsSafe) {
                confirmedSignals.append(Signal(
                    direction: sig.direction, entry: sig.entry,
                    sl: sig.sl, tp: sig.tp, name: sig.name,
                    time: sig.time, rsiAtSignal: rsi
                ))
            }
        }
    }

    confirmedSignals.sort { $0.time > $1.time }
    if isDemoMode && confirmedSignals.isEmpty && !rawSignals.isEmpty {
        confirmedSignals = rawSignals.suffix(3).reversed().map { s in
            Signal(direction: s.direction, entry: s.entry, sl: s.sl,
                   tp: s.tp, name: s.name + " (Demo)",
                   time: s.time, rsiAtSignal: m30RSI.last ?? 50)
        }
    }
    signals = confirmedSignals
    zones = engine.zones
}
