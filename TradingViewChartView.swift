import SwiftUI
import LightweightCharts

// UIViewRepresentable خۆی جۆرێکی بە ناوی LayoutOptions هەیە،
// بۆیە لە دەرەوەی struct ـەکە ناوێکی تر بە جۆرەکەی پاکێجەکە دەدەین.
private typealias ChartLayoutOptions = LayoutOptions

// MARK: - TradingView Lightweight Charts Wrapper

@MainActor
private struct TVChartViewRepresentable: UIViewRepresentable {
    let candles: [Candle]
    let signals: [Signal]
    let timeframe: Timeframe

    func makeUIView(context: Context) -> LightweightCharts {
        let chart = LightweightCharts()

        // ✅ LayoutOptions ی پاکێجەکە (نەک یەکەی SwiftUI)
        var layout = ChartLayoutOptions()
        layout.background = .solid(color: "#000000")
        layout.textColor = "#9CA3AF"
        layout.attributionLogo = true
        layout.fontSize = 11

        // Price Scale
        var rightScale = PriceScaleOptions()
        rightScale.borderColor = "rgba(255,255,255,0.1)"
        rightScale.borderVisible = true

        // Time Scale
        var timeScale = TimeScaleOptions()
        timeScale.borderColor = "rgba(255,255,255,0.1)"
        timeScale.borderVisible = true
        timeScale.timeVisible = true
        timeScale.secondsVisible = false
        timeScale.rightOffset = 6
        timeScale.minBarSpacing = 2

        var chartOptions = ChartOptions()
        chartOptions.layout = layout
        chartOptions.rightPriceScale = rightScale
        chartOptions.timeScale = timeScale
        chartOptions.crosshair = CrosshairOptions(mode: .normal)
        chartOptions.grid = GridOptions(
            verticalLines: GridLineOptions(color: "rgba(255,255,255,0.06)"),
            horizontalLines: GridLineOptions(color: "rgba(255,255,255,0.06)")
        )

        chart.applyOptions(options: chartOptions)

        // Candlestick series (سپی / شین بەپێی PDF)
        var candleOptions = CandlestickSeriesOptions()
        candleOptions.upColor = "#FFFFFF"
        candleOptions.downColor = "#3B82F6"
        candleOptions.borderUpColor = "#FFFFFF"
        candleOptions.borderDownColor = "#3B82F6"
        candleOptions.wickUpColor = "#FFFFFF"
        candleOptions.wickDownColor = "#3B82F6"

        let series = chart.addCandlestickSeries(options: candleOptions)

        // ✅ Markers Plugin بە APIـی نوێ
        let markersPlugin = series.createMarkersPlugin(
            data: [],
            options: SeriesMarkersOptions(active: true, autoScale: true)
        )

        context.coordinator.chart = chart
        context.coordinator.candleSeries = series
        context.coordinator.markersPlugin = markersPlugin

        context.coordinator.update(candles: candles, signals: signals, timeframe: timeframe)

        return chart
    }

    func updateUIView(_ uiView: LightweightCharts, context: Context) {
        context.coordinator.update(candles: candles, signals: signals, timeframe: timeframe)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    @MainActor
    final class Coordinator {
        var chart: LightweightCharts?
        var candleSeries: CandlestickSeries?
        // ✅ جۆری جێنەریکی SeriesMarkersPlugin
        var markersPlugin: SeriesMarkersPlugin<CandlestickSeries>?

        private var shownCandles: [Candle] = []
        private var shownTimeframe: Timeframe?
        private var shownPrecision: Double = 0
        private var shownSignals: [Signal] = []
        private var lastSignalTime: Int64 = 0

        private var slPriceLine: PriceLine?
        private var tpPriceLine: PriceLine?
        private var entryPriceLine: PriceLine?

        /// Lightweight Charts کات بە UTC پیشان دەدات، بۆیە کاتی ناوخۆ زیاد دەکەین
        private func chartTime(_ ms: Int64) -> Time {
            let date = Date(timeIntervalSince1970: Double(ms) / 1000)
            return .utc(timestamp: Double(ms / 1000) + Double(TimeZone.current.secondsFromGMT(for: date)))
        }

        private func bar(_ c: Candle) -> CandlestickData {
            CandlestickData(time: chartTime(c.time), open: c.open, high: c.high, low: c.low, close: c.close)
        }

        func update(candles: [Candle], signals: [Signal], timeframe: Timeframe) {
            guard let chart = chart, let series = candleSeries, let markers = markersPlugin else { return }
            guard let last = candles.last else {
                if !shownCandles.isEmpty {
                    series.setData(data: [CandlestickData]())
                    shownCandles = []
                    shownTimeframe = nil
                }
                return
            }

            let precision: Double = last.close < 20 ? 5 : 2
            if precision != shownPrecision {
                var options = CandlestickSeriesOptions()
                options.priceFormat = .builtIn(BuiltInPriceFormat(
                    type: .price, precision: precision, minMove: precision == 5 ? 0.00001 : 0.01))
                series.applyOptions(options: options)
                shownPrecision = precision
            }

            // تەنها دوا کاندڵ گۆڕاوە یان یەک کاندڵی نوێ زیاد بووە → update (بێ لەرزین)
            let n = shownCandles.count
            let sameHistory = timeframe == shownTimeframe && n > 0
                && (candles.count == n || candles.count == n + 1)
                && candles.first == shownCandles.first
                && candles.prefix(n - 1).elementsEqual(shownCandles.prefix(n - 1))

            if sameHistory {
                for c in candles.suffix(candles.count - n + 1) {
                    series.update(bar: bar(c))
                }
            } else {
                series.setData(data: candles.map { bar($0) })
                if timeframe != shownTimeframe {
                    let count = Double(candles.count)
                    let visible = Double(timeframe.defaultVisibleBars)
                    chart.timeScale().setVisibleLogicalRange(
                        range: FromToRange(from: count - visible, to: count + 6))
                }
            }

            let timeframeChanged = timeframe != shownTimeframe
            shownCandles = candles
            shownTimeframe = timeframe

            if signals != shownSignals || timeframeChanged {
                let markerData: [SeriesMarker] = signals.reversed().map { s in
                    SeriesMarker(
                        time: chartTime(s.time),
                        position: s.isBuy ? .belowBar : .aboveBar,
                        shape: s.isBuy ? .arrowUp : .arrowDown,
                        color: s.isBuy ? "#10B981" : "#EF4444",
                        text: s.isBuy ? "BUY" : "SELL"
                    )
                }
                markers.setMarkers(markerData)
                shownSignals = signals
                updateSignalPriceLines(series: series, latestSignal: signals.first)
            }
        }

        private func updateSignalPriceLines(series: CandlestickSeries, latestSignal: Signal?) {
            if let latest = latestSignal {
                if latest.time != lastSignalTime {
                    // ✅ removePriceLine بە لیبڵی line:
                    if let l = slPriceLine { series.removePriceLine(line: l) }
                    if let l = tpPriceLine { series.removePriceLine(line: l) }
                    if let l = entryPriceLine { series.removePriceLine(line: l) }

                    slPriceLine = createPriceLine(series: series, price: latest.sl, color: "#EF4444", title: "SL")
                    tpPriceLine = createPriceLine(series: series, price: latest.tp, color: "#10B981", title: "TP")
                    entryPriceLine = createPriceLine(series: series, price: latest.entry, color: "#FFFFFF", title: "ENTRY")

                    lastSignalTime = latest.time
                }
            } else if lastSignalTime != 0 {
                if let l = slPriceLine { series.removePriceLine(line: l) }
                if let l = tpPriceLine { series.removePriceLine(line: l) }
                if let l = entryPriceLine { series.removePriceLine(line: l) }
                slPriceLine = nil
                tpPriceLine = nil
                entryPriceLine = nil
                lastSignalTime = 0
            }
        }

        private func createPriceLine(series: CandlestickSeries, price: Double, color: String, title: String) -> PriceLine {
            var options = PriceLineOptions()
            options.price = price
            // ✅ ChartColor بۆ ڕەنگ
            options.color = ChartColor(stringLiteral: color)
            options.lineWidth = .one
            options.lineStyle = .dashed
            options.axisLabelVisible = true
            options.title = title
            return series.createPriceLine(options: options)
        }
    }
}

// MARK: - TradingView Chart View

@MainActor
struct TradingViewChartView: View {
    @EnvironmentObject var vm: TradingViewModel
    @AppStorage("showTradingView") private var showTradingView = true
    @AppStorage("symbol") private var symbol = "XAU/USD"
    @State private var isFullScreen = false

    var body: some View {
        VStack(spacing: 0) {
            if !isFullScreen {
                headerControls
                Divider().background(Color.white.opacity(0.1))
            }
            if showTradingView {
                TradingViewWidgetView(symbol: symbol, timeframe: vm.selectedTimeframe)
                    .overlay(alignment: .bottomLeading) { fullScreenButton }
            } else {
                TVChartViewRepresentable(
                    candles: vm.chartCandles,
                    signals: vm.signals,
                    timeframe: vm.selectedTimeframe
                )
                .overlay(alignment: .topLeading) { ohlcLegend }
                .background(Color.black)
                .overlay(alignment: .bottomLeading) { fullScreenButton }
            }
        }
        .background(Color.black)
        .toolbar(isFullScreen ? .hidden : .visible, for: .tabBar)
    }

    private var fullScreenButton: some View {
        Button {
            isFullScreen.toggle()
        } label: {
            Image(systemName: isFullScreen
                  ? "arrow.down.right.and.arrow.up.left"
                  : "arrow.up.left.and.arrow.down.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 40, height: 28)
                .background(Color.white.opacity(0.18))
                .cornerRadius(7)
        }
        .padding(.leading, 6)
    }

    private var headerControls: some View {
        VStack(spacing: 6) {
            Picker("چارت", selection: $showTradingView) {
                Text("TradingView").tag(true)
                Text("سیگنالی SNRZ").tag(false)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 10)
            .padding(.top, 8)

            if !showTradingView {
            HStack(spacing: 8) {
                Circle()
                    .fill(vm.isDemoMode ? Color.orange : (vm.isRealtimeConnected ? Color.green : Color.gray))
                    .frame(width: 8, height: 8)
                Text("\(vm.feedSource) · \(vm.selectedTimeframe.displayName) · \(formatCountdown(vm.secondsToCandleClose))")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.9))
                    .lineLimit(1)
                Spacer()
                Button {
                    vm.reload()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 32, height: 30)
                        .background(Color.white.opacity(0.12))
                        .cornerRadius(7)
                }
            }
            .padding(.horizontal, 10)
            }

            HStack(spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Timeframe.allCases) { tf in
                            let isSelected = vm.selectedTimeframe == tf
                            Button {
                                vm.selectTimeframe(tf)
                            } label: {
                                Text(tf.displayName)
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(isSelected ? .black : .white.opacity(0.85))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(isSelected ? Color.white : Color.white.opacity(0.12))
                                    .cornerRadius(6)
                            }
                        }
                    }
                    .padding(.leading, 10)
                }

                if !showTradingView && vm.livePrice > 0 {
                    Text(String(format: "%.2f", vm.livePrice))
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(vm.chartCandles.last?.isBullish == true ? .black : .white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(vm.chartCandles.last?.isBullish == true ? Color.white : Color(red: 0.22, green: 0.52, blue: 1.0))
                        .cornerRadius(6)
                        .padding(.trailing, 10)
                }
            }
            .padding(.bottom, 6)
        }
        .background(Color.black)
    }

    @ViewBuilder
    private var ohlcLegend: some View {
        if let c = vm.chartCandles.last, c.open > 0 {
            let digits = c.close < 20 ? "%.5f" : "%.2f"
            let change = (c.close - c.open) / c.open * 100
            Text("O \(String(format: digits, c.open))  H \(String(format: digits, c.high))  L \(String(format: digits, c.low))  C \(String(format: digits, c.close))  \(String(format: "%+.2f%%", change))")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(change >= 0 ? .white : Color(red: 0.23, green: 0.51, blue: 0.96))
                .padding(6)
                .allowsHitTesting(false)
        }
    }

    private func formatCountdown(_ sec: Int) -> String {
        if sec >= 3600 {
            return String(format: "%d:%02d:%02d", sec / 3600, (sec % 3600) / 60, sec % 60)
        }
        return String(format: "%02d:%02d", sec / 60, sec % 60)
    }
}
