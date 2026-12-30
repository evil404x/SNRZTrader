import Foundation

final class MarketDataService {
    private let apiKey = "df0fd8d73eb44931a4c09490b4b24464"
    private let baseURL = "https://api.twelvedata.com"

    func fetchCandles(symbol: String, interval: String,
                      outputsize: Int = 200) async throws -> [Candle] {
        var comps = URLComponents(string: "\(baseURL)/time_series")!
        comps.queryItems = [
            .init(name: "symbol", value: symbol),
            .init(name: "interval", value: interval),
            .init(name: "outputsize", value: "\(outputsize)"),
            .init(name: "apikey", value: apiKey)
        ]
        let (data, _) = try await URLSession.shared.data(from: comps.url!)
        let resp = try JSONDecoder().decode(TDResponse.self, from: data)
        return resp.values.compactMap { v in
            guard let t = Int64(v.datetime) else { return nil }
            return Candle(time: t * 1000,
                          open: Double(v.open) ?? 0,
                          high: Double(v.high) ?? 0,
                          low: Double(v.low) ?? 0,
                          close: Double(v.close) ?? 0)
        }.reversed()
    }
}

private struct TDResponse: Codable {
    let values: [TDValue]
}
private struct TDValue: Codable {
    let datetime: String
    let open: String, high: String, low: String, close: String
}