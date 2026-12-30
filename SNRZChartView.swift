import SwiftUI

struct SNRZChartView: View {
    let candles: [Candle]
    let zones: [Zone]
    let signals: [Signal]
    var statusMessage: String = ""

    var body: some View {
        ZStack(alignment: .top) {
            if candles.isEmpty {
                Color.black.ignoresSafeArea()
                VStack(spacing: 12) {
                    ProgressView()
                        .tint(.white)
                    Text("داتا بار دەبێت یان API Key پێویستە...")
                        .foregroundColor(.gray)
                        .font(.caption)
                }
            } else {
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let maxP = candles.map(\.high).max() ?? 1
                    let minP = candles.map(\.low).min() ?? 0
                    let range = max(maxP - minP, 0.0001)
                    let cw = max(w / CGFloat(max(candles.count, 1)) * 0.7, 1)

                    ZStack {
                        Color.black

                        ForEach(zones.filter { !$0.dead }) { z in
                            let yT = h - CGFloat((z.top - minP) / range) * h
                            let yB = h - CGFloat((z.bot - minP) / range) * h
                            Rectangle()
                                .fill(Color.gray.opacity(z.state.rawValue >= 2 ? 0.25 : 0.1))
                                .frame(width: w, height: abs(yB - yT))
                                .position(x: w/2, y: (yT + yB)/2)
                        }

                        ForEach(Array(candles.enumerated()), id: \.offset) { idx, c in
                            let x = CGFloat(idx) * (w / CGFloat(max(candles.count, 1)))
                            let yO = h - CGFloat((c.open - minP) / range) * h
                            let yC = h - CGFloat((c.close - minP) / range) * h
                            let yH = h - CGFloat((c.high - minP) / range) * h
                            let yL = h - CGFloat((c.low - minP) / range) * h

                            Path { p in
                                p.move(to: CGPoint(x: x + cw/2, y: yH))
                                p.addLine(to: CGPoint(x: x + cw/2, y: yL))
                            }.stroke(Color.white.opacity(0.5), lineWidth: 1)

                            Rectangle()
                                .fill(c.isBullish ? Color.white : Color.blue)
                                .frame(width: cw, height: max(abs(yC - yO), 1))
                                .position(x: x + cw/2, y: (yO + yC)/2)
                        }

                        ForEach(signals) { s in
                            let y = h - CGFloat((s.entry - minP) / range) * h
                            Text(s.isBuy ? "BUY \(s.name)" : "SELL \(s.name)")
                                .font(.caption2.bold())
                                .foregroundColor(.white)
                                .padding(3)
                                .background(s.isBuy ? Color.teal : Color.red)
                                .cornerRadius(3)
                                .position(x: w - 60, y: y)
                        }
                    }
                }
                .ignoresSafeArea()
            }

            if !statusMessage.isEmpty {
                Text(statusMessage)
                    .font(.caption2)
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.75))
                    .cornerRadius(8)
                    .padding(.top, 50)
            }
        }
    }
}
