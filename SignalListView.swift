import SwiftUI

struct SignalListView: View {
    let signals: [Signal]

    var body: some View {
        NavigationView {
            List(signals) { s in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(s.isBuy ? "BUY" : "SELL")
                            .font(.headline)
                            .foregroundColor(s.isBuy ? .teal : .red)
                        Text(s.name).font(.subheadline)
                        Spacer()
                        Text("R:R \(String(format: "%.1f", s.rr))")
                            .font(.caption).foregroundColor(.gray)
                    }
                    HStack {
                        Text("Entry: \(String(format: "%.5f", s.entry))")
                        Text("SL: \(String(format: "%.5f", s.sl))")
                        Text("TP: \(String(format: "%.5f", s.tp))")
                    }
                    .font(.caption)
                    Text("RSI: \(String(format: "%.1f", s.rsiAtSignal))")
                        .font(.caption2).foregroundColor(.gray)
                }
                .padding(.vertical, 4)
            }
            .navigationTitle("سیگنالەکان")
        }
    }
}