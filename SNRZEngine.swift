
import Foundation

final class SNRZEngine {
    var ageDays: Double = 7
    var legM30: Double = 1.5
    var legH1: Double = 1.2
    var pbMin: Double = 0.3
    var brkPct: Double = 0.75
    var dupTol: Double = 0.3
    var maxTouch: Int = 2
    var slMult: Double = 0.25
    /// تارگێت هەمیشە ١٠٠ پیپە
    var tpPips: Double = 100
    var pipSize: Double = 0.1
    var useTrend: Bool = true
    var freshSig: Bool = false
    var trLen: Int = 12
    var nearTol: Double = 1.0
    var maxHeight: Double = 3.0
    var engBody: Double = 0.6

    var zones: [Zone] = []
    var trend: Int = 0
    var swH: Double = .nan
    var swL: Double = .nan
    var openSignals: [Signal] = []
    var rejectEntry = true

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
        var prev: Candle?
    }

    /// Zones: only closed H1 and M30 candles.
    func feed(tf: String, candle: Candle, atr: Double, allCandles: [Candle]) {
        if tf == "H1" {
            updateTrend(candles: allCandles)
            runEngine(tf: tf, candle: candle, a: atr, state: &h1State)
        } else {
            runEngine(tf: tf, candle: candle, a: atr, state: &m30State)
        }

        zones.removeAll { $0.dead }
    }

    var visibleZones: [Zone] {
        let valid = zones.filter { $0.state.rawValue >= 2 }

        return valid.filter { z in
            z.tf == "H1" || !valid.contains { k in
                k.tf == "H1" && k.dir == z.dir
                    && abs(k.top - z.top) < 0.5
                    && abs(k.bot - z.bot) < 0.5
            }
        }
    }

    /// M5 confirmation: touch -> rejection, or swing break -> pullback.
    func onM5(
        candle c: Candle,
        index: Int,
        atr: Double,
        swingHigh: Double,
        swingLow: Double
    ) -> Signal? {

        openSignals.removeAll { s in
            s.isBuy
                ? (c.low <= s.sl || c.high >= s.tp)
                : (c.high >= s.sl || c.low <= s.tp)
        }

        var result: Signal? = nil

        for z in visibleZones where freshSig || z.state == .inverted {
            let up = z.dir == 1

            if z.cs == 0 {
                if z.away && (up ? c.low <= z.top : c.high >= z.bot) {
                    z.away = false
                    z.touches += 1

                    if z.touches == 1 {
                        z.lvl = z.ext
                    }

                    if z.touches <= maxTouch {
                        z.cs = 1
                        z.t0 = index
                        z.worst = up ? c.low : c.high
                        z.key = up ? swingHigh : swingLow
                    } else {
                        z.note = "تەچ زۆرە"
                    }

                } else if up ? c.low > z.top : c.high < z.bot {
                    z.away = true
                }

                if z.cs == 0 {
                    continue
                }
            }

            z.worst = up ? min(z.worst, c.low) : max(z.worst, c.high)

            let failed = up
                ? c.close < z.bot - 0.5 * atr
                : c.close > z.top + 0.5 * atr

            if failed || index - z.t0 > 36 {
                z.cs = 0
                z.note = "کۆنفێرم نەبوو"
                continue
            }

            var how = "ڕیتێست"

            // Rejection within 30 minutes.
            let strong = up
                ? c.close > z.top
                    && c.close - c.low >= 0.6 * (c.high - c.low)
                : c.close < z.bot
                    && c.high - c.close >= 0.6 * (c.high - c.low)

            if rejectEntry && z.cs == 1 && index - z.t0 <= 6 && strong {
                how = "ڕیجێکت"

            } else if z.cs == 1 {
                let s = up ? swingHigh : swingLow

                if !s.isNaN && (z.key.isNaN || (up ? s < z.key : s > z.key)) {
                    z.key = s
                }

                if !z.key.isNaN
                    && (up
                        ? c.close > z.key && c.close > c.open
                        : c.close < z.key && c.close < c.open) {

                    z.brk = z.key
                    z.cs = 2
                }

                continue

            } else {
                if up ? c.close < z.brk - atr : c.close > z.brk + atr {
                    z.cs = 0
                    continue
                }

                let retest = up
                    ? (c.low <= z.brk + 0.2 * atr && c.close > z.brk)
                    : (c.high >= z.brk - 0.2 * atr && c.close < z.brk)

                if !retest {
                    continue
                }
            }

            z.cs = 0

            if useTrend && trend != z.dir {
                z.note = "دژی ترێند"
                continue
            }

            // Prevent duplicate signals in the same direction.
            if openSignals.contains(where: {
                $0.direction == z.dir && abs($0.entry - c.close) < atr
            }) {
                continue
            }

            let sl = (
                up ? min(z.worst, z.bot) : max(z.worst, z.top)
            ) - Double(z.dir) * 0.2 * atr

            let risk = abs(c.close - sl)
            let tp = c.close + Double(z.dir) * tpPips * pipSize

            var near = false

            for k in visibleZones where k.dir == -z.dir {
                let d = Double(z.dir) * ((up ? k.bot : k.top) - c.close)

                if d > 0 && d < risk {
                    near = true
                }
            }

            z.note = ""

            var signal = Signal(
                direction: z.dir,
                entry: c.close,
                sl: sl,
                tp: tp,
                name: z.name() + " + M5 " + how
                    + (near ? " ⚠️ زۆنی نزیک" : ""),
                time: c.time,
                rsiAtSignal: 0
            )

            signal.zTop = z.top
            signal.zBot = z.bot

            openSignals.append(signal)
            result = signal
        }

        return result
    }

    private func updateTrend(candles: [Candle]) {
        guard candles.count > trLen * 2 else {
            return
        }

        let idx = candles.count - trLen - 1

        if idx >= trLen {
            let seg = candles[(idx-trLen)...(idx+trLen)]
            let h = candles[idx].high
            let l = candles[idx].low

            if h == seg.map({ $0.high }).max() {
                swH = h
            }

            if l == seg.map({ $0.low }).min() {
                swL = l
            }
        }

        if let c = candles.last?.close {
            if !swH.isNaN && c > swH {
                trend = 1
            }

            if !swL.isNaN && c < swL {
                trend = -1
            }
        }
    }

    private func runEngine(
        tf: String,
        candle: Candle,
        a: Double,
        state: inout TFState
    ) {
        let t = candle.time
        let o = candle.open
        let h = candle.high
        let l = candle.low
        let c = candle.close
        let leg = tf == "H1" ? legH1 : legM30

        for z in zones where z.tf == tf && !z.dead {
            let up = z.dir == 1
            let out = up ? c < z.bot : c > z.top
            let back = up ? l <= z.top : h >= z.bot

            if Double(t - z.born) > ageDays * 86_400_000
                || (z.state.rawValue < 2 && out) {
                z.dead = true
                continue
            }

            // First movement and pullback.
            if z.state == .firstMove {
                let left = up ? z.ext > z.top : z.ext < z.bot

                if left
                    && Double(z.dir) * (z.ext - c) >= pbMin * a
                    && Double(z.dir) * (c - o) < 0 {

                    if back {
                        z.dead = true
                    } else {
                        z.firstMoveSize = abs(
                            z.ext - (z.moveStart.isNaN ? z.bot : z.moveStart)
                        )

                        z.state = .pullback
                    }

                } else {
                    z.ext = up ? max(z.ext, c) : min(z.ext, c)
                }

                continue
            }

            // Second movement.
            if z.state == .pullback {
                if back {
                    z.dead = true

                } else if Double(z.dir) * (c - z.ext) > 0 {
                    let secondMoveSize = abs(c - z.ext)

                    // At least one of the two movements must be large enough.
                    guard max(z.firstMoveSize, secondMoveSize) >= leg * a else {
                        z.dead = true
                        continue
                    }

                    z.state = .valid
                    combine(z, a: a)
                }

                continue
            }

            // Breakout measurement: ignore the opposite wick.
            // Bullish: body + upper wick.
            // Bearish: body + lower wick.
            let breakUp = !up

            let total = breakUp
                ? max(0, h - o)
                : max(0, o - l)

            let beyond = breakUp
                ? max(0, h - max(z.top, o))
                : max(0, min(z.bot, o) - l)

            if out
                && (breakUp ? c > o : c < o)
                && total > 0
                && beyond / total >= brkPct {

                // Respect must happen before inversion.
                if z.state == .valid && z.respected {
                    z.dir = -z.dir
                    z.state = .inverted
                    z.away = false
                    z.touches = 0
                    z.bos = false
                    z.cs = 0
                    z.ext = z.dir == 1 ? h : l

                } else {
                    z.dead = true
                }

                continue
            }

            if z.state == .valid && back && !out {
                z.respected = true
            }

            if z.state == .inverted {
                if z.touches == 0 {
                    z.ext = up ? max(z.ext, h) : min(z.ext, l)
                } else if Double(z.dir) * (c - z.lvl) > 0 {
                    z.bos = true
                }
            }
        }

        // Swing zone creation.
        if state.extC.isNaN || Double(state.d) * (c - state.extC) > 0 {
            state.extC = c
            state.xt = h
            state.xb = l
            state.xT = t
            state.hasN = false

        } else {
            if !state.hasN {
                state.nt = h
                state.nb = l
                state.nT = t
                state.hasN = true
            }

            if Double(state.d) * (state.extC - c) >= leg * a {
                let useX = (state.xt - state.xb) <= (state.nt - state.nb)

                let top = useX ? state.xt : state.nt
                let bot = useX ? state.xb : state.nb

                // Swing support/resistance takes priority over engulfing.
                for e in zones where
                    e.tf == tf
                    && e.kind == "ENG"
                    && e.state.rawValue < 2
                    && e.bot <= top
                    && e.top >= bot {
                    e.dead = true
                }

                zones.append(
                    Zone(
                        top: top,
                        bot: bot,
                        dir: -state.d,
                        state: .firstMove,
                        ext: c,
                        born: t,
                        tf: tf
                    )
                )

                zones[zones.count - 1].from = useX ? state.xT : state.nT
                zones[zones.count - 1].moveStart = c

                state.d = -state.d
                state.extC = c
                state.xt = h
                state.xb = l
                state.xT = t
                state.hasN = false
            }
        }

        // Engulfing zone: only when no nearby S/R zone exists.
        if let p = state.prev, abs(c - o) >= engBody * a {
            let bull = c > o
                && p.close < p.open
                && c > p.open
                && o <= p.close + 0.05 * a

            let bear = c < o
                && p.close > p.open
                && c < p.open
                && o >= p.close - 0.05 * a

            // Use the smaller candle and include its full wick range.
            let s = h - l <= p.high - p.low ? candle : p

            if (bull || bear)
                && !zones.contains(where: {
                    !$0.dead
                    && $0.tf == tf
                    && $0.bot <= s.high
                    && $0.top >= s.low
                }) {

                let z = Zone(
                    top: s.high,
                    bot: s.low,
                    dir: bull ? 1 : -1,
                    state: .firstMove,
                    ext: c,
                    born: t,
                    tf: tf
                )

                z.kind = "ENG"
                z.from = s.time
                z.moveStart = c
                zones.append(z)
            }
        }

        state.prev = candle
    }

    /// Combine S+R, R+R and S+S with the nearest previous zone.
    private func combine(_ z: Zone, a: Double) {
        guard z.kind.isEmpty else {
            return
        }

        func gap(_ k: Zone) -> Double {
            max(0, max(k.bot, z.bot) - min(k.top, z.top))
        }

        let near = zones.filter { k in
            k !== z
                && !k.dead
                && k.tf == z.tf
                && k.kind.isEmpty
                && k.state != .inverted
                && gap(k) <= nearTol * a
                && max(k.top, z.top) - min(k.bot, z.bot) <= maxHeight * a
        }

        guard let k = near.min(by: { gap($0) < gap($1) }) else {
            return
        }

        var top = max(z.top, k.top)
        var bot = min(z.bot, k.bot)

        if k.dir == z.dir {
            // Same direction: S+S or R+R.
            let x = z.dir == 1 ? z.bot : z.top
            let y = z.dir == 1 ? k.bot : k.top

            if abs(x - y) >= 0.1 * a {
                top = max(x, y)
                bot = min(x, y)
            }

            z.kind = z.dir == 1 ? "S+S" : "R+R"

        } else {
            z.kind = "S+R"
        }

        z.top = top
        z.bot = bot
        z.from = min(z.from, k.from)
        k.dead = true
    }
}
