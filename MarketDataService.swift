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
        Self.cleanKey(UserDefaults.standard.string(forKey: "apiKey") ?? "")
    }

    // بۆشایی، پیتی نادیار (وەک RTL mark) و وشەی Bearer لادەبات
    static func cleanKey(_ raw: String) -> String {
        let noBearer = raw.replacingOccurrences(of: "Bearer ", with: "", options: .caseInsensitive)
        return String(String.UnicodeScalarView(noBearer.unicodeScalars.filter { (33...126).contains($0.value) }))
    }

    func fetchCandles(symbol: String, interval: String,
                      outputsize: Int = 350) async throws -> [Candle] {
        let apiKey = currentKey()
        guard !apiKey.isEmpty else { throw MarketDataError.missingAPIKey }
        if apiKey.contains("-") {
            let c = try await oandaCandles(symbol, Self.oandaTF[interval] ?? "M30", outputsize, apiKey)
            guard c.count >= 20 else { throw MarketDataError.noData }
            return c
        }

        var comps = URLComponents(string: "\(baseURL)/time_series")!
        comps.queryItems = [
            .init(name: "symbol", value: symbol),
            .init(name: "interval", value: interval),
            .init(name: "outputsize", value: "\(outputsize)"),
            .init(name: "timezone", value: "UTC"),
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
        if apiKey.contains("-") {
            guard let last = try await oandaCandles(symbol, "S5", 1, apiKey).last else { throw MarketDataError.noData }
            return last.close
        }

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
        // TwelveData نرخ وەک String دەنێرێت
        if let text = json["price"] as? String, let price = Double(text) {
            return price
        }
        if let price = (json["price"] as? NSNumber)?.doubleValue {
            return price
        }
        throw MarketDataError.noData
    }

    // MARK: - OANDA (practice token)

    private static let oandaTF = ["1min": "M1", "5min": "M5", "15min": "M15", "30min": "M30",
                                  "1h": "H1", "4h": "H4", "1day": "D", "1week": "W"]

    private struct OandaResponse: Decodable {
        struct Item: Decodable {
            struct Mid: Decodable { let o, h, l, c: String }
            let time: String
            let mid: Mid
        }
        let candles: [Item]
    }

    private func oandaCandles(_ symbol: String, _ granularity: String, _ count: Int, _ token: String) async throws -> [Candle] {
        let instrument = symbol.uppercased().replacingOccurrences(of: "/", with: "_")
        // Account ID (101-001-1234567-001) Token نییە
        if token.range(of: #"^\d{3}-\d{3}-\d+-\d{3}$"#, options: .regularExpression) != nil {
            throw MarketDataError.apiError("ئەمە Account IDـە، نەک API Token")
        }

        // Demo و Real سێرڤەری جیایان هەیە: هەردووکیان تاقی دەکرێنەوە
        var hosts = ["api-fxpractice.oanda.com", "api-fxtrade.oanda.com"]
        if UserDefaults.standard.string(forKey: "oandaHost") == hosts[1] { hosts.reverse() }

        var data = Data()
        var code = 0
        for host in hosts {
            guard let url = URL(string: "https://\(host)/v3/instruments/\(instrument)/candles?granularity=\(granularity)&count=\(count)&price=M") else {
                throw MarketDataError.noData
            }
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("UNIX", forHTTPHeaderField: "Accept-Datetime-Format")
            let (body, response) = try await URLSession.shared.data(for: request)
            data = body
            code = (response as? HTTPURLResponse)?.statusCode ?? 0
            if code != 401 && code != 403 {
                if code == 200 { UserDefaults.standard.set(host, forKey: "oandaHost") }
                break
            }
        }
        if code == 401 || code == 403 {
            let hint: String
            if token.range(of: #"^\d{3}-\d{3}-\d+-\d{3}$"#, options: .regularExpression) != nil {
                hint = "ئەمە ژمارەی هەژمارە (Account ID)ە، Token نییە"
            } else if token.range(of: "^[0-9a-fA-F]{32}-[0-9a-fA-F]{32}$", options: .regularExpression) == nil {
                hint = "شێوەی Token تەواو نییە (\(token.count) پیت، دەبێت 65 بێت)"
            } else {
                hint = "OANDA Tokenەکەی ڕەتکردەوە: Tokenێکی نوێ دروست بکە"
            }
            throw MarketDataError.apiError("OANDA HTTP \(code): \(hint)")
        }
        if code == 429 { throw MarketDataError.rateLimited }
        guard code == 200 else { throw MarketDataError.apiError("OANDA HTTP \(code)") }
        return try JSONDecoder().decode(OandaResponse.self, from: data).candles.compactMap { item in
            guard let t = Double(item.time), let o = Double(item.mid.o), let h = Double(item.mid.h),
                  let l = Double(item.mid.l), let c = Double(item.mid.c) else { return nil }
            return Candle(time: Int64(t) * 1000, open: o, high: h, low: l, close: c)
        }
    }

    // MARK: - Demo Data

    static func generateDemoData() -> (m30: [Candle], h1: [Candle]) {
        (generateDemoCandles(for: .m30), generateDemoCandles(for: .h1))
    }

    static func generateDemoCandles(
        for tf: Timeframe,
        endTimeMs: Int64? = nil,
        endPrice: Double? = nil,
        count: Int = 360
    ) -> [Candle] {
        let nowMs = endTimeMs ?? Int64(Date().timeIntervalSince1970 * 1000)
        let stepMs = Int64(tf.seconds) * 1000
        let basePrice = endPrice ?? 4335.0
        var seed: UInt64 = UInt64(tf.seconds) &* 987654321 &+ UInt64(abs(nowMs % 1_000_000)) &+ 42424242

        func rand() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double((seed >> 33) & 0xFFFFFF) / Double(0xFFFFFF) - 0.5
        }

        let scale: Double
        switch tf {
        case .m1: scale = 0.30
        case .m5: scale = 0.55
        case .m15: scale = 0.8
        case .m30: scale = 1.0
        case .h1: scale = 1.8
        case .h4: scale = 3.5
        case .d1: scale = 7.0
        case .w1: scale = 12.0
        }

        let lastBucket = (nowMs / stepMs) * stepMs
        var temp: [Candle] = []
        temp.reserveCapacity(count)
        var price = basePrice

        for i in 0..<count {
            let bucketTime = lastBucket - Int64(count - 1 - i) * stepMs
            let phase = Double(i) / Double(max(count - 1, 1))
            let open = price
            let bodyMove = rand() * 2.2 * scale + (sin(phase * .pi * 16) >= 0 ? 0.6 : -0.6) * scale
            let close = open + bodyMove
            let wickUp = (0.2 + abs(rand()) * 0.8) * scale
            let wickDn = (0.2 + abs(rand()) * 0.8) * scale
            let high = max(open, close) + wickUp
            let low = min(open, close) - wickDn
            temp.append(Candle(time: bucketTime, open: open, high: high, low: low, close: close))
            price = close
        }

        var candles: [Candle] = []
        if let lastClose = temp.last?.close {
            let delta = basePrice - lastClose
            candles = temp.map { c in
                Candle(
                    time: c.time,
                    open: c.open + delta,
                    high: c.high + delta,
                    low: c.low + delta,
                    close: c.close + delta
                )
            }
        } else {
            candles = temp
        }

        if !candles.isEmpty {
            let last = candles.removeLast()
            let open = last.open
            let close = basePrice
            let high = max(last.high, max(open, close)) + 0.15 * scale
            let low = min(last.low, min(open, close)) - 0.15 * scale
            candles.append(Candle(time: lastBucket, open: open, high: high, low: low, close: close))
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
