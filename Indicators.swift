import Foundation

enum Indicators {

    static func atr(candles: [Candle], period: Int = 14) -> [Double] {
        var result = Array(repeating: 0.0, count: candles.count)
        guard candles.count > period else { return result }
        var trs: [Double] = []
        for i in 1..<candles.count {
            let c = candles[i], p = candles[i-1]
            let tr = max(c.high - c.low,
                         max(abs(c.high - p.close), abs(c.low - p.close)))
            trs.append(tr)
        }
        var firstATR = trs.prefix(period).reduce(0, +) / Double(period)
        result[period] = firstATR
        for i in (period+1)..<candles.count {
            firstATR = (firstATR * Double(period-1) + trs[i-1]) / Double(period)
            result[i] = firstATR
        }
        return result
    }

    static func rsi(candles: [Candle], period: Int = 14) -> [Double] {
        var result = Array(repeating: 50.0, count: candles.count)
        guard candles.count > period else { return result }
        var gains = 0.0, losses = 0.0
        for i in 1...period {
            let d = candles[i].close - candles[i-1].close
            if d > 0 { gains += d } else { losses -= d }
        }
        var avgGain = gains / Double(period)
        var avgLoss = losses / Double(period)
        result[period] = avgLoss == 0 ? 100 : 100 - (100 / (1 + avgGain / avgLoss))
        for i in (period+1)..<candles.count {
            let d = candles[i].close - candles[i-1].close
            let g = max(d, 0), l = max(-d, 0)
            avgGain = (avgGain * Double(period-1) + g) / Double(period)
            avgLoss = (avgLoss * Double(period-1) + l) / Double(period)
            result[i] = avgLoss == 0 ? 100 : 100 - (100 / (1 + avgGain / avgLoss))
        }
        return result
    }

    static func isMomentum(_ c: Candle, direction: Int) -> Bool {
        guard c.range > 0 else { return false }
        let bodyRatio = c.body / c.range
        if direction == 1 {
            return c.close > c.open && c.upperWick <= c.body * 0.15 && bodyRatio >= 0.65
        } else {
            return c.close < c.open && c.lowerWick <= c.body * 0.15 && bodyRatio >= 0.65
        }
    }
}