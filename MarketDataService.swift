import Foundation

enum MarketDataError: LocalizedError {
    case missingAPIKey
    case apiError(String)
    case noData

    var errorDescription: String? {
        switch self {
        case .missingAPIKey: return "API Key دانەنراوە"
        case .apiError(let msg): return msg
        case .noData: return "هیچ داتایەک وەرنەگیرا"
        }
    }
}

final class MarketDataService {
    private let baseURL = "https://api.twelvedata.com"

    func fetchCandles(symbol: String, interval: String,
                      outputsize: Int = 350) async throws -> [Candle] {
        let apiKey = (UserDefaults.standard.string(forKey: "apiKey") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty else { throw MarketDataError.missingAPIKey }

        var comps = URLComponents(string: "\(baseURL)/time_series")!
        comps.queryItems = [
            .init(name: "symbol", value: symbol),
            .init(name: "interval", value: interval),
            .init(name: "outputsize", value: "\(outputsize)"),
            .init(name: "apikey", value: apiKey)
        ]

        let (data, _) = try await URLSession.shared.data(from: comps.url!)
        let resp = try JSONDecoder().decode(TDResponse.self, from: data)

        if let status = resp.status, status == "error" {
            throw MarketDataError.apiError(resp.message ?? "هەڵەی API")
        }

        guard let values = resp.values, !values.isEmpty else {
            throw MarketDataError.noData
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"

        let dayFormatter = DateFormatter()
        dayFormatter.locale = Locale(identifier: "en_US_POSIX")
        dayFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        dayFormatter.dateFormat = "yyyy-MM-dd"

        let candles: [Candle] = values.compactMap { v in
            let date = formatter.date(from: v.datetime) ?? dayFormatter.date(from: v.datetime)
            guard let d = date else { return nil }
            let ms = Int64(d.timeIntervalSince1970 * 1000)
            return Candle(
                time: ms,
                open: Double(v.open) ?? 0,
                high: Double(v.high) ?? 0,
                low: Double(v.low) ?? 0,
                close: Double(v.close) ?? 0
            )
        }.sorted { $0.time < $1.time }

        guard candles.count >= 25 else { throw MarketDataError.noData }
        return candles
    }

    // MARK: - Demo Data

    static func generateDemoData() -> (m30: [Candle], h1: [Candle]) {
        let m30 = generateDemoCandles(for: .m30)
        let h1 = generateDemoCandles(for: .h1)
        return (m30, h1)
    }

    static func generateDemoCandles(for tf: Timeframe) -> [Candle] {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let stepMs = Int64(tf.seconds) * 1000
        let count = 360
        let basePrice = 4335.0
        var seed: UInt64 = UInt64(tf.seconds) &* 987654321 &+ 42424242

        func rand() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double((seed >> 33) & 0xFFFFFF) / Double(0xFFFFFF) - 0.5
        }

        let scale: Double
        switch tf {
        case .m1: scale = 0.35
        case .m5: scale = 0.55
        case .m15: scale = 0.8
        case .m30: scale = 1.0
        case .h1: scale = 1.8
        case .h4: scale = 3.5
        case .d1: scale = 7.0
        case .w1: scale = 12.0
        }

        var candles: [Candle] = []
        for i in 0..<count {
            let t = now - Int64(count - i) * stepMs
            let trend = 26.0 * sin(Double(i) * 0.032) + 12.0 * sin(Double(i) * 0.011)
            let mid = basePrice + trend * scale
            let open = mid + rand() * 0.8 * scale

            if i % 18 == 5 {
                let dir: Double = sin(Double(i) * 0.032) >= 0 ? 1 : -1
                let body = (2.2 + abs(rand()) * 1.5) * scale
                let close = open + dir * body
                let high = max(open, close) + body * 0.04
                let low = min(open, close) - body * 0.04
                candles.append(Candle(time: t, open: open, high: high, low: low, close: close))
            } else {
                let body = ((rand() * 1.4) + (sin(Double(i) * 0.05) > 0 ? 0.8 : -0.8)) * scale
                let close = open + body
                let wickUp = (0.25 + abs(rand()) * 0.7) * scale
                let wickDn = (0.25 + abs(rand()) * 0.7) * scale
                let high = max(open, close) + wickUp
                let low = min(open, close) - wickDn
                candles.append(Candle(time: t, open: open, high: high, low: low, close: close))
            }
        }
        return candles
    }
}

private struct TDResponse: Codable {
    let values: [TDValue]?
    let status: String?
    let message: String?
}

private struct TDValue: Codable {
    let datetime: String
    let open: String, high: String, low: String, close: String
}
