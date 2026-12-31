import SwiftUI

struct SignalListView: View {
    let signals: [Signal]
    let activeZonesCount: Int
    let isDemo: Bool
    var onReload: (() -> Void)? = nil

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                HStack {
                    Text("\(signals.count) سیگنال · \(activeZonesCount) زۆن").foregroundStyle(.secondary)
                    Spacer()
                    if let onReload { Button(action: onReload) { Image(systemName: "arrow.clockwise") }.tint(Theme.accent) }
                }
                if isDemo { Text("DEMO — داتای ساختە، ترەیدی پێ مەکە").font(.caption).foregroundStyle(.orange) }
                if signals.isEmpty { Text("هێشتا سیگنال نییە").foregroundStyle(.secondary).padding(.top, 60) }
                ForEach(signals) { s in card(s) }
            }
            .padding(16)
        }
        .background(Theme.bg)
    }

    private func card(_ s: Signal) -> some View {
        let color = s.isBuy ? Theme.accent : Theme.sell
        return VStack(spacing: 12) {
            HStack {
                Text(s.isBuy ? "BUY" : "SELL").font(.headline.bold()).foregroundStyle(color)
                Text(s.name).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text(Date(timeIntervalSince1970: Double(s.time) / 1000), format: .dateTime.month().day().hour().minute())
                    .font(.caption2).foregroundStyle(.secondary)
            }
            HStack {
                value("Entry", s.entry, .white)
                value("SL", s.sl, Theme.sell)
                value("TP", s.tp, Theme.accent)
            }
            Text("R:R \(String(format: "%.1f", s.rr)) · RSI \(String(format: "%.1f", s.rsiAtSignal))")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(color.opacity(0.3)))
    }

    private func value(_ title: String, _ v: Double, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(String(format: "%.6g", v)).font(.subheadline.monospacedDigit().bold()).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }
}
