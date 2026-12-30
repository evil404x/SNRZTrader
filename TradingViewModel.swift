import Foundation
import Combine

@MainActor
final class TradingViewModel: ObservableObject {
    @Published var m30Candles: [Candle] = []
    @Published var h1Candles: [Candle] = []
    @Published var zones: [Zone] = []
    @Published var signals: [Signal] = []
    @Published var currentRSI: Double = 50
    @Published var newsSafe: Bool = true

    private let engine = SNRZEngine()
    private let confirm = SNRZConfirmationEngine()
    private let market = MarketDataService()
    private let news = NewsService()
    private var newsEvents: [NewsEvent] = []

    func start() {
        Task { await bootstrap() }
    }

    private func bootstrap() async {
        do {
            async let m30 = market.fetchCandles(symbol: "XAU/USD", interval: "30min")
            async let h1 = market.fetchCandles(symbol: "XAU/USD", interval: "1h")
            async let newsList = news.fetchUpcomingNews()

            m30Candles = try await m30
            h1Candles = try await h1
            newsEvents = try await newsList
            newsSafe = confirm.isNewsSafe(now: Date(), events: newsEvents)

            processCandles()
        } catch {
            print("Error: \(error)")
        }
    }

    private func processCandles() {
        let m30ATR = Indicators.atr(candles: m30Candles, period: 14)
        let h1ATR = Indicators.atr(candles: h1Candles, period: 14)
        let m30RSI = Indicators.rsi(candles: m30Candles, period: 14)

        for (i, c) in h1Candles.enumerated() {
            _ = engine.onCandle(tf: "60", candle: c,
                                atr: h1ATR[i], allCandles: Array(h1Candles.prefix(i+1)))
        }
        for (i, c) in m30Candles.enumerated() {
            if let sig = engine.onCandle(tf: "30", candle: c,
                                          atr: m30ATR[i],
                                          allCandles: Array(m30Candles.prefix(i+1))) {
                let rsi = m30RSI[i]
                let htfDir = engine.trend
                if confirm.confirm(signal: sig, lowerTFCandle: c,
                                    rsi: rsi, htfDir: htfDir,
                                    newsSafe: newsSafe) {
                    let confirmed = Signal(direction: sig.direction,
                                            entry: sig.entry, sl: sig.sl,
                                            tp: sig.tp, name: sig.name,
                                            time: sig.time, rsiAtSignal: rsi)
                    signals.insert(confirmed, at: 0)
                }
            }
        }

        zones = engine.zones
        if let last = m30RSI.last { currentRSI = last }
    }
}