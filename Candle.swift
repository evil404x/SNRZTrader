import Foundation

struct Candle: Identifiable, Equatable {
    let id = UUID()
    let time: Int64
    let open: Double
    let high: Double
    let low: Double
    let close: Double
    var atr: Double = 0

    var isBullish: Bool { close >= open }
    var body: Double { abs(close - open) }
    var range: Double { high - low }
    var upperWick: Double { high - max(open, close) }
    var lowerWick: Double { min(open, close) - low }
}