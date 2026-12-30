import SwiftUI

struct SNRZChartView: View {
    let candles: [Candle]
    let zones: [Zone]
    let signals: [Signal]
    let rsiValues: [Double]
    var statusMessage: String = ""
    var onReload: (() -> Void)? = nil

    @State private var baseVisibleCount: CGFloat = 65
    @State private var dragStartCount: CGFloat? = nil
    @State private var panOffset: CGFloat = 0
    @State private var dragStartPan: CGFloat? = nil
    @State private var selectedIdx: Int? = nil
    @State private var showRSI: Bool = true

    private let axisW: CGFloat = 58
    private let plotLeft: CGFloat = 6
    private let topInset: CGFloat = 88
    private let timeH: CGFloat = 22

    var body: some View {
        GeometryReader { geo in
            let totalW = geo.size.width
            let totalH = geo.size.height
            let plotRight = max(totalW - axisW, plotLeft + 10)
            let plotW = plotRight - plotLeft
            let rsiH: CGFloat = showRSI ? 104 : 0
            let gap: CGFloat = showRSI ? 8 : 0
            let mainH = max(totalH - topInset - timeH - rsiH - gap - 10, 120)

            let total = candles.count
            let maxVis = max(total, 15)
            let visCount = min(max(Int(baseVisibleCount.rounded()), 15), maxVis)
            let maxPan = max(0, total - visCount)
            let panInt = min(max(Int(panOffset.rounded()), 0), maxPan)
            let endIdx = max(0, total - 1 - panInt)
            let startIdx = max(0, endIdx - visCount + 1)
            let slice = total > 0 ? Array(candles[startIdx...endIdx]) : []

            ZStack(alignment: .top) {
                Color.black.ignoresSafeArea()

                if candles.isEmpty {
                    VStack(spacing: 14) {
                        ProgressView().tint(.white)
                        Text("داتا بار دەبێت یان API Key پێویستە...")
                            .foregroundColor(.gray)
                            .font(.caption)
                        if let onReload {
                            Button("نوێکردنەوە", action: onReload)
                                .buttonStyle(.borderedProminent)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Canvas { context, _ in
                        drawChart(
                            context: &context,
                            plotLeft: plotLeft,
                            plotRight: plotRight,
                            plotW: plotW,
                            topInset: topInset,
                            mainH: mainH,
                            rsiH: rsiH,
                            gap: gap,
                            slice: slice,
                            startIdx: startIdx,
                            endIdx: endIdx
                        )
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 10)
                            .onChanged { value in
                                if dragStartPan == nil { dragStartPan = panOffset }
                                let cw = max(plotW / CGFloat(max(visCount, 1)), 1)
                                let delta = value.translation.width / cw
                                let newPan = (dragStartPan ?? 0) + delta
                                panOffset = min(max(newPan, 0), CGFloat(maxPan))
                            }
                            .onEnded { _ in dragStartPan = nil }
                    )
                    .simultaneousGesture(
                        MagnificationGesture()
                            .onChanged { value in
                                if dragStartCount == nil { dragStartCount = baseVisibleCount }
                                let proposed = (dragStartCount ?? 65) / value
                                baseVisibleCount = min(max(proposed, 15), CGFloat(max(total, 15)))
                                let newVis = min(max(Int(baseVisibleCount.rounded()), 15), maxVis)
                                let newMaxPan = max(0, total - newVis)
                                panOffset = min(panOffset, CGFloat(newMaxPan))
                            }
                            .onEnded { _ in dragStartCount = nil }
                    )
                    .simultaneousGesture(
                        SpatialTapGesture()
                            .onEnded { value in
                                let x = value.location.x
                                if x >= plotLeft && x <= plotRight && !slice.isEmpty {
                                    let cw = plotW / CGFloat(slice.count)
                                    let idx = startIdx + Int((x - plotLeft) / cw)
                                    selectedIdx = min(max(idx, startIdx), endIdx)
                                } else {
                                    selectedIdx = nil
                                }
                            }
                    )
                }

                // Top Info & Controls
                VStack(spacing: 6) {
                    HStack {
                        if let idx = selectedIdx, idx < candles.count {
                            let c = candles[idx]
                            Text("O \(fmt(c.open))  H \(fmt(c.high))  L \(fmt(c.low))  C \(fmt(c.close))")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.black.opacity(0.85))
                                .cornerRadius(6)
                        } else if !statusMessage.isEmpty {
                            Text(statusMessage)
                                .font(.caption2)
                                .foregroundColor(.white.opacity(0.9))
                                .lineLimit(2)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.black.opacity(0.75))
                                .cornerRadius(8)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, 8)

                    HStack(spacing: 6) {
                        Spacer()
                        Button {
                            baseVisibleCount = max(15, baseVisibleCount - 12)
                        } label: {
                            Image(systemName: "plus.magnifyingglass")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 34, height: 34)
                                .background(Color.white.opacity(0.16))
                                .cornerRadius(8)
                        }

                        Button {
                            baseVisibleCount = min(CGFloat(max(total, 15)), baseVisibleCount + 12)
                        } label: {
                            Image(systemName: "minus.magnifyingglass")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 34, height: 34)
                                .background(Color.white.opacity(0.16))
                                .cornerRadius(8)
                        }

                        Button {
                            baseVisibleCount = 65
                            panOffset = 0
                            selectedIdx = nil
                        } label: {
                            Image(systemName: "arrow.right.to.line")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 34, height: 34)
                                .background(Color.white.opacity(0.16))
                                .cornerRadius(8)
                        }

                        Button {
                            showRSI.toggle()
                        } label: {
                            Text("RSI")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(showRSI ? .black : .white)
                                .frame(width: 40, height: 34)
                                .background(showRSI ? Color.white : Color.white.opacity(0.16))
                                .cornerRadius(8)
                        }

                        if let onReload {
                            Button(action: onReload) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(width: 34, height: 34)
                                    .background(Color.white.opacity(0.16))
                                    .cornerRadius(8)
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                }

                // Bottom Hint
                VStack {
                    Spacer()
                    Text("بە دوو پەنجە زووم بکە · ڕابکێشە بۆ جوڵان · کلیک بۆ OHLC")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.45))
                        .padding(.bottom, 2)
                }
            }
        }
        .ignoresSafeArea(edges: .bottom)
    }

    private func fmt(_ v: Double) -> String {
        String(format: "%.2f", v)
    }

    private func drawChart(
        context: inout GraphicsContext,
        plotLeft: CGFloat,
        plotRight: CGFloat,
        plotW: CGFloat,
        topInset: CGFloat,
        mainH: CGFloat,
        rsiH: CGFloat,
        gap: CGFloat,
        slice: [Candle],
        startIdx: Int,
        endIdx: Int
    ) {
        guard !slice.isEmpty else { return }

        let mainRect = CGRect(x: plotLeft, y: topInset, width: plotW, height: mainH)
        let maxP = slice.map(\.high).max() ?? 1
        let minP = slice.map(\.low).min() ?? 0
        let pad = max((maxP - minP) * 0.05, 0.5)
        let topP = maxP + pad
        let botP = minP - pad
        let range = max(topP - botP, 0.0001)

        func yForPrice(_ p: Double) -> CGFloat {
            mainRect.maxY - CGFloat((p - botP) / range) * mainRect.height
        }

        // 1. Horizontal Grid + Price Axis
        for i in 0...5 {
            let p = botP + (topP - botP) * Double(i) / 5.0
            let y = yForPrice(p)
            var line = Path()
            line.move(to: CGPoint(x: plotLeft, y: y))
            line.addLine(to: CGPoint(x: plotRight, y: y))
            context.stroke(line, with: .color(.white.opacity(0.08)), lineWidth: 0.7)

            let txt = Text(fmt(p))
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundColor(.gray)
            context.draw(txt, at: CGPoint(x: plotRight + 4, y: y), anchor: .leading)
        }

        // 2. Vertical Grid
        let step = max(1, slice.count / 6)
        for i in stride(from: 0, to: slice.count, by: step) {
            let x = plotLeft + (CGFloat(i) + 0.5) * (plotW / CGFloat(slice.count))
            var line = Path()
            line.move(to: CGPoint(x: x, y: mainRect.minY))
            line.addLine(to: CGPoint(x: x, y: mainRect.maxY))
            context.stroke(line, with: .color(.white.opacity(0.06)), lineWidth: 0.6)
        }

        // 3. Zones
        let firstTime = slice.first?.time ?? 0
        let lastTime = slice.last?.time ?? 1
        let timeSpan = max(Double(lastTime - firstTime), 1.0)

        for z in zones where !z.dead {
            guard z.top >= botP && z.bot <= topP else { continue }
            if z.born > lastTime && z.state.rawValue < 2 { continue }

            let zTop = min(z.top, topP)
            let zBot = max(z.bot, botP)
            let yTop = yForPrice(zTop)
            let yBot = yForPrice(zBot)

            let xLeft: CGFloat
            if z.born <= firstTime {
                xLeft = plotLeft
            } else {
                let ratio = Double(z.born - firstTime) / timeSpan
                xLeft = plotLeft + CGFloat(min(max(ratio, 0), 1)) * plotW
            }

            let rect = CGRect(x: xLeft, y: yTop, width: max(plotRight - xLeft, 2), height: max(yBot - yTop, 2))
            let baseColor: Color = z.dir == 1 ? .teal : .orange
            let alpha: Double = z.state.rawValue >= 2 ? 0.20 : 0.09

            context.fill(Path(rect), with: .color(baseColor.opacity(alpha)))
            if z.state.rawValue >= 2 {
                context.stroke(Path(rect), with: .color(baseColor.opacity(0.6)), lineWidth: 0.8)
            }

            let nameText = Text(z.name())
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundColor(baseColor.opacity(0.95))
            context.draw(nameText, at: CGPoint(x: plotRight - 4, y: (yTop + yBot) / 2), anchor: .trailing)
        }

        // 4. Candlesticks (سپی / شین بەپێی PDF)
        let cw = plotW / CGFloat(slice.count)
        let bodyW = max(cw * 0.68, 1.5)

        for (i, c) in slice.enumerated() {
            let x = plotLeft + (CGFloat(i) + 0.5) * cw
            let yO = yForPrice(c.open)
            let yC = yForPrice(c.close)
            let yH = yForPrice(c.high)
            let yL = yForPrice(c.low)

            let color: Color = c.isBullish
                ? Color.white
                : Color(red: 0.20, green: 0.50, blue: 1.0)

            var wick = Path()
            wick.move(to: CGPoint(x: x, y: yH))
            wick.addLine(to: CGPoint(x: x, y: yL))
            context.stroke(wick, with: .color(color.opacity(0.85)), lineWidth: 1)

            let bodyRect = CGRect(
                x: x - bodyW / 2,
                y: min(yO, yC),
                width: bodyW,
                height: max(abs(yC - yO), 1.5)
            )
            context.fill(Path(bodyRect), with: .color(color))
        }

        // 5. Signals
        let visibleSignals = signals.filter { $0.time >= firstTime && $0.time <= lastTime }
        for s in visibleSignals {
            let ratio = Double(s.time - firstTime) / timeSpan
            let x = plotLeft + CGFloat(min(max(ratio, 0), 1)) * plotW
            let y = yForPrice(s.entry)

            let badgeColor: Color = s.isBuy ? .teal : .red
            let rect = CGRect(x: x - 22, y: y - 22, width: 44, height: 16)
            context.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(badgeColor.opacity(0.95)))
            let label = Text(s.isBuy ? "BUY" : "SELL")
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.white)
            context.draw(label, at: CGPoint(x: x, y: y - 14), anchor: .center)

            var marker = Path()
            marker.move(to: CGPoint(x: x, y: y - 6))
            marker.addLine(to: CGPoint(x: x, y: y))
            context.stroke(marker, with: .color(badgeColor), lineWidth: 1.5)
        }

        // Latest signal Entry/SL/TP lines
        if let latest = signals.first, latest.time >= firstTime {
            let ratio = Double(latest.time - firstTime) / timeSpan
            let xStart = plotLeft + CGFloat(min(max(ratio, 0), 1)) * plotW
            let yE = yForPrice(latest.entry)
            let ySL = yForPrice(latest.sl)
            let yTP = yForPrice(latest.tp)

            drawHorizontalLine(&context, from: xStart, to: plotRight, y: yE, color: .white.opacity(0.7))
            drawHorizontalLine(&context, from: xStart, to: plotRight, y: ySL, color: .red.opacity(0.8), dash: [4, 3])
            drawHorizontalLine(&context, from: xStart, to: plotRight, y: yTP, color: .teal.opacity(0.85), dash: [4, 3])

            let entryTxt = Text(fmt(latest.entry)).font(.system(size: 8, weight: .bold)).foregroundColor(.white)
            let slTxt = Text("SL \(fmt(latest.sl))").font(.system(size: 8, weight: .bold)).foregroundColor(.red)
            let tpTxt = Text("TP \(fmt(latest.tp))").font(.system(size: 8, weight: .bold)).foregroundColor(.teal)
            context.draw(entryTxt, at: CGPoint(x: plotRight + 4, y: yE), anchor: .leading)
            context.draw(slTxt, at: CGPoint(x: plotRight + 4, y: ySL), anchor: .leading)
            context.draw(tpTxt, at: CGPoint(x: plotRight + 4, y: yTP), anchor: .leading)
        }

        // 6. RSI Panel
        if showRSI && rsiH > 0 && rsiValues.count == candles.count {
            let rsiRect = CGRect(x: plotLeft, y: mainRect.maxY + gap, width: plotW, height: rsiH)
            context.fill(Path(rsiRect), with: .color(.white.opacity(0.04)))

            func yForRSI(_ r: Double) -> CGFloat {
                let clamped = min(max(r, 0), 100)
                return rsiRect.maxY - CGFloat(clamped / 100.0) * rsiRect.height
            }

            let y70 = yForRSI(70)
            let y30 = yForRSI(30)
            drawHorizontalLine(&context, from: plotLeft, to: plotRight, y: y70, color: .red.opacity(0.55), dash: [4, 3])
            drawHorizontalLine(&context, from: plotLeft, to: plotRight, y: y30, color: .green.opacity(0.55), dash: [4, 3])

            let t70 = Text("70").font(.system(size: 8)).foregroundColor(.red.opacity(0.8))
            let t30 = Text("30").font(.system(size: 8)).foregroundColor(.green.opacity(0.8))
            context.draw(t70, at: CGPoint(x: plotRight + 4, y: y70), anchor: .leading)
            context.draw(t30, at: CGPoint(x: plotRight + 4, y: y30), anchor: .leading)

            var rsiPath = Path()
            for i in startIdx...endIdx {
                let local = i - startIdx
                let x = plotLeft + (CGFloat(local) + 0.5) * cw
                let y = yForRSI(rsiValues[i])
                if local == 0 {
                    rsiPath.move(to: CGPoint(x: x, y: y))
                } else {
                    rsiPath.addLine(to: CGPoint(x: x, y: y))
                }
            }
            context.stroke(rsiPath, with: .color(Color(red: 0.65, green: 0.45, blue: 1.0)), lineWidth: 1.4)

            let currentRSI = rsiValues[endIdx]
            let rsiTxt = Text("RSI \(String(format: "%.1f", currentRSI))")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
            context.draw(rsiTxt, at: CGPoint(x: rsiRect.minX + 4, y: rsiRect.minY + 8), anchor: .leading)
        }

        // 7. Time Axis
        let timeY = (showRSI && rsiH > 0) ? (mainRect.maxY + gap + rsiH + 6) : (mainRect.maxY + 6)
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        if let first = slice.first, let last = slice.last {
            let mid = slice[slice.count / 2]
            let t1 = Text(df.string(from: Date(timeIntervalSince1970: Double(first.time) / 1000)))
                .font(.system(size: 8)).foregroundColor(.gray)
            let t2 = Text(df.string(from: Date(timeIntervalSince1970: Double(mid.time) / 1000)))
                .font(.system(size: 8)).foregroundColor(.gray)
            let t3 = Text(df.string(from: Date(timeIntervalSince1970: Double(last.time) / 1000)))
                .font(.system(size: 8)).foregroundColor(.gray)
            context.draw(t1, at: CGPoint(x: plotLeft + 4, y: timeY), anchor: .leading)
            context.draw(t2, at: CGPoint(x: plotLeft + plotW / 2, y: timeY), anchor: .center)
            context.draw(t3, at: CGPoint(x: plotRight - 4, y: timeY), anchor: .trailing)
        }

        // 8. Crosshair for selected candle
        if let sel = selectedIdx, sel >= startIdx, sel <= endIdx {
            let local = sel - startIdx
            let x = plotLeft + (CGFloat(local) + 0.5) * cw
            var vLine = Path()
            vLine.move(to: CGPoint(x: x, y: mainRect.minY))
            vLine.addLine(to: CGPoint(x: x, y: mainRect.maxY))
            context.stroke(vLine, with: .color(.white.opacity(0.4)), style: StrokeStyle(lineWidth: 0.8, dash: [3, 3]))

            let c = candles[sel]
            let yC = yForPrice(c.close)
            drawHorizontalLine(&context, from: plotLeft, to: plotRight, y: yC, color: .white.opacity(0.35), dash: [3, 3])
            context.fill(Path(ellipseIn: CGRect(x: x - 3, y: yC - 3, width: 6, height: 6)), with: .color(.yellow))
        }
    }

    private func drawHorizontalLine(
        _ context: inout GraphicsContext,
        from x1: CGFloat,
        to x2: CGFloat,
        y: CGFloat,
        color: Color,
        dash: [CGFloat] = []
    ) {
        var p = Path()
        p.move(to: CGPoint(x: x1, y: y))
        p.addLine(to: CGPoint(x: x2, y: y))
        context.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: 1, dash: dash))
    }
}
