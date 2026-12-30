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
    @Published var statusMessage: String = ""
    @Published var isLoading: Bool = false
    @Published var isDemoMode: Bool = false

    private var engine = SNRZEngine()
    private let confirm = SNRZConfirmationEngine()
    private let market = MarketDataService()
    private let news = NewsService()
    private var newsEvents: [NewsEvent] = []

    func start() {
        Task { await bootstrap() }
    }

    func reload() {
        Task { await bootstrap() }
    }

    private func bootstrap() async {
        isLoading = true
        statusMessage = "داتا بار دەبێت..."
        signals = []
        zones = []
        engine = SNRZEngine()

        let symbol = UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD"
        let apiKey = (UserDefaults.standard.string(forKey: "apiKey") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let forceDemo = UserDefaults.standard.bool(forKey: "demoMode")

        if forceDemo || apiKey.isEmpty {
            let demo = MarketDataService.generateDemoData()
            m30Candles = demo.m30
            h1Candles = demo.h1
            isDemoMode = true
            statusMessage = "داتای نموونەیی (Demo) — بۆ داتای ڕاستەقینە لە ڕێکخستن API Key دابنێ"
            newsSafe = true
            processCandles()
            isLoading = false
            return
        }

        do {
            async let m30 = market.fetchCandles(symbol: symbol, interval: "30min")
            async let h1 = market.fetchCandles(symbol: symbol, interval: "1h")
            async let newsList = news.fetchUpcomingNews()

            m30Candles = try await m30
            h1Candles = try await h1
            newsEvents = try await newsList
            newsSafe = confirm.isNewsSafe(now: Date(), events: newsEvents)
            isDemoMode = false
            statusMessage = "داتای ڕاستەقینە: \(symbol)"
            processCandles()
        } catch {
            // ئەگەر API Key هەڵە بوو یان ئینتەرنێت نەبوو، داتای Demo پیشان بدە
            let demo = MarketDataService.generateDemoData()
            m30Candles = demo.m30
            h1Candles = demo.h1
            isDemoMode = true
            newsSafe = true
            statusMessage = "هەڵە: \(error.localizedDescription) — داتای Demo پیشان دەدرێت"
            processCandles()
        }
        isLoading = false
    }

    private func processCandles() {
        guard m30Candles.count > 20, h1Candles.count > 20 else { return }

        let m30ATR = Indicators.atr(candles: m30Candles, period: 14)
        let h1ATR = Indicators.atr(candles: h1Candles, period: 14)
        let m30RSI = Indicators.rsi(candles: m30Candles, period: 14)

        for (i, c) in h1Candles.enumerated() where h1ATR[i] > 0 {
            _ = engine.onCandle(tf: "60", candle: c,
                                atr: h1ATR[i],
                                allCandles: Array(h1Candles.prefix(i + 1)))
        }

        for (i, c) in m30Candles.enumerated() where m30ATR[i] > 0 {
            if let sig = engine.onCandle(tf: "30", candle: c,
                                          atr: m30ATR[i],
                                          allCandles: Array(m30Candles.prefix(i + 1))) {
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
