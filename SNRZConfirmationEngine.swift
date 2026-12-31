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

    func isHTFAligned(baseTF: Timeframe, htfZoneDir: Int, signalDir: Int) -> Bool {
        return htfZoneDir == signalDir || htfZoneDir == 0
    }

    func confirm(signal: Signal, lowerTFCandle: Candle,
                 rsi: Double, htfDir: Int,
                 newsSafe: Bool) -> Bool {
        if requireNews && !newsSafe { return false }
        if requireRSI && !isRSIValid(rsi: rsi, direction: signal.direction) { return false }
        if requireMomentum && !isMomentumCandle(lowerTFCandle, direction: signal.direction) { return false }
        guard isHTFAligned(baseTF: .h1, htfZoneDir: htfDir, signalDir: signal.direction) else { return false }
        return true
    }
}
