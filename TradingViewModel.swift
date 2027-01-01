import Foundation
import Combine
import UserNotifications

@MainActor
final class TradingViewModel: ObservableObject {
    @Published var selectedTimeframe = Timeframe(rawValue: UserDefaults.standard.string(forKey: "timeframe") ?? "") ?? .m30 {
        didSet { UserDefaults.standard.set(selectedTimeframe.rawValue, forKey: "timeframe") }
    }
    @Published var chartCandles: [Candle] = []
    @Published var m30Candles: [Candle] = []
    @Published var h1Candles: [Candle] = []
    var m5Candles: [Candle] = []
    @Published var zones: [Zone] = []
    @Published var signals: [Signal] = []
    @Published var rsiValues: [Double] = []
    @Published var currentRSI: Double = 50
    @Published var newsSafe: Bool = true
    @Published var statusMessage: String = ""
    @Published var isLoading: Bool = false
    @Published var isDemoMode: Bool = false
    @Published var livePrice: Double = 0
    @Published var lastTickTime: Int64 = 0
    @Published var isRealtimeConnected: Bool = false
    @Published var secondsToCandleClose: Int = 0
    @Published var feedSource: String = "—"

    private var engine = SNRZEngine()
    private let confirm = SNRZConfirmationEngine()
    private let market = MarketDataService()
    private let news = NewsService()
    private var newsEvents: [NewsEvent] = []
    private var lastNewsAt = Date.distantPast

    /// VIP هەموویان دەبینێت؛ ئاسایی تەنها ٢ سیگنالی یەکەمی هەر ڕۆژێک
    var visibleSignals: [Signal] {
        if Discipline.locked { return [] }
        if UserDefaults.standard.bool(forKey: "isVIP") { return signals }
        var count: [Date: Int] = [:]
        let free = signals.sorted { $0.time < $1.time }.filter { s in
            let day = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: Double(s.time) / 1000))
            count[day, default: 0] += 1
            return count[day, default: 0] <= 2
        }
        return free.reversed()
    }

    private func updateNewsSafety() {
        let symbol = UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD"
        let relevant = newsEvents.filter { symbol.contains($0.currency) || $0.currency == "USD" }
        newsSafe = !confirm.requireNews || confirm.isNewsSafe(now: Date(), events: relevant)
    }

    private func refreshNews() async {
        if Date().timeIntervalSince(lastNewsAt) >= 600, let e = try? await news.fetchUpcomingNews() {
            newsEvents = e
            lastNewsAt = Date()
            scheduleNewsAlerts()
        }
        updateNewsSafety()
    }

    /// ئاگادارکردنەوە ٣٠ خولەک پێش هەواڵی گرنگ
    func scheduleNewsAlerts() {
        let center = UNUserNotificationCenter.current()
        let def = UserDefaults.standard
        center.removePendingNotificationRequests(withIdentifiers: def.stringArray(forKey: "newsIds") ?? [])
        def.removeObject(forKey: "newsIds")
        guard def.object(forKey: "newsAlert") as? Bool ?? true else { return }
        let symbol = def.string(forKey: "symbol") ?? "XAU/USD"
        var ids: [String] = []
        for e in newsEvents where e.isHighImpact && (symbol.contains(e.currency) || e.currency == "USD") {
            let wait = e.date.timeIntervalSinceNow - 1800
            guard wait > 1 else { continue }
            let c = UNMutableNotificationContent()
            c.title = L("هەواڵی گرنگ دوای ٣٠ خولەک")
            c.body = "\(e.currency) · \(e.title)"
            c.sound = .default
            let id = "news-\(Int(e.date.timeIntervalSince1970))-\(e.currency)-\(e.title)"
            ids.append(id)
            center.add(UNNotificationRequest(identifier: id, content: c,
                                             trigger: UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)))
        }
        def.set(ids, forKey: "newsIds")
    }

    private var candleCache: [Timeframe: [Candle]] = [:]
    private var wsManager: WebSocketManager?
    private var tickTimer: Timer?
    private var restTimer: Timer?
    private var isPaused = false
    private var hasStarted = false

    private var wsConnected = false
    private var lastWSTickAt: Date?
    private var lastLoadedAt: Date?
    private var lastManualReloadAt: Date?
    private var apiBackoffUntil: Date?
    private var lastHeartbeatAt = Date.distantPast
    private var lastConnectAt = Date.distantPast
    private var lastPricePollAt = Date.distantPast
    private var fetchingTimeframes: Set<Timeframe> = []
    private var simMomentum: Double = 0
    private var lastDemoBasePrice: Double = 4335.0

    func start() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        guard !hasStarted else { return }
        hasStarted = true
        startTimers()
        Task { await bootstrap(force: false) }
    }

    func reload() {
        if let last = lastManualReloadAt, Date().timeIntervalSince(last) < 2.0 { return }
        lastManualReloadAt = Date()
        Task { await bootstrap(force: true) }
    }

    func resumeLiveFeed() {
        isPaused = false
        startTimers()
        if !isDemoMode {
            reconnectWebSocketIfNeeded()
        }
        Task { await gentleRefreshIfNeeded() }
    }

    func pauseLiveFeed() {
        isPaused = true
        stopTimers()
        wsManager?.disconnect()
        wsManager = nil
        wsConnected = false
    }

    private func notifyIfNew(_ sig: Signal?) {
        guard let s = sig, !isDemoMode, !Discipline.locked else { return }
        let last = Int64(UserDefaults.standard.integer(forKey: "lastNotified"))
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        guard s.time > last, now - s.time < 900_000 else { return }
        UserDefaults.standard.set(Int(s.time), forKey: "lastNotified")
        let c = UNMutableNotificationContent()
        c.title = (s.isBuy ? "BUY " : "SELL ") + s.name
        c.body = String(format: "ENTRY %.2f  SL %.2f  TP %.2f", s.entry, s.sl, s.tp)
        c.sound = .default
        Voice.shared.play(s.isBuy ? "buy" : "sell")
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "\(s.time)", content: c, trigger: nil))
    }

    func selectTimeframe(_ tf: Timeframe) {
        guard tf != selectedTimeframe else { return }
        selectedTimeframe = tf
        updateCountdown()

        if let cached = candleCache[tf], cached.count > 20 {
            applyChartCandles(cached)
            updateStatusForCurrentTF()
            return
        }
        if tf == .m30, m30Candles.count > 20 {
            candleCache[.m30] = m30Candles
            applyChartCandles(m30Candles)
            updateStatusForCurrentTF()
            return
        }
        if tf == .h1, h1Candles.count > 20 {
            candleCache[.h1] = h1Candles
            applyChartCandles(h1Candles)
            updateStatusForCurrentTF()
            return
        }

        if !isDemoMode {
            // لە دۆخی Live دا هەرگیز داتای ساختە پیشان نادرێت
            chartCandles = []
            rsiValues = []
            statusMessage = "\(L("بارکردنی")) \(tf.displayName)..."
            Task { await fetchTimeframeIfPossible(tf) }
            return
        }

        let anchorPrice = livePrice > 0 ? livePrice : lastDemoBasePrice
        let synth = MarketDataService.generateDemoCandles(for: tf, endPrice: anchorPrice)
        candleCache[tf] = synth
        applyChartCandles(synth)
        updateStatusForCurrentTF()
    }

    private func applySettingsToEngines() {
        let def = UserDefaults.standard
        engine = SNRZEngine()
        engine.freshSig = def.object(forKey: "freshSig") as? Bool ?? true
        engine.useTrend = def.object(forKey: "useTrend") as? Bool ?? true
        engine.rejectEntry = def.object(forKey: "rejectSig") as? Bool ?? true
        confirm.requireRSI = def.object(forKey: "requireRSI") as? Bool ?? true
        confirm.requireMomentum = def.object(forKey: "requireMomentum") as? Bool ?? true
        confirm.requireNews = def.object(forKey: "requireNews") as? Bool ?? true
    }

    private func bootstrap(force: Bool) async {
        if !force, let last = lastLoadedAt, Date().timeIntervalSince(last) < 40, !chartCandles.isEmpty {
            return
        }

        isLoading = true
        statusMessage = L("داتا بار دەبێت...")
        applySettingsToEngines()

        let symbol = UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD"
        let apiKey = (UserDefaults.standard.string(forKey: "apiKey") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let forceDemo = UserDefaults.standard.bool(forKey: "demoMode")

        if forceDemo || apiKey.isEmpty {
            setupDemoMode(symbol: symbol)
            isLoading = false
            lastLoadedAt = Date()
            return
        }

        if let backoff = apiBackoffUntil, Date() < backoff, !chartCandles.isEmpty {
            if wsManager == nil { reconnectWebSocketIfNeeded() }
            isLoading = false
            return
        }

        do {
            async let m30Task = market.fetchCandles(symbol: symbol, interval: Timeframe.m30.twelveInterval)
            async let h1Task = market.fetchCandles(symbol: symbol, interval: Timeframe.h1.twelveInterval)
            let m30 = try await m30Task
            let h1 = try await h1Task
            m5Candles = try await market.fetchCandles(symbol: symbol, interval: Timeframe.m5.twelveInterval)

            apiBackoffUntil = nil
            // داتای کۆن (Demo یان symbol ی پێشوو) دەسڕدرێتەوە
            candleCache = [:]
            livePrice = 0
            lastTickTime = 0
            candleCache[.m30] = m30
            candleCache[.h1] = h1
            m30Candles = m30
            h1Candles = h1
            if livePrice == 0 { livePrice = m30.last?.close ?? h1.last?.close ?? 0 }
            if livePrice > 0 { lastDemoBasePrice = livePrice }

            if selectedTimeframe == .m30 {
                applyChartCandles(m30)
            } else if selectedTimeframe == .h1 {
                applyChartCandles(h1)
            } else if let cached = candleCache[selectedTimeframe], cached.count > 20 {
                applyChartCandles(cached)
            } else {
                if let fetched = try? await market.fetchCandles(symbol: symbol, interval: selectedTimeframe.twelveInterval) {
                    candleCache[selectedTimeframe] = fetched
                    applyChartCandles(fetched)
                } else {
                    chartCandles = []
                    rsiValues = []
                }
            }

            await refreshNews()
            isDemoMode = false
            isRealtimeConnected = true
            feedSource = "LIVE"
            updateStatusForCurrentTF()
            processSNRZ()

            reconnectWebSocketIfNeeded()
        } catch {
            if case MarketDataError.rateLimited = error {
                apiBackoffUntil = Date().addingTimeInterval(90)
            }
            if isDemoMode || m30Candles.isEmpty || h1Candles.isEmpty {
                setupDemoMode(symbol: symbol)
                statusMessage = "\(L("هەڵە")): \(error.localizedDescription) — Live Demo"
            } else {
                statusMessage = "Live (\(L("کۆن"))): \(error.localizedDescription)"
            }
            if wsManager == nil && !isDemoMode {
                reconnectWebSocketIfNeeded()
            }
        }
        lastLoadedAt = Date()
        isLoading = false
    }

    private func setupDemoMode(symbol: String) {
        let basePrice = livePrice > 0 ? livePrice : 4335.0
        lastDemoBasePrice = basePrice
        candleCache = [:]  // داتای symbol ی پێشوو دەسڕدرێتەوە
        let demoM30 = MarketDataService.generateDemoCandles(for: .m30, endPrice: basePrice)
        let demoH1 = MarketDataService.generateDemoCandles(for: .h1, endPrice: basePrice)
        candleCache[.m30] = demoM30
        candleCache[.h1] = demoH1
        m30Candles = demoM30
        h1Candles = demoH1

        let tf = selectedTimeframe
        if tf == .m30 {
            applyChartCandles(demoM30)
        } else if tf == .h1 {
            applyChartCandles(demoH1)
        } else if let cached = candleCache[tf], cached.count > 20 {
            applyChartCandles(cached)
        } else {
            let synth = MarketDataService.generateDemoCandles(for: tf, endPrice: basePrice)
            candleCache[tf] = synth
            applyChartCandles(synth)
        }

        livePrice = chartCandles.last?.close ?? basePrice
        lastTickTime = Int64(Date().timeIntervalSince1970 * 1000)
        newsSafe = true
        isDemoMode = true
        isRealtimeConnected = true
        feedSource = "DEMO LIVE"
        statusMessage = "Demo Live — \(symbol) · \(tf.displayName)"
        processSNRZ()
    }

    private func fetchTimeframeIfPossible(_ tf: Timeframe) async {
        guard !isDemoMode else { return }
        let symbol = UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD"
        let apiKey = (UserDefaults.standard.string(forKey: "apiKey") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty else { return }
        if let backoff = apiBackoffUntil, Date() < backoff { return }
        if fetchingTimeframes.contains(tf) { return }
        fetchingTimeframes.insert(tf)
        defer { fetchingTimeframes.remove(tf) }

        do {
            let fetched = try await market.fetchCandles(symbol: symbol, interval: tf.twelveInterval)
            apiBackoffUntil = nil
            guard selectedTimeframe == tf else {
                candleCache[tf] = fetched
                return
            }
            var adjusted = fetched
            if livePrice > 0, lastTickTime > 0,
               Int64(Date().timeIntervalSince1970 * 1000) - lastTickTime < 60_000 {
                adjusted = merging(price: livePrice, at: lastTickTime, into: fetched, tf: tf)
            }
            candleCache[tf] = adjusted
            applyChartCandles(adjusted)
            updateStatusForCurrentTF()
        } catch {
            if case MarketDataError.rateLimited = error {
                apiBackoffUntil = Date().addingTimeInterval(90)
                statusMessage = "\(tf.displayName) Live · \(L("سنووری API"))"
            }
        }
    }

    private func gentleRefreshIfNeeded() async {
        guard !isDemoMode, hasStarted else { return }
        if let backoff = apiBackoffUntil, Date() < backoff { return }
        let symbol = UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD"
        let apiKey = (UserDefaults.standard.string(forKey: "apiKey") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty else { return }

        if let last = lastLoadedAt, Date().timeIntervalSince(last) < 50 { return }
        do {
            async let m30Task = market.fetchCandles(symbol: symbol, interval: Timeframe.m30.twelveInterval)
            async let h1Task = market.fetchCandles(symbol: symbol, interval: Timeframe.h1.twelveInterval)
            let m30 = try await m30Task
            let h1 = try await h1Task
            m5Candles = try await market.fetchCandles(symbol: symbol, interval: Timeframe.m5.twelveInterval)
            apiBackoffUntil = nil
            mergeHistoryIntoCache(tf: .m30, fetched: m30)
            mergeHistoryIntoCache(tf: .h1, fetched: h1)
            m30Candles = candleCache[.m30] ?? m30
            h1Candles = candleCache[.h1] ?? h1
            lastLoadedAt = Date()
            processSNRZ()
            if selectedTimeframe != .m30 && selectedTimeframe != .h1 {
                await fetchTimeframeIfPossible(selectedTimeframe)
            }
        } catch {
            if case MarketDataError.rateLimited = error {
                apiBackoffUntil = Date().addingTimeInterval(90)
            }
        }
    }

    private func merging(price: Double, at timestampMs: Int64, into candles: [Candle], tf: Timeframe) -> [Candle] {
        var arr = candles
        guard let last = arr.last else { return arr }
        let stepMs = Int64(tf.seconds) * 1000
        // کاتی کاندڵی نوێ لە کاتی دوا کاندڵی API ـەوە دەژمێردرێت
        if timestampMs >= last.time + stepMs {
            let start = last.time + (timestampMs - last.time) / stepMs * stepMs
            arr.append(Candle(time: start, open: price, high: price, low: price, close: price))
            if arr.count > 1000 { arr.removeFirst(arr.count - 1000) }
        } else if timestampMs >= last.time {
            let i = arr.count - 1
            arr[i].high = max(arr[i].high, price)
            arr[i].low = min(arr[i].low, price)
            arr[i].close = price
        }
        return arr
    }

    private func mergeHistoryIntoCache(tf: Timeframe, fetched: [Candle]) {
        var adjusted = fetched
        if livePrice > 0, lastTickTime > 0,
           Int64(Date().timeIntervalSince1970 * 1000) - lastTickTime < 60_000 {
            adjusted = merging(price: livePrice, at: lastTickTime, into: fetched, tf: tf)
        }
        candleCache[tf] = adjusted
        if selectedTimeframe == tf {
            applyChartCandles(adjusted)
        }
    }

    private func applyChartCandles(_ candles: [Candle]) {
        chartCandles = candles
        candleCache[selectedTimeframe] = candles
        rsiValues = Indicators.rsi(candles: candles, period: 14)
        currentRSI = rsiValues.last ?? 50
        if let last = candles.last, livePrice == 0 {
            livePrice = last.close
        }
        updateCountdown()
    }

    private func updateStatusForCurrentTF() {
        let symbol = UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD"
        let tf = selectedTimeframe.displayName
        if isDemoMode {
            statusMessage = "Demo Live · \(symbol) · \(tf)"
        } else {
            statusMessage = "\(symbol) · \(tf)"
        }
    }

    private func reconnectWebSocketIfNeeded() {
        guard !isDemoMode else { return }
        let symbol = UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD"
        let apiKey = (UserDefaults.standard.string(forKey: "apiKey") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty, !apiKey.contains("-") else { return }

        lastConnectAt = Date()
        wsConnected = false
        wsManager?.disconnect()
        let manager = WebSocketManager(symbol: symbol, apiKey: apiKey)
        manager.onStateChange = { [weak self] connected in
            Task { @MainActor in
                guard let self = self else { return }
                self.wsConnected = connected
                if connected {
                    self.feedSource = "LIVE WS"
                    self.isRealtimeConnected = true
                } else if self.feedSource == "LIVE WS" {
                    self.feedSource = "LIVE SYNC"
                }
            }
        }
        manager.onTick = { [weak self] price, tsMs in
            Task { @MainActor in
                guard let self = self else { return }
                self.wsConnected = true
                self.lastWSTickAt = Date()
                self.feedSource = "LIVE WS"
                self.handleRealTick(price: price, timestampMs: tsMs)
            }
        }
        wsManager = manager
        manager.connect()
    }

    private func handleRealTick(price: Double, timestampMs: Int64) {
        let nowMs = timestampMs > 0 ? timestampMs : Int64(Date().timeIntervalSince1970 * 1000)
        applyTick(price: price, timestampMs: nowMs, source: .websocket)
        if !isDemoMode { BreakEven.check(price: price, signals: signals) { outcome($0) } }
    }

    private func startTimers() {
        stopTimers()

        let t1 = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.onTickTimer()
            }
        }
        RunLoop.main.add(t1, forMode: .common)
        tickTimer = t1

        let t2 = Timer(timeInterval: 15.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.onRestSyncTimer()
            }
        }
        RunLoop.main.add(t2, forMode: .common)
        restTimer = t2
    }

    private func stopTimers() {
        tickTimer?.invalidate()
        tickTimer = nil
        restTimer?.invalidate()
        restTimer = nil
    }

    private func onTickTimer() {
        guard !isPaused else { return }
        updateCountdown()

        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        if livePrice <= 0 {
            livePrice = chartCandles.last?.close ?? lastDemoBasePrice
        }

        if isDemoMode {
            generateSimulatedMicroTick(nowMs: nowMs)
        } else if (UserDefaults.standard.string(forKey: "apiKey") ?? "").contains("-") {
            pollOanda()
        } else {
            keepSocketAlive()
        }
    }

    private var isPollingOanda = false

    // هەر چرکەیەک نرخی نوێ لە OANDA
    private func pollOanda() {
        if let backoff = apiBackoffUntil, Date() < backoff { return }
        guard !isPollingOanda, Date().timeIntervalSince(lastPricePollAt) >= 1 else { return }
        isPollingOanda = true
        lastPricePollAt = Date()
        let symbol = UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD"
        Task {
            defer { isPollingOanda = false }
            do {
                let price = try await market.fetchLatestPrice(symbol: symbol)
                guard symbol == (UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD") else { return }
                feedSource = "LIVE"
                isRealtimeConnected = true
                applyTick(price: price, timestampMs: Int64(Date().timeIntervalSince1970 * 1000), source: .restPoll)
            } catch {
                apiBackoffUntil = Date().addingTimeInterval(10)
                feedSource = L("پەیوەندی پچڕا")
            }
        }
    }

    private func keepSocketAlive() {
        let now = Date()
        if now.timeIntervalSince(lastHeartbeatAt) >= 10 {
            lastHeartbeatAt = now
            wsManager?.sendHeartbeat()
        }
        let silent = now.timeIntervalSince(lastWSTickAt ?? .distantPast) > 60
        if (wsManager == nil || silent) && now.timeIntervalSince(lastConnectAt) > 60 {
            reconnectWebSocketIfNeeded()
        }
    }

    private func generateSimulatedMicroTick(nowMs: Int64) {
        let basePrice = livePrice > 0 ? livePrice : lastDemoBasePrice
        let scale = max(basePrice * 0.000015, 0.02)
        let vol = scale * 2.2

        simMomentum = simMomentum * 0.82 + Double.random(in: -1...1) * 0.45

        var reversion = 0.0
        if let last = chartCandles.last {
            reversion = (last.open - basePrice) * 0.035
        }

        let delta = (simMomentum + Double.random(in: -1...1) * 0.55) * vol + reversion
        let newPrice = max(basePrice + delta, 0.0001)
        applyTick(price: newPrice, timestampMs: nowMs, source: .demoSim)
    }

    private func onRestSyncTimer() async {
        guard !isPaused, !isDemoMode else { return }
        await refreshNews()
        if let backoff = apiBackoffUntil, Date() < backoff { return }
        let symbol = UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD"
        let apiKey = (UserDefaults.standard.string(forKey: "apiKey") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty else { return }

        let shouldRefreshHistory: Bool = {
            if let last = lastLoadedAt { return Date().timeIntervalSince(last) >= 300 }
            return true
        }()

        if shouldRefreshHistory {
            await gentleRefreshIfNeeded()
            return
        }

        let wsSilent = Date().timeIntervalSince(lastWSTickAt ?? .distantPast) > 15
        if wsSilent && Date().timeIntervalSince(lastPricePollAt) >= 29 {
            lastPricePollAt = Date()
            do {
                let price = try await market.fetchLatestPrice(symbol: symbol)
                apiBackoffUntil = nil
                let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
                feedSource = "LIVE SYNC"
                isRealtimeConnected = true
                applyTick(price: price, timestampMs: nowMs, source: .restPoll)
            } catch {
                if case MarketDataError.rateLimited = error {
                    apiBackoffUntil = Date().addingTimeInterval(90)
                }
            }
        }
    }

    private enum TickSource {
        case websocket
        case restPoll
        case demoSim
    }

    private func applyTick(price: Double, timestampMs: Int64, source: TickSource) {
        guard price > 0, price.isFinite else { return }
        livePrice = price
        lastTickTime = timestampMs

        var rolloverM30 = false
        var rolloverH1 = false

        var rolloverM5 = false
        if !isDemoMode, !m5Candles.isEmpty {
            let old = m5Candles.last?.time
            m5Candles = merging(price: price, at: timestampMs, into: m5Candles, tf: .m5)
            rolloverM5 = m5Candles.last?.time != old
        }

        var keys = Array(candleCache.keys)
        if !keys.contains(selectedTimeframe) { keys.append(selectedTimeframe) }

        for tf in keys {
            guard let old = candleCache[tf], !old.isEmpty else { continue }
            let arr = merging(price: price, at: timestampMs, into: old, tf: tf)
            if arr.last?.time != old.last?.time {
                if tf == .m30 { rolloverM30 = true }
                if tf == .h1 { rolloverH1 = true }
            }
            candleCache[tf] = arr
        }

        if let m30 = candleCache[.m30] { m30Candles = m30 }
        if let h1 = candleCache[.h1] { h1Candles = h1 }

        if let selected = candleCache[selectedTimeframe] {
            chartCandles = selected
            rsiValues = Indicators.rsi(candles: selected, period: 14)
            currentRSI = rsiValues.last ?? 50
        }

        updateCountdown()

        if rolloverM5 || rolloverM30 || rolloverH1 {
            processSNRZ()
        }
    }

    private func updateCountdown() {
        let period = Double(selectedTimeframe.seconds)
        guard period > 0 else { secondsToCandleClose = 0; return }
        let now = Date().timeIntervalSince1970
        let rem = period - now.truncatingRemainder(dividingBy: period)
        secondsToCandleClose = max(0, Int(ceil(rem)))
    }

    private func processSNRZ() {
        guard m30Candles.count > 25, h1Candles.count > 25 else { return }
        applySettingsToEngines()

        let m30 = Array(m30Candles.dropLast())
        let h1 = Array(h1Candles.dropLast())
        let m5 = isDemoMode ? [] : Array(m5Candles.dropLast())
        let a30 = Indicators.atr(candles: m30, period: 14)
        let a60 = Indicators.atr(candles: h1, period: 14)
        let a5 = Indicators.atr(candles: m5, period: 14)
        var i30 = 0, i60 = 0
        let r5 = Indicators.rsi(candles: m5, period: 14)
        var swH = Double.nan, swL = Double.nan
        var found: [Signal] = []
        switch UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD" {
        case "EUR/USD", "GBP/USD": engine.pipSize = 0.0001
        case "USD/JPY", "XAG/USD": engine.pipSize = 0.01
        case "BTC/USD": engine.pipSize = 1
        default: engine.pipSize = 0.1 // XAU: 100 پیپ = 10$
        }

        // zones are fed in time order, only after their candle has closed
        func advance(to t: Int64) {
            while true {
                let e60 = i60 < h1.count ? h1[i60].time + 3_600_000 : Int64.max
                let e30 = i30 < m30.count ? m30[i30].time + 1_800_000 : Int64.max
                if min(e60, e30) > t { break }
                if e60 <= e30 {
                    if a60[i60] > 0 { engine.feed(tf: "H1", candle: h1[i60], atr: a60[i60], allCandles: Array(h1.prefix(i60 + 1))) }
                    i60 += 1
                } else {
                    if a30[i30] > 0 { engine.feed(tf: "M30", candle: m30[i30], atr: a30[i30], allCandles: []) }
                    i30 += 1
                }
            }
        }

        for (i, c) in m5.enumerated() where a5[i] > 0 {
            advance(to: c.time + 300_000)
            if i >= 4 {
                let w = m5[(i - 4)...i].map { $0.close }
                if w[2] == w.max() { swH = w[2] }
                if w[2] == w.min() { swL = w[2] }
            }
            if let s = engine.onM5(candle: c, index: i, atr: a5[i], swingHigh: swH, swingLow: swL) {
                found.append(Signal(direction: s.direction, entry: s.entry, sl: s.sl, tp: s.tp,
                                    name: s.name, time: s.time, rsiAtSignal: r5[i], zTop: s.zTop, zBot: s.zBot))
            }
        }
        advance(to: Int64.max - 1)

        signals = found.sorted { $0.time > $1.time }
        zones = engine.visibleZones
        if !isDemoMode {
            HistoryStore.record(signals, symbol: UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD",
                                dataStart: m5Candles.first?.time ?? .max) { outcome($0) }
        }
        updateNewsSafety()
        if !isDemoMode, let price = m5Candles.last?.close { BreakEven.check(price: price, signals: signals) { outcome($0) } }
        if !isDemoMode { Telegram.sync(signals) { outcome($0) } }
        if newsSafe { notifyIfNew(visibleSignals.first) }
        if !isDemoMode, !Discipline.locked, UserDefaults.standard.bool(forKey: "isVIP"), let price = m5Candles.last?.close {
            Proximity.check(price: price, zones: zones, symbol: UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD")
        }
    }
}


extension TradingViewModel {
    /// 1 = TP, -1 = SL, 0 = چالاک. تەنها بۆ نیشاندانە، ستراتیژی ناگۆڕێت
    func outcome(_ s: Signal) -> Int {
        for c in (m5Candles.isEmpty ? m30Candles : m5Candles) where c.time > s.time {
            if s.isBuy ? c.low <= s.sl : c.high >= s.sl { return -1 }
            if s.isBuy ? c.high >= s.tp : c.low <= s.tp { return 1 }
        }
        return 0
    }
}
