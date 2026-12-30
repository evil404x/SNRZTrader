import SwiftUI

struct SNRZChartView: View {
    @EnvironmentObject var vm: TradingViewModel

    @State private var visibleBars: CGFloat = 85
    @State private var panBars: CGFloat = 0
    @State private var priceOffset: CGFloat = 0
    @State private var priceZoom: CGFloat = 1.0

    @State private var dragStartPan: CGFloat?
    @State private var dragStartPriceOffset: CGFloat?
    @State private var zoomStartBars: CGFloat?
    @State private var zoomStartPriceZoom: CGFloat?

    @State private var crosshairIndex: Int?
    @State private var crosshairPoint: CGPoint?

    @State private var showRSI: Bool = true
    @State private var showZones: Bool = true

    var body: some View {
        VStack(spacing: 0) {
            headerControls
            Divider().background(Color.white.opacity(0.1))
            chartArea
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
        .onAppear {
            visibleBars = vm.selectedTimeframe.defaultVisibleBars
        }
        .onChange(of: vm.selectedTimeframe) { newTF in
            visibleBars = newTF.defaultVisibleBars
            panBars = 0
            priceOffset = 0
            priceZoom = 1.0
            crosshairIndex = nil
            crosshairPoint = nil
        }
        .onChange(of: vm.chartCandles.last?.time) { _ in
            let total = vm.chartCandles.count
            guard total > 0 else { return }
            let visCount = min(max(Int(visibleBars.rounded()), 12), max(total, 12))
            let maxPan = CGFloat(max(0, total - visCount))
            if panBars > 0 {
                panBars = min(panBars + 1, maxPan)
            }
        }
    }

    private func formatCountdown(_ sec: Int) -> String {
        if sec >= 3600 {
            return String(format: "%d:%02d:%02d", sec / 3600, (sec % 3600) / 60, sec % 60)
        }
        return String(format: "%02d:%02d", sec / 60, sec % 60)
    }

    // MARK: - Header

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
                    resetView()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 32, height: 30)
                        .background(Color.white.opacity(0.12))
                        .cornerRadius(7)
                }
                Button {
                    showRSI.toggle()
                } label: {
                    Text("RSI")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(showRSI ? .black : .white)
                        .frame(width: 40, height: 30)
                        .background(showRSI ? Color.white : Color.white.opacity(0.12))
                        .cornerRadius(7)
                }
                Button {
                    showZones.toggle()
                } label: {
                    Image(systemName: showZones ? "rectangle.dashed" : "rectangle")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 32, height: 30)
                        .background(Color.white.opacity(0.12))
                        .cornerRadius(7)
                }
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

    // MARK: - Chart Area

    private var chartArea: some View {
        GeometryReader { geo in
            let m = ChartMetrics(size: geo.size, showRSI: showRSI)

            ZStack {
                if vm.chartCandles.isEmpty {
                    VStack(spacing: 12) {
                        ProgressView().tint(.white)
                        Text("داتا بار دەبێت...")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Canvas { context, _ in
                        drawChart(context: &context, metrics: m)
                    }
                    .contentShape(Rectangle())
                    .gesture(makeDragGesture(metrics: m))
                    .simultaneousGesture(makeMagnifyGesture(metrics: m, total: vm.chartCandles.count))
                    .onTapGesture(count: 2) {
                        resetView()
                    }
                }
            }
        }
    }

    private func resetView() {
        visibleBars = vm.selectedTimeframe.defaultVisibleBars
        panBars = 0
        priceOffset = 0
        priceZoom = 1.0
        crosshairIndex = nil
        crosshairPoint = nil
    }

    // MARK: - Layout

    private struct VisibleLayout {
        let total: Int
        let visCount: Int
        let panClamped: CGFloat
        let leftFloat: CGFloat
        let rightFloat: CGFloat
        let barW: CGFloat
        let maxPan: CGFloat
    }

    private func makeLayout(total: Int, plotW: CGFloat) -> VisibleLayout {
        let visCount = min(max(Int(visibleBars.rounded()), 12), max(total, 12))
        let maxPan = CGFloat(max(0, total - visCount))
        let panClamped = min(max(panBars, 0), maxPan)
        let rightFloat = CGFloat(max(total - 1, 0)) - panClamped
        let leftFloat = rightFloat - CGFloat(max(visCount - 1, 0))
        let barW = plotW / CGFloat(max(visCount, 1))
        return VisibleLayout(total: total, visCount: visCount, panClamped: panClamped,
                             leftFloat: leftFloat, rightFloat: rightFloat, barW: barW, maxPan: maxPan)
    }

    // MARK: - Gestures

    private func makeDragGesture(metrics m: ChartMetrics) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if dragStartPan == nil {
                    dragStartPan = panBars
                    dragStartPriceOffset = priceOffset
                }
                let total = vm.chartCandles.count
                guard total > 0 else { return }
                let layout = makeLayout(total: total, plotW: m.plotW)

                let newPan = (dragStartPan ?? 0) + value.translation.width / max(layout.barW, 1)
                panBars = min(max(newPan, 0), layout.maxPan)

                let newOffset = (dragStartPriceOffset ?? 0) + value.translation.height / max(m.mainRect.height, 1)
                priceOffset = min(max(newOffset, -2.0), 2.0)
            }
            .onEnded { value in
                let wasTap = abs(value.translation.width) < 5 && abs(value.translation.height) < 5
                dragStartPan = nil
                dragStartPriceOffset = nil
                guard wasTap else { return }

                let total = vm.chartCandles.count
                guard total > 0 else { return }
                let layout = makeLayout(total: total, plotW: m.plotW)
                let loc = value.location

                if loc.x >= m.plotLeft && loc.x <= m.plotRight &&
                   loc.y >= m.mainRect.minY && loc.y <= m.mainRect.maxY {
                    let rawIdx = layout.leftFloat + (loc.x - m.plotLeft) / max(layout.barW, 1)
                    let idx = min(max(Int(rawIdx.rounded()), 0), total - 1)
                    let exactX = m.plotLeft + (CGFloat(idx) - layout.leftFloat + 0.5) * layout.barW
                    crosshairIndex = idx
                    crosshairPoint = CGPoint(
                        x: exactX,
                        y: min(max(loc.y, m.mainRect.minY), m.mainRect.maxY)
                    )
                } else {
                    crosshairIndex = nil
                    crosshairPoint = nil
                }
            }
    }

    private func makeMagnifyGesture(metrics m: ChartMetrics, total: Int) -> some Gesture {
        MagnificationGesture()
            .onChanged { value in
                if zoomStartBars == nil {
                    zoomStartBars = visibleBars
                    zoomStartPriceZoom = priceZoom
                }
                let startBars = zoomStartBars ?? visibleBars
                let startZoom = zoomStartPriceZoom ?? priceZoom
                let maxBars = CGFloat(max(total, 12))
                visibleBars = min(max(startBars / value, 12), maxBars)
                priceZoom = min(max(startZoom * CGFloat(value), 0.35), 3.5)

                let visCount = min(max(Int(visibleBars.rounded()), 12), max(total, 12))
                let maxPan = CGFloat(max(0, total - visCount))
                panBars = min(panBars, maxPan)
            }
            .onEnded { _ in
                zoomStartBars = nil
                zoomStartPriceZoom = nil
            }
    }

    // MARK: - Drawing

    private func drawChart(context: inout GraphicsContext, metrics m: ChartMetrics) {
        let candles = vm.chartCandles
        let total = candles.count
        guard total > 0 else { return }

        let layout = makeLayout(total: total, plotW: m.plotW)
        let startIdx = max(Int(floor(layout.leftFloat)), 0)
        let endIdx = min(Int(ceil(layout.leftFloat + CGFloat(layout.visCount))), total - 1)
        guard startIdx <= endIdx else { return }

        let slice = Array(candles[startIdx...endIdx])
        let barW = layout.barW
        let firstTime = slice.first?.time ?? 0
        let lastTime = slice.last?.time ?? 1
        let timeSpan = max(Double(lastTime - firstTime), 1.0)

        let maxP = slice.map(\.high).max() ?? 1
        let minP = slice.map(\.low).min() ?? 0
        let pad = max((maxP - minP) * 0.07, 0.3)
        let baseMin = minP - pad
        let baseMax = maxP + pad
        let baseRange = max(baseMax - baseMin, 0.0001)

        let vRange = baseRange / priceZoom
        let baseCenter = (baseMax + baseMin) / 2
        let vCenter = baseCenter + priceOffset * baseRange
        let vMin = vCenter - vRange / 2
        let vMax = vCenter + vRange / 2

        func yForPrice(_ p: Double) -> CGFloat {
            m.mainRect.maxY - CGFloat((p - vMin) / vRange) * m.mainRect.height
        }

        context.fill(Path(CGRect(origin: .zero, size: m.size)), with: .color(.black))

        for i in 0...5 {
            let p = vMin + vRange * Double(i) / 5.0
            let y = yForPrice(p)
            var line = Path()
            line.move(to: CGPoint(x: m.plotLeft, y: y))
            line.addLine(to: CGPoint(x: m.plotRight, y: y))
            context.stroke(line, with: .color(.white.opacity(0.07)), lineWidth: 0.7)

            let label = Text(fmtPrice(p))
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundColor(.gray)
            context.draw(label, at: CGPoint(x: m.plotRight + 4, y: y), anchor: .leading)
        }

        var plotCtx = context
        plotCtx.clip(to: Path(m.mainRect))

        let tickCount = 4
        for i in 0...tickCount {
            let ratio = CGFloat(i) / CGFloat(tickCount)
            let x = m.plotLeft + ratio * m.plotW
            var line = Path()
            line.move(to: CGPoint(x: x, y: m.mainRect.minY))
            line.addLine(to: CGPoint(x: x, y: m.mainRect.maxY))
            plotCtx.stroke(line, with: .color(.white.opacity(0.055)), lineWidth: 0.6)
        }

        if showZones {
            for z in vm.zones where !z.dead {
                guard z.top >= vMin && z.bot <= vMax else { continue }
                if z.born > lastTime && z.state.rawValue < 2 { continue }

                let zTop = min(z.top, vMax)
                let zBot = max(z.bot, vMin)
                let yTop = yForPrice(zTop)
                let yBot = yForPrice(zBot)

                let xLeft: CGFloat
                if z.born <= firstTime {
                    xLeft = m.plotLeft
                } else {
                    let ratio = Double(z.born - firstTime) / timeSpan
                    xLeft = m.plotLeft + CGFloat(min(max(ratio, 0), 1)) * m.plotW
                }

                let rect = CGRect(x: xLeft, y: yTop, width: max(m.plotRight - xLeft, 2), height: max(yBot - yTop, 2))
                let base: Color = z.dir == 1 ? .teal : .orange
                let alpha: Double = z.state.rawValue >= 2 ? 0.16 : 0.07

                plotCtx.fill(Path(rect), with: .color(base.opacity(alpha)))
                plotCtx.stroke(Path(rect), with: .color(base.opacity(z.state.rawValue >= 2 ? 0.55 : 0.22)), lineWidth: 0.8)

                if rect.height > 14 {
                    let txt = Text(z.name())
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundColor(base.opacity(0.95))
                    plotCtx.draw(txt, at: CGPoint(x: m.plotRight - 4, y: (yTop + yBot) / 2), anchor: .trailing)
                }
            }
        }

        let bodyW = max(min(barW * 0.72, 14), 1.5)
        for i in startIdx...endIdx {
            let c = candles[i]
            let x = m.plotLeft + (CGFloat(i) - layout.leftFloat + 0.5) * barW
            let yO = yForPrice(c.open)
            let yC = yForPrice(c.close)
            let yH = yForPrice(c.high)
            let yL = yForPrice(c.low)

            let color: Color = c.isBullish
                ? Color.white
                : Color(red: 0.22, green: 0.52, blue: 1.0)

            var wick = Path()
            wick.move(to: CGPoint(x: x, y: yH))
            wick.addLine(to: CGPoint(x: x, y: yL))
            plotCtx.stroke(wick, with: .color(color.opacity(0.85)), lineWidth: max(min(barW * 0.14, 1.3), 0.8))

            let bodyRect = CGRect(
                x: x - bodyW / 2,
                y: min(yO, yC),
                width: bodyW,
                height: max(abs(yC - yO), 1.5)
            )
            plotCtx.fill(Path(bodyRect), with: .color(color))
        }

        if let last = candles.last {
            let lastIdxFloat = CGFloat(total - 1)
            let lastX = m.plotLeft + (lastIdxFloat - layout.leftFloat + 0.5) * barW
            let yLast = yForPrice(last.close)

            if lastX >= m.plotLeft && lastX <= m.plotRight {
                let dotColor: Color = last.isBullish ? .white : Color(red: 0.35, green: 0.65, blue: 1.0)
                plotCtx.fill(Path(ellipseIn: CGRect(x: lastX - 3.5, y: yLast - 3.5, width: 7, height: 7)), with: .color(dotColor))
                plotCtx.stroke(Path(ellipseIn: CGRect(x: lastX - 7, y: yLast - 7, width: 14, height: 14)), with: .color(dotColor.opacity(0.35)), lineWidth: 1.2)
            }

            if yLast >= m.mainRect.minY && yLast <= m.mainRect.maxY {
                var line = Path()
                line.move(to: CGPoint(x: m.plotLeft, y: yLast))
                line.addLine(to: CGPoint(x: m.plotRight, y: yLast))
                plotCtx.stroke(line, with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 0.8, dash: [4, 3]))
            }
        }

        let visibleSignals = vm.signals.filter { $0.time >= firstTime && $0.time <= lastTime }
        for s in visibleSignals {
            let ratio = Double(s.time - firstTime) / timeSpan
            let x = m.plotLeft + CGFloat(min(max(ratio, 0), 1)) * m.plotW
            let y = yForPrice(s.entry)

            let badgeColor: Color = s.isBuy ? .teal : .red
            let rect = CGRect(x: x - 20, y: y - 22, width: 40, height: 16)
            plotCtx.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(badgeColor.opacity(0.95)))
            let label = Text(s.isBuy ? "BUY" : "SELL")
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.white)
            plotCtx.draw(label, at: CGPoint(x: x, y: y - 14), anchor: .center)

            var marker = Path()
            marker.move(to: CGPoint(x: x, y: y - 6))
            marker.addLine(to: CGPoint(x: x, y: y))
            plotCtx.stroke(marker, with: .color(badgeColor), lineWidth: 1.5)
        }

        if let latest = vm.signals.first, latest.time >= firstTime {
            let ratio = Double(latest.time - firstTime) / timeSpan
            let xStart = m.plotLeft + CGFloat(min(max(ratio, 0), 1)) * m.plotW
            drawDashedLine(&plotCtx, x1: xStart, x2: m.plotRight, y: yForPrice(latest.entry), color: .white.opacity(0.65))
            drawDashedLine(&plotCtx, x1: xStart, x2: m.plotRight, y: yForPrice(latest.sl), color: .red.opacity(0.85))
            drawDashedLine(&plotCtx, x1: xStart, x2: m.plotRight, y: yForPrice(latest.tp), color: .teal.opacity(0.85))
        }

        let legendCandle: Candle? = {
            if let idx = crosshairIndex, idx >= 0, idx < total { return candles[idx] }
            return candles.last
        }()
        if let c = legendCandle {
            let diff = c.close - c.open
            let pct = c.open != 0 ? (diff / c.open) * 100 : 0
            let sign = diff >= 0 ? "+" : ""
            let text = "O \(fmtPrice(c.open))  H \(fmtPrice(c.high))  L \(fmtPrice(c.low))  C \(fmtPrice(c.close))  (\(sign)\(String(format: "%.2f", pct))%)"
            let label = Text(text)
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .foregroundColor(diff >= 0 ? .white : Color(red: 0.45, green: 0.7, blue: 1.0))
            plotCtx.draw(label, at: CGPoint(x: m.plotLeft + 6, y: m.mainRect.minY + 12), anchor: .leading)
        }

        if let idx = crosshairIndex, idx >= 0, idx < total {
            let local = CGFloat(idx) - layout.leftFloat
            let x = m.plotLeft + (local + 0.5) * barW
            if x >= m.plotLeft && x <= m.plotRight {
                var vLine = Path()
                vLine.move(to: CGPoint(x: x, y: m.mainRect.minY))
                vLine.addLine(to: CGPoint(x: x, y: m.mainRect.maxY))
                plotCtx.stroke(vLine, with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
            }

            if let pt = crosshairPoint {
                let yClamped = min(max(pt.y, m.mainRect.minY), m.mainRect.maxY)
                var hLine = Path()
                hLine.move(to: CGPoint(x: m.plotLeft, y: yClamped))
                hLine.addLine(to: CGPoint(x: m.plotRight, y: yClamped))
                plotCtx.stroke(hLine, with: .color(.white.opacity(0.4)), style: StrokeStyle(lineWidth: 0.8, dash: [3, 3]))

                let crossPrice = vMin + Double((m.mainRect.maxY - yClamped) / m.mainRect.height) * vRange
                let priceRect = CGRect(x: m.plotRight + 2, y: yClamped - 9, width: m.axisW - 4, height: 18)
                context.fill(Path(roundedRect: priceRect, cornerRadius: 4), with: .color(Color(white: 0.22)))
                let pTxt = Text(fmtPrice(crossPrice))
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                context.draw(pTxt, at: CGPoint(x: m.plotRight + m.axisW / 2, y: yClamped), anchor: .center)
            }
        }

        if let last = candles.last {
            let yLast = yForPrice(last.close)
            if yLast >= m.mainRect.minY - 9 && yLast <= m.mainRect.maxY + 9 {
                let badgeColor: Color = last.isBullish ? .white : Color(red: 0.22, green: 0.52, blue: 1.0)
                let rect = CGRect(x: m.plotRight + 2, y: yLast - 9, width: m.axisW - 4, height: 18)
                context.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(badgeColor))
                let txt = Text(fmtPrice(last.close))
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(last.isBullish ? .black : .white)
                context.draw(txt, at: CGPoint(x: m.plotRight + m.axisW / 2, y: yLast), anchor: .center)
            }
        }

        if showRSI && m.rsiRect.height > 20 {
            let rsiVals = vm.rsiValues.count == total ? vm.rsiValues : Array(repeating: 50.0, count: total)
            var rsiCtx = context
            rsiCtx.clip(to: Path(m.rsiRect))
            rsiCtx.fill(Path(m.rsiRect), with: .color(.white.opacity(0.035)))

            func yForRSI(_ r: Double) -> CGFloat {
                let clamped = min(max(r, 0), 100)
                return m.rsiRect.maxY - CGFloat(clamped / 100.0) * m.rsiRect.height
            }

            let y70 = yForRSI(70)
            let y30 = yForRSI(30)
            let overRect = CGRect(x: m.plotLeft, y: m.rsiRect.minY, width: m.plotW, height: max(y70 - m.rsiRect.minY, 0))
            let underRect = CGRect(x: m.plotLeft, y: y30, width: m.plotW, height: max(m.rsiRect.maxY - y30, 0))
            rsiCtx.fill(Path(overRect), with: .color(.red.opacity(0.07)))
            rsiCtx.fill(Path(underRect), with: .color(.green.opacity(0.07)))

            drawDashedLine(&rsiCtx, x1: m.plotLeft, x2: m.plotRight, y: y70, color: .red.opacity(0.55))
            drawDashedLine(&rsiCtx, x1: m.plotLeft, x2: m.plotRight, y: y30, color: .green.opacity(0.55))

            var rsiPath = Path()
            var started = false
            for i in startIdx...endIdx {
                let local = CGFloat(i) - layout.leftFloat
                let x = m.plotLeft + (local + 0.5) * barW
                let y = yForRSI(rsiVals[i])
                if !started {
                    rsiPath.move(to: CGPoint(x: x, y: y))
                    started = true
                } else {
                    rsiPath.addLine(to: CGPoint(x: x, y: y))
                }
            }
            rsiCtx.stroke(rsiPath, with: .color(Color(red: 0.65, green: 0.45, blue: 1.0)), lineWidth: 1.4)

            let curRSI = rsiVals[total - 1]
            let rsiLabel = Text("RSI (14)  \(String(format: "%.1f", curRSI))")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
            rsiCtx.draw(rsiLabel, at: CGPoint(x: m.plotLeft + 6, y: m.rsiRect.minY + 10), anchor: .leading)

            let t70 = Text("70").font(.system(size: 8, weight: .medium, design: .monospaced)).foregroundColor(.red.opacity(0.85))
            let t50 = Text("50").font(.system(size: 8, weight: .medium, design: .monospaced)).foregroundColor(.gray)
            let t30 = Text("30").font(.system(size: 8, weight: .medium, design: .monospaced)).foregroundColor(.green.opacity(0.85))
            context.draw(t70, at: CGPoint(x: m.plotRight + 4, y: y70), anchor: .leading)
            context.draw(t50, at: CGPoint(x: m.plotRight + 4, y: yForRSI(50)), anchor: .leading)
            context.draw(t30, at: CGPoint(x: m.plotRight + 4, y: y30), anchor: .leading)

            let yCur = yForRSI(curRSI)
            let badgeRect = CGRect(x: m.plotRight + 2, y: yCur - 8, width: m.axisW - 4, height: 16)
            context.fill(Path(roundedRect: badgeRect, cornerRadius: 4), with: .color(Color(red: 0.65, green: 0.45, blue: 1.0)))
            let bTxt = Text(String(format: "%.1f", curRSI))
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundColor(.black)
            context.draw(bTxt, at: CGPoint(x: m.plotRight + m.axisW / 2, y: yCur), anchor: .center)
        }

        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        let spanDays = Double(lastTime - firstTime) / 86_400_000.0
        let secTF = vm.selectedTimeframe.seconds
        if secTF >= 86400 {
            df.dateFormat = "MM/dd"
        } else if spanDays > 2.0 {
            df.dateFormat = "MM/dd HH:mm"
        } else if secTF == 60 {
            df.dateFormat = "HH:mm:ss"
        } else {
            df.dateFormat = "HH:mm"
        }

        let timeY = (showRSI ? m.rsiRect.maxY : m.mainRect.maxY) + 14
        for i in 0...tickCount {
            let ratio = CGFloat(i) / CGFloat(tickCount)
            let idxFloat = layout.leftFloat + ratio * CGFloat(layout.visCount - 1)
            let idx = min(max(Int(idxFloat.rounded()), 0), total - 1)
            let t = candles[idx].time
            let x = m.plotLeft + ratio * m.plotW
            let str = df.string(from: Date(timeIntervalSince1970: Double(t) / 1000))
            let txt = Text(str).font(.system(size: 8, weight: .medium, design: .monospaced)).foregroundColor(.gray)
            let anchor: UnitPoint = i == 0 ? .leading : (i == tickCount ? .trailing : .center)
            context.draw(txt, at: CGPoint(x: x, y: timeY), anchor: anchor)
        }

        if let idx = crosshairIndex, idx >= 0, idx < total {
            let local = CGFloat(idx) - layout.leftFloat
            let x = m.plotLeft + (local + 0.5) * barW
            if x >= m.plotLeft && x <= m.plotRight {
                let t = candles[idx].time
                let str = df.string(from: Date(timeIntervalSince1970: Double(t) / 1000))
                let badge = CGRect(x: x - 30, y: timeY - 9, width: 60, height: 16)
                context.fill(Path(roundedRect: badge, cornerRadius: 4), with: .color(Color(white: 0.22)))
                let txt = Text(str).font(.system(size: 8.5, weight: .bold, design: .monospaced)).foregroundColor(.white)
                context.draw(txt, at: CGPoint(x: x, y: timeY - 1), anchor: .center)
            }
        }
    }

    private func drawDashedLine(_ ctx: inout GraphicsContext, x1: CGFloat, x2: CGFloat, y: CGFloat, color: Color) {
        var p = Path()
        p.move(to: CGPoint(x: x1, y: y))
        p.addLine(to: CGPoint(x: x2, y: y))
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: 0.9, dash: [4, 3]))
    }

    private func fmtPrice(_ p: Double) -> String {
        String(format: "%.2f", p)
    }
}

private struct ChartMetrics {
    let size: CGSize
    let axisW: CGFloat = 64
    let plotLeft: CGFloat = 6
    let timeAxisH: CGFloat = 24
    let mainRect: CGRect
    let rsiRect: CGRect
    let plotRight: CGFloat
    let plotW: CGFloat

    init(size: CGSize, showRSI: Bool) {
        self.size = size
        self.plotRight = max(size.width - axisW, plotLeft + 10)
        self.plotW = max(plotRight - plotLeft, 10)

        let rsiH: CGFloat = showRSI ? min(max(size.height * 0.22, 100), 132) : 0
        let gap: CGFloat = showRSI ? 8 : 0
        let topPad: CGFloat = 8
        let mainH = max(size.height - topPad - timeAxisH - rsiH - gap, 120)

        self.mainRect = CGRect(x: plotLeft, y: topPad, width: plotW, height: mainH)
        self.rsiRect = showRSI
            ? CGRect(x: plotLeft, y: mainRect.maxY + gap, width: plotW, height: rsiH)
            : .zero
    }
}
