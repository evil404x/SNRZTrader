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
                      outputsize: Int = 300) async throws -> [Candle] {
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

        guard candles.count >= 25 else { throw MarketDataError.noData }
        return candles
    }

    static func generateDemoData() -> (m30: [Candle], h1: [Candle]) {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let basePrice = 4335.0
        var seed: UInt64 = 42424242

        func rand() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double((seed >> 33) & 0xFFFFFF) / Double(0xFFFFFF) - 0.5
        }

        // M30: 360 کاندڵ
        var m30: [Candle] = []
        for i in 0..<360 {
            let t = now - Int64(360 - i) * 1800_000
            let trend = 26.0 * sin(Double(i) * 0.032) + 12.0 * sin(Double(i) * 0.011)
            let mid = basePrice + trend
            let open = mid + rand() * 0.8

            // هەر 18 کاندڵ جارێک کاندڵی مۆمێنتەم دروست بکە
            if i % 18 == 5 {
                let dir: Double = sin(Double(i) * 0.032) >= 0 ? 1 : -1
                let body = 2.2 + abs(rand()) * 1.5
                let close = open + dir * body
                let high = max(open, close) + body * 0.04
                let low = min(open, close) - body * 0.04
                m30.append(Candle(time: t, open: open, high: high, low: low, close: close))
            } else {
                let body = (rand() * 1.4) + (sin(Double(i) * 0.05) > 0 ? 0.8 : -0.8)
                let close = open + body
                let wickUp = 0.25 + abs(rand()) * 0.7
                let wickDn = 0.25 + abs(rand()) * 0.7
                let high = max(open, close) + wickUp
                let low = min(open, close) - wickDn
                m30.append(Candle(time: t, open: open, high: high, low: low, close: close))
            }
        }

        // H1: 200 کاندڵ
        var h1: [Candle] = []
        for i in 0..<200 {
            let t = now - Int64(200 - i) * 3600_000
            let trend = 34.0 * sin(Double(i) * 0.055) + 14.0 * sin(Double(i) * 0.02)
            let mid = basePrice + trend
            let open = mid + rand() * 1.5

            if i % 14 == 4 {
                let dir: Double = sin(Double(i) * 0.055) >= 0 ? 1 : -1
                let body = 4.0 + abs(rand()) * 2.0
                let close = open + dir * body
                let high = max(open, close) + body * 0.04
                let low = min(open, close) - body * 0.04
                h1.append(Candle(time: t, open: open, high: high, low: low, close: close))
            } else {
                let body = rand() * 3.0 + (sin(Double(i) * 0.07) > 0 ? 1.5 : -1.5)
                let close = open + body
                let high = max(open, close) + 0.8 + abs(rand()) * 1.8
                let low = min(open, close) - 0.8 - abs(rand()) * 1.8
                h1.append(Candle(time: t, open: open, high: high, low: low, close: close))
            }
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
