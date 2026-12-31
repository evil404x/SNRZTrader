import Foundation

final class SNRZEngine {
    var ageDays: Double = 7
    var legM30: Double = 1.5
    var legH1: Double = 1.2
    var pbMin: Double = 0.3
    var brkPct: Double = 0.75
    var dupTol: Double = 0.3
    var maxTouch: Int = 3
    var slMult: Double = 0.25
    var rr: Double = 2.0
    var useTrend: Bool = true
    var freshSig: Bool = false
    var trLen: Int = 12

    var zones: [Zone] = []
    var trend: Int = 0
    var swH: Double = .nan
    var swL: Double = .nan
    var pos: Int = 0
    var pSL: Double = .nan
    var pTP: Double = .nan

    private var h1State = TFState()
    private var m30State = TFState()

    struct TFState {
        var d: Int = 1
        var extC: Double = .nan
        var xt: Double = .nan
        var xb: Double = .nan
        var xT: Int64 = 0
        var nt: Double = .nan
        var nb: Double = .nan
        var nT: Int64 = 0
        var hasN: Bool = false
    }

    // MARK: - 1) Zone state machine (بێ سیگنال)

    /// تەنها state machine ی زۆنەکان. هیچ سیگنالێک دروست ناکات،
    /// هیچ SL/TP چێک ناکات. دەبێت caller بە chronological بانگی بکات.
    func runEngine(tf: String, candle: Candle, atr: Double) {
        if tf == "H1" {
            processZones(tf: "H1", candle: candle, a: atr, state: &h1State)
        } else if tf == "M30" {
            processZones(tf: "M30", candle: candle, a: atr, state: &m30State)
        }
    }

    // MARK: - 2) SL/TP check (لەسەر M30 bar)

    /// ئەگەر پۆزیشنی کراوە هەبێت، چێک دەکات ئایا ئەم M30 bar
    /// SL/TP ی پێکاوە. لە hit دا `pos` دەگەڕێتەوە 0.
    func checkSLTP(candle: Candle) {
        guard pos != 0 else { return }
        let hitSL = pos == 1 ? candle.low <= pSL : candle.high >= pSL
        let hitTP = pos == 1 ? candle.high >= pTP : candle.low <= pTP
        if hitSL || hitTP { pos = 0 }
    }

    // MARK: - 3) Trend (chart TF = M30)

    /// Trend لەسەر M30 swing highs/lows — وەک Pine
    /// `ta.pivothigh(high, trLen, trLen)` لەسەر chart TF.
    func updateTrend(candles: [Candle]) {
        guard candles.count > trLen * 2 else { return }
        let idx = candles.count - trLen - 1
        if idx >= trLen {
            let seg = candles[(idx - trLen)...(idx + trLen)]
            let h = candles[idx].high
            let l = candles[idx].low
            if h == seg.map({ $0.high }).max() { swH = h }
            if l == seg.map({ $0.low }).min() { swL = l }
        }
        if let c = candles.last?.close {
            if !swH.isNaN && c > swH { trend = 1 }
            if !swL.isNaN && c < swL { trend = -1 }
        }
    }

    // MARK: - 4) Signal detection (لەسەر M30 bar)

    /// Signal detection لەسەر M30 bar.
    /// هەموو زۆنەکان (H1 + M30) چێک دەکات — وەک Pine `for z in zones`.
    /// `pos` / `pSL` / `pTP` نوێ دەکاتەوە کاتێک سیگنالێک دروست دەبێت.
    func detectSignal(candle: Candle, atr: Double) -> Signal? {
        // 1) Duplicate removal: M30 copy of H1 zone
        var i = zones.count - 1
        while i >= 0 {
            let z = zones[i]
            if z.tf == "M30" && z.state.rawValue >= 2 {
                for k in zones where k.tf == "H1" && k.state.rawValue >= 2
                    && !k.dead && k.dir == z.dir
                    && abs(k.top - z.top) < dupTol * atr
                    && abs(k.bot - z.bot) < dupTol * atr {
                    z.dead = true
                }
            }
            if z.dead {
                zones.remove(at: i)
                i -= 1
                continue
            }
            i -= 1
        }

        // 2) Walk zones — iterating backwards بۆ match Pine
        //    (کۆنترین زۆن دوایین جار چێک دەکرێت → ئەگەر چەند trigger بکەن،
        //     کۆنترینیان سیگنالەکە دەردەهێنێت — وەک Pine)
        var sig = 0
        var sl: Double = .nan
        var sigName = ""

        for z in zones.reversed() {
            let up = z.dir == 1
            let qualifies = z.state == .inverted || (freshSig && z.state == .valid)
            guard qualifies else { continue }

            let touched = z.away && (up ? candle.low <= z.top : candle.high >= z.bot)
            if touched {
                z.away = false
                z.touches += 1
                if z.touches == 1 { z.lvl = z.ext }

                let good = up
                    ? (candle.close > candle.open && candle.close > z.top)
                    : (candle.close < candle.open && candle.close < z.bot)

                if good && (z.respected || z.bos)
                    && (!useTrend || trend == z.dir) {
                    sig = z.dir
                    sl = up
                        ? min(z.bot, candle.low) - slMult * atr
                        : max(z.top, candle.high) + slMult * atr
                    sigName = z.name()
                }
                if z.touches >= maxTouch { z.dead = true }
            } else if up ? candle.low > z.top : candle.high < z.bot {
                z.away = true
            }
        }

        // 3) Signal emission — تەنها ئەگەر سیگنال هەبێت و پۆزیشن کراوە نییە
        guard sig != 0 && pos == 0 else { return nil }

        var tp: Double = .nan
        for z in zones where !z.dead && z.state.rawValue >= 2 && z.dir == -sig {
            if sig == 1 && z.bot > candle.close {
                tp = tp.isNaN ? z.bot : min(tp, z.bot)
            } else if sig == -1 && z.top < candle.close {
                tp = tp.isNaN ? z.top : max(tp, z.top)
            }
        }
        let risk = abs(candle.close - sl)
        if tp.isNaN || abs(tp - candle.close) >= risk {
            if tp.isNaN { tp = candle.close + Double(sig) * rr * risk }
            pos = sig
            pSL = sl
            pTP = tp
            return Signal(direction: sig, entry: candle.close,
                          sl: sl, tp: tp, name: sigName,
                          time: candle.time, rsiAtSignal: 0)
        }
        return nil
    }

    // MARK: - Zone state machine (private)

    private func processZones(tf: String, candle: Candle,
                              a: Double, state: inout TFState) {
        let t = candle.time
        let o = candle.open, h = candle.high
        let l = candle.low, c = candle.close
        let leg = tf == "H1" ? legH1 : legM30

        for z in zones where z.tf == tf && !z.dead {
            let up = z.dir == 1
            let out = up ? c < z.bot : c > z.top
            let back = up ? l <= z.top : h >= z.bot

            if Double(t - z.born) > ageDays * 86_400_000
                || (z.state.rawValue < 2 && out) {
                z.dead = true; continue
            }

            if z.state == .firstMove {
                let left = up ? z.ext > z.top : z.ext < z.bot
                if left && Double(z.dir) * (z.ext - c) >= pbMin * a
                    && Double(z.dir) * (c - o) < 0 {
                    if back { z.dead = true } else { z.state = .pullback }
                } else {
                    z.ext = up ? max(z.ext, c) : min(z.ext, c)
                }
                continue
            }
            if z.state == .pullback {
                if back { z.dead = true }
                else if Double(z.dir) * (c - z.ext) > 0 { z.state = .valid }
                continue
            }
            let total = up ? o - l : h - o
            let beyond = up ? min(z.bot, o) - l : h - max(z.top, o)
            if out && (up ? c < o : c > o) && total > 0 && beyond / total >= brkPct {
                if z.state == .valid {
                    z.dir = -z.dir
                    z.state = .inverted
                    z.away = false; z.touches = 0; z.bos = false
                    z.ext = z.dir == 1 ? h : l
                } else { z.dead = true }
                continue
            }
            if z.state == .valid && back && !out { z.respected = true }
            if z.state == .inverted {
                if z.touches == 0 { z.ext = up ? max(z.ext, h) : min(z.ext, l) }
                else if Double(z.dir) * (c - z.lvl) > 0 { z.bos = true }
            }
        }

        if state.extC.isNaN || Double(state.d) * (c - state.extC) > 0 {
            state.extC = c; state.xt = h; state.xb = l
            state.xT = t; state.hasN = false
        } else {
            if !state.hasN {
                state.nt = h; state.nb = l
                state.nT = t; state.hasN = true
            }
            if Double(state.d) * (state.extC - c) >= leg * a {
                let useX = (state.xt - state.xb) <= (state.nt - state.nb)
                let top = useX ? state.xt : state.nt
                let bot = useX ? state.xb : state.nb
                zones.append(Zone(top: top, bot: bot, dir: -state.d,
                                  state: .firstMove, ext: c,
                                  born: t, tf: tf))
                state.d = -state.d
                state.extC = c; state.xt = h; state.xb = l
                state.xT = t; state.hasN = false
            }
        }
    }
}
