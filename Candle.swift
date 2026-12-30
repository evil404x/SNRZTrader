import Foundation

struct Candle: Identifiable, Equatable {
    var id: Int64 { time }
    let time: Int64
    let open: Double
    var high: Double
    var low: Double
    var close: Double
    var atr: Double = 0

    var isBullish: Bool { close >= open }
    var body: Double { abs(close - open) }
    var range: Double { high - low }
    var upperWick: Double { high - max(open, close) }
    var lowerWick: Double { min(open, close) - low }
}
