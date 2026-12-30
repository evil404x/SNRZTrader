import Foundation
import Combine

@MainActor
final class TradingViewModel: ObservableObject {
    @Published var selectedTimeframe: Timeframe = .m30
    @Published var chartCandles: [Candle] = []
    @Published var m30Candles: [Candle] = []
    @Published var h1Candles: [Candle] = []
    @Published var zones: [Zone] = []
    @Published var signals: [Signal] = []
    @Published var rsiValues: [Double] = []
    @Published var currentRSI: Double = 50
    @Published var newsSafe: Bool = true
    @Published var statusMessage: String = ""
    @Published var isLoading: Bool = false
    @Published var isDemoMode: Bool = false
    @Published var lastPrice: Double = 0

    private var engine = SNRZEngine()
    private let confirm = SNRZConfirmationEngine()
    private let market = MarketDataService()
    private let news = NewsService()
    private var newsEvents: [NewsEvent] = []

    private var candleCache: [Timeframe: [Candle]] = [:]
    private var lastLoadedAt: Date?
    private var lastManualReloadAt: Date?
    private var hasStarted = false

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        Task { await loadAll(force: false) }
    }

    func reload() {
        if let last = lastManualReloadAt, Date().timeIntervalSince(last) < 10 {
            statusMessage = "تکایە ١٠ چرکە چاوەڕێ بکە پێش نوێکردنەوەی دیکە (سنووری API)"
            return
        }
        lastManualReloadAt = Date()
        Task { await loadAll(force: true) }
    }

    func selectTimeframe(_ tf: Timeframe) {
        guard tf != selectedTimeframe else { return }
        selectedTimeframe = tf

        if let cached = candleCache[tf], cached.count > 25 {
            applyChartCandles(cached)
            if isDemoMode {
                statusMessage = "داتای نموونەیی (Demo) — \(tf.displayName)"
            } else {
                statusMessage = "داتای کاشکراو: \(tf.displayName)"
            }
            return
        }

        if tf == .m30 && m30Candles.count > 25 {
            candleCache[.m30] = m30Candles
            applyChartCandles(m30Candles)
            return
        }
        if tf == .h1 && h1Candles.count > 25 {
            candleCache[.h1] = h1Candles
            applyChartCandles(h1Candles)
            return
        }

        Task { await loadSingleTimeframe(tf) }
    }

    private func applySettingsToEngines() {
        let def = UserDefaults.standard
        engine = SNRZEngine()
        engine.freshSig = def.object(forKey: "freshSig") as? Bool ?? true
        engine.useTrend = def.object(forKey: "useTrend") as? Bool ?? true
        confirm.requireRSI = def.object(forKey: "requireRSI") as? Bool ?? true
        confirm.requireMomentum = def.object(forKey: "requireMomentum") as? Bool ?? true
        confirm.requireNews = def.object(forKey: "requireNews") as? Bool ?? true
    }

    private func loadAll(force: Bool) async {
        if !force, let last = lastLoadedAt, Date().timeIntervalSince(last) < 45, !chartCandles.isEmpty {
            return
        }

        isLoading = true
        statusMessage = "داتا بار دەبێت..."
        applySettingsToEngines()

        let symbol = UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD"
        let apiKey = (UserDefaults.standard.string(forKey: "apiKey") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let forceDemo = UserDefaults.standard.bool(forKey: "demoMode")

        if forceDemo || apiKey.isEmpty {
            setupDemo(tf: selectedTimeframe)
            isLoading = false
            lastLoadedAt = Date()
            return
        }

        do {
            async let m30Task = market.fetchCandles(symbol: symbol, interval: Timeframe.m30.twelveInterval)
            async let h1Task = market.fetchCandles(symbol: symbol, interval: Timeframe.h1.twelveInterval)

            let m30 = try await m30Task
            let h1 = try await h1Task

            m30Candles = m30
            h1Candles = h1
            candleCache[.m30] = m30
            candleCache[.h1] = h1

            // ئەگەر تایم فرەیمی هەڵبژێردراو M30 یان H1 بێت، دووبارە داواکاری ناکەین
            if selectedTimeframe == .m30 {
                applyChartCandles(m30)
            } else if selectedTimeframe == .h1 {
                applyChartCandles(h1)
            } else if let cached = candleCache[selectedTimeframe], cached.count > 25 {
                applyChartCandles(cached)
            } else {
                let other = try await market.fetchCandles(
                    symbol: symbol,
                    interval: selectedTimeframe.twelveInterval
                )
                candleCache[selectedTimeframe] = other
                applyChartCandles(other)
            }

            newsEvents = (try? await news.fetchUpcomingNews()) ?? []
            newsSafe = confirm.requireNews
                ? confirm.isNewsSafe(now: Date(), events: newsEvents)
                : true
            isDemoMode = false
            statusMessage = "داتای ڕاستەقینە: \(symbol) · \(selectedTimeframe.displayName)"
            processSNRZ()
        } catch {
            if m30Candles.isEmpty || h1Candles.isEmpty {
                setupDemo(tf: selectedTimeframe)
                statusMessage = "هەڵە: \(error.localizedDescription) — داتای Demo پیشان دەدرێت"
            } else {
                // داتای کۆن لەناو نەبەرە
                statusMessage = "هێڵەکانی API: \(error.localizedDescription) — داتای پێشوو پارێزراوە"
            }
        }
        lastLoadedAt = Date()
        isLoading = false
    }

    private func loadSingleTimeframe(_ tf: Timeframe) async {
        let symbol = UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD"
        let apiKey = (UserDefaults.standard.string(forKey: "apiKey") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let forceDemo = UserDefaults.standard.bool(forKey: "demoMode")

        if forceDemo || apiKey.isEmpty || isDemoMode {
            let demo = MarketDataService.generateDemoCandles(for: tf)
            candleCache[tf] = demo
            applyChartCandles(demo)
            statusMessage = "داتای نموونەیی (Demo) — \(tf.displayName)"
            return
        }

        isLoading = true
        statusMessage = "بارکردنی \(tf.displayName)..."
        do {
            let data = try await market.fetchCandles(symbol: symbol, interval: tf.twelveInterval)
            candleCache[tf] = data
            applyChartCandles(data)
            statusMessage = "داتای ڕاستەقینە: \(symbol) · \(tf.displayName)"
        } catch {
            if !chartCandles.isEmpty {
                statusMessage = "هەڵەی API بۆ \(tf.displayName): \(error.localizedDescription) — چارتەکە نەگۆڕدرا"
            } else {
                let demo = MarketDataService.generateDemoCandles(for: tf)
                candleCache[tf] = demo
                applyChartCandles(demo)
                statusMessage = "داتای Demo — \(tf.displayName)"
            }
        }
        isLoading = false
    }

    private func setupDemo(tf: Timeframe) {
        let demoM30 = MarketDataService.generateDemoCandles(for: .m30)
        let demoH1 = MarketDataService.generateDemoCandles(for: .h1)
        m30Candles = demoM30
        h1Candles = demoH1
        candleCache[.m30] = demoM30
        candleCache[.h1] = demoH1

        let chart: [Candle]
        if tf == .m30 {
            chart = demoM30
        } else if tf == .h1 {
            chart = demoH1
        } else {
            chart = MarketDataService.generateDemoCandles(for: tf)
            candleCache[tf] = chart
        }
        applyChartCandles(chart)
        newsSafe = true
        isDemoMode = true
        statusMessage = "داتای نموونەیی (Demo) — لە ڕێکخستن API Key دابنێ"
        processSNRZ()
    }

    private func applyChartCandles(_ candles: [Candle]) {
        chartCandles = candles
        rsiValues = Indicators.rsi(candles: candles, period: 14)
        currentRSI = rsiValues.last ?? 50
        lastPrice = candles.last?.close ?? 0
    }

    private func processSNRZ() {
        guard m30Candles.count > 25, h1Candles.count > 25 else { return }

        let m30ATR = Indicators.atr(candles: m30Candles, period: 14)
        let h1ATR = Indicators.atr(candles: h1Candles, period: 14)
        let m30RSI = Indicators.rsi(candles: m30Candles, period: 14)

        for (i, c) in h1Candles.enumerated() where h1ATR[i] > 0 {
            _ = engine.onCandle(
                tf: "60",
                candle: c,
                atr: h1ATR[i],
                allCandles: Array(h1Candles.prefix(i + 1))
            )
        }

        var rawSignals: [Signal] = []
        var confirmedSignals: [Signal] = []

        for (i, c) in m30Candles.enumerated() where m30ATR[i] > 0 {
            if let sig = engine.onCandle(
                tf: "30",
                candle: c,
                atr: m30ATR[i],
                allCandles: Array(m30Candles.prefix(i + 1))
            ) {
                rawSignals.append(sig)
                let rsi = m30RSI[i]
                let htfDir = engine.trend

                if confirm.confirm(
                    signal: sig,
                    lowerTFCandle: c,
                    rsi: rsi,
                    htfDir: htfDir,
                    newsSafe: newsSafe
                ) {
                    confirmedSignals.append(Signal(
                        direction: sig.direction,
                        entry: sig.entry,
                        sl: sig.sl,
                        tp: sig.tp,
                        name: sig.name,
                        time: sig.time,
                        rsiAtSignal: rsi
                    ))
                }
            }
        }

        confirmedSignals.sort { $0.time > $1.time }

        if isDemoMode && confirmedSignals.isEmpty && !rawSignals.isEmpty {
            confirmedSignals = rawSignals.suffix(3).reversed().map { s in
                Signal(
                    direction: s.direction,
                    entry: s.entry,
                    sl: s.sl,
                    tp: s.tp,
                    name: s.name + " (Demo)",
                    time: s.time,
                    rsiAtSignal: m30RSI.last ?? 50
                )
            }
        }

        signals = confirmedSignals
        zones = engine.zones
    }
}
