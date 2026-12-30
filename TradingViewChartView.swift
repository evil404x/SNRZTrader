import SwiftUI
import LightweightCharts

// MARK: - TradingView Lightweight Charts Wrapper

@MainActor
private struct TVChartViewRepresentable: UIViewRepresentable {
    let candles: [Candle]
    let signals: [Signal]

    func makeUIView(context: Context) -> LightweightCharts {
        let chart = LightweightCharts()

        // ✅ چارەسەر 1: بەکارهێنانی LightweightCharts.LayoutOptions
        // ناوی تەواوی پاکێجەکە بەکارهاتووە بۆ ئەوەی لەگەڵ LayoutOptions ی SwiftUI تێکەڵ نەبێت
        var layout = LightweightCharts.LayoutOptions()
        layout.background = .solid(color: "#000000")
        layout.textColor = "#9CA3AF"
        layout.attributionLogo = true
        layout.fontSize = 11

        // Price Scale
        var rightScale = LightweightCharts.PriceScaleOptions()
        rightScale.borderColor = "rgba(255,255,255,0.1)"
        rightScale.borderVisible = true

        // Time Scale
        var timeScale = LightweightCharts.TimeScaleOptions()
        timeScale.borderColor = "rgba(255,255,255,0.1)"
        timeScale.borderVisible = true
        timeScale.timeVisible = true
        timeScale.secondsVisible = false
        timeScale.rightOffset = 4

        var chartOptions = LightweightCharts.ChartOptions()
        chartOptions.layout = layout
        chartOptions.rightPriceScale = rightScale
        chartOptions.timeScale = timeScale

        chart.applyOptions(options: chartOptions)

        // Candlestick series (سپی / شین بەپێی PDF)
        var candleOptions = LightweightCharts.CandlestickSeriesOptions()
        candleOptions.upColor = "#FFFFFF"
        candleOptions.downColor = "#3B82F6"
        candleOptions.borderUpColor = "#FFFFFF"
        candleOptions.borderDownColor = "#3B82F6"
        candleOptions.wickUpColor = "#FFFFFF"
        candleOptions.wickDownColor = "#3B82F6"

        let series = chart.addCandlestickSeries(options: candleOptions)

        // ✅ چارەسەر 2: Markers Plugin بە APIـی نوێ
        let markersPlugin = series.createMarkersPlugin(
            data: [],
            options: SeriesMarkersOptions(active: true, autoScale: true)
        )

        context.coordinator.chart = chart
        context.coordinator.candleSeries = series
        context.coordinator.markersPlugin = markersPlugin

        context.coordinator.update(candles: candles, signals: signals)

        return chart
    }

    func updateUIView(_ uiView: LightweightCharts, context: Context) {
        context.coordinator.update(candles: candles, signals: signals)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    @MainActor
    final class Coordinator {
        var chart: LightweightCharts?
        var candleSeries: CandlestickSeries?
        // ✅ چارەسەر 3: جۆری جێنەریکی SeriesMarkersPlugin
        var markersPlugin: SeriesMarkersPlugin<CandlestickSeries>?

        private var lastCandleCount: Int = 0
        private var lastFirstTime: Int64 = 0
        private var lastLastTime: Int64 = 0
        private var lastSignalTime: Int64 = 0

        private var slPriceLine: PriceLine?
        private var tpPriceLine: PriceLine?
        private var entryPriceLine: PriceLine?

        private var hasInitialFit = false

        func update(candles: [Candle], signals: [Signal]) {
            guard let chart = chart, let series = candleSeries, let markers = markersPlugin else { return }
            guard !candles.isEmpty else { return }

            // ✅ چارەسەر 4: .utcTimestamp لەجیاتی .timestamp
            let data: [CandlestickData] = candles.map { c in
                CandlestickData(
                    time: .utcTimestamp(Int(c.time / 1000)),
                    open: c.open,
                    high: c.high,
                    low: c.low,
                    close: c.close
                )
            }

            let structureChanged = data.count != lastCandleCount
                || candles.first?.time != lastFirstTime
                || candles.last?.time != lastLastTime

            if structureChanged {
                series.setData(data: data)
                if !hasInitialFit {
                    chart.timeScale().fitContent()
                    hasInitialFit = true
                }
            } else if let last = data.last {
                series.update(bar: last)
            }

            lastCandleCount = data.count
            lastFirstTime = candles.first?.time ?? 0
            lastLastTime = candles.last?.time ?? 0

            // ✅ نوێکردنەوەی مارکەرەکان بە APIـی نوێ
            let markerData: [SeriesMarker] = signals.map { s in
                SeriesMarker(
                    time: .utcTimestamp(Int(s.time / 1000)),
                    position: s.isBuy ? .belowBar : .aboveBar,
                    shape: s.isBuy ? .arrowUp : .arrowDown,
                    color: s.isBuy ? "#10B981" : "#EF4444",
                    text: s.isBuy ? "BUY" : "SELL"
                )
            }
            markers.setMarkers(data: markerData)

            updateSignalPriceLines(series: series, latestSignal: signals.first)
        }

        private func updateSignalPriceLines(series: CandlestickSeries, latestSignal: Signal?) {
            if let latest = latestSignal {
                if latest.time != lastSignalTime {
                    // ✅ چارەسەر 5: removePriceLine بە لیبڵی line:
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
            // ✅ چارەسەر 6: ChartColor بۆ ڕەنگ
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

    var body: some View {
        VStack(spacing: 0) {
            headerControls
            Divider().background(Color.white.opacity(0.1))
            TVChartViewRepresentable(
                candles: vm.chartCandles,
                signals: vm.signals
            )
            .background(Color.black)
        }
        .background(Color.black)
    }

    private var headerControls: some View {
        VStack(spacing: 6) {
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
            .padding(.top, 8)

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

                if vm.livePrice > 0 {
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

    private func formatCountdown(_ sec: Int) -> String {
        if sec >= 3600 {
            return String(format: "%d:%02d:%02d", sec / 3600, (sec % 3600) / 60, sec % 60)
        }
        return String(format: "%02d:%02d", sec / 60, sec % 60)
    }
}
