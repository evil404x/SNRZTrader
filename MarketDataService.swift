import Foundation

enum MarketDataError: LocalizedError, Sendable {
    case missingAPIKey
    case rateLimited
    case apiError(String)
    case noData

    var errorDescription: String? {
        switch self {
        case .missingAPIKey: return "API Key دانەنراوە"
        case .rateLimited: return "سنووری API تەواو بووە — چاوەڕێ بکە"
        case .apiError(let msg): return msg
        case .noData: return "هیچ داتایەک وەرنەگیرا"
        }
    }
}

struct MarketDataService: Sendable {
    private let baseURL = "https://api.twelvedata.com"

    private func currentKey() -> String {
        (UserDefaults.standard.string(forKey: "apiKey") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func fetchCandles(symbol: String, interval: String,
                      outputsize: Int = 350) async throws -> [Candle] {
        let apiKey = currentKey()
        guard !apiKey.isEmpty else { throw MarketDataError.missingAPIKey }

        var comps = URLComponents(string: "\(baseURL)/time_series")!
        comps.queryItems = [
            .init(name: "symbol", value: symbol),
            .init(name: "interval", value: interval),
            .init(name: "outputsize", value: "\(outputsize)"),
            .init(name: "apikey", value: apiKey)
        ]

        let (data, response) = try await URLSession.shared.data(from: comps.url!)
        if let http = response as? HTTPURLResponse, http.statusCode == 429 {
            throw MarketDataError.rateLimited
        }

        let resp = try JSONDecoder().decode(TDResponse.self, from: data)
        if let status = resp.status?.lowercased(), status == "error" {
            let msg = resp.message ?? "هەڵەی API"
            if msg.lowercased().contains("credits") || msg.lowercased().contains("limit") {
                throw MarketDataError.rateLimited
            }
            throw MarketDataError.apiError(msg)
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

    func fetchLatestPrice(symbol: String) async throws -> Double {
        let apiKey = currentKey()
        guard !apiKey.isEmpty else { throw MarketDataError.missingAPIKey }

        var comps = URLComponents(string: "\(baseURL)/price")!
        comps.queryItems = [
            .init(name: "symbol", value: symbol),
            .init(name: "apikey", value: apiKey)
        ]
        let (data, response) = try await URLSession.shared.data(from: comps.url!)
        if let http = response as? HTTPURLResponse, http.statusCode == 429 {
            throw MarketDataError.rateLimited
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw MarketDataError.noData
        }
        if let status = json["status"] as? String, status.lowercased() == "error" {
            let msg = (json["message"] as? String) ?? ""
            if msg.lowercased().contains("credits") || msg.lowercased().contains("limit") {
                throw MarketDataError.rateLimited
            }
            throw MarketDataError.apiError(msg)
        }
        if let price = (json["price"] as? NSNumber)?.doubleValue {
            return price
        }
        throw MarketDataError.noData
    }
}

// ... (Demo data generators و TDResponse و TDValue وەک خۆیان بمێننەوە)
