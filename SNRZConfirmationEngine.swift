import Foundation

final class SNRZConfirmationEngine {
    let highImpactNews = ["FOMC", "NFP", "CPI", "PPI", "PMI", "Unemployment Claims"]

    var requireRSI: Bool = true
    var requireMomentum: Bool = true
    var requireNews: Bool = true

    func isRSIValid(rsi: Double, direction: Int) -> Bool {
        return direction == 1 ? rsi <= 40 : rsi >= 60
    }

    func isMomentumCandle(_ c: Candle, direction: Int) -> Bool {
        return Indicators.isMomentum(c, direction: direction)
    }

    func isNewsSafe(now: Date, events: [NewsEvent]) -> Bool {
        for e in events where e.isHighImpact {
            if abs(e.date.timeIntervalSince(now)) < 7200 { return false }
        }
        return true
    }

    /// Trend filter لە SNRZEngine.detectSignal ـەوە جێبەجێ کراوە
    /// (useTrend). لێرە دووبارە چێک ناکرێت — نەک بۆ ئەوەی
    /// useTrend=false کار بکات، نەک بۆ ئەوەی trend=0 سیگنال ڕەت نەکاتەوە.
    func confirm(signal: Signal, lowerTFCandle: Candle,
                 rsi: Double, newsSafe: Bool) -> Bool {
        if requireNews && !newsSafe { return false }
        if requireRSI && !isRSIValid(rsi: rsi, direction: signal.direction) { return false }
        if requireMomentum && !isMomentumCandle(lowerTFCandle, direction: signal.direction) { return false }
        return true
    }
}
