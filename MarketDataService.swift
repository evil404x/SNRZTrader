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
                      outputsize: Int = 250) async throws -> [Candle] {
        let apiKey = UserDefaults.standard.string(forKey: "apiKey") ?? ""
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw MarketDataError.missingAPIKey
        }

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

        guard candles.count >= 20 else { throw MarketDataError.noData }
        return candles
    }

    /// داتای نموونەیی (Demo) بۆ ئەوەی چارت و زۆنەکان بەبێ API Key کار بکەن
    static func generateDemoData() -> (m30: [Candle], h1: [Candle]) {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        var m30: [Candle] = []
        var h1: [Candle] = []
        let basePrice = 4320.0

        var seed: UInt64 = 987654321
        func rand() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let v = Double((seed >> 33) & 0xFFFFFF) / Double(0xFFFFFF)
            return v - 0.5
        }

        for i in 0..<320 {
            let t = now - Int64(320 - i) * 1800_000
            let phase = Double(i) / 320.0
            let wave = sin(phase * .pi * 10) * 24.0 + sin(phase * .pi * 24) * 8.0
            let drift = sin(phase * .pi * 4) * 30.0
            let mid = basePrice + wave + drift
            let open = mid + rand() * 2.0
            let close = mid + (sin(phase * .pi * 20) > 0 ? 3.5 : -3.5) + rand() * 1.5
            let high = max(open, close) + abs(rand()) * 3.0 + 1.0
            let low = min(open, close) - abs(rand()) * 3.0 - 1.0
            m30.append(Candle(time: t, open: open, high: high, low: low, close: close))
        }

        for i in 0..<180 {
            let t = now - Int64(180 - i) * 3600_000
            let phase = Double(i) / 180.0
            let wave = sin(phase * .pi * 10) * 30.0 + sin(phase * .pi * 22) * 10.0
            let drift = sin(phase * .pi * 4) * 32.0
            let mid = basePrice + wave + drift
            let open = mid + rand() * 3.0
            let close = mid + (sin(phase * .pi * 18) > 0 ? 5.0 : -5.0) + rand() * 2.0
            let high = max(open, close) + abs(rand()) * 5.0 + 2.0
            let low = min(open, close) - abs(rand()) * 5.0 - 2.0
            h1.append(Candle(time: t, open: open, high: high, low: low, close: close))
        }

        return (m30, h1)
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
