import Foundation

final class SNRZConfirmationEngine {
    let highImpactNews = ["FOMC", "NFP", "CPI", "PPI", "PMI", "Unemployment Claims"]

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
        guard newsSafe else { return false }
        guard isRSIValid(rsi: rsi, direction: signal.direction) else { return false }
        guard isMomentumCandle(lowerTFCandle, direction: signal.direction) else { return false }
        guard isHTFAligned(baseTF: .h1, htfZoneDir: htfDir,
                           signalDir: signal.direction) else { return false }
        return true
    }
}