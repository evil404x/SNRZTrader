import SwiftUI

struct SignalListView: View {
    let signals: [Signal]
    var activeZonesCount: Int = 0
    var isDemo: Bool = false
    var onReload: (() -> Void)? = nil

    var body: some View {
        NavigationView {
            Group {
                if signals.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "bell.slash")
                            .font(.system(size: 44))
                            .foregroundColor(.gray)
                        Text("هیچ سیگنالێکی پشتڕاستکراو نییە")
                            .font(.headline)
                            .foregroundColor(.white)
                        Text("\(activeZonesCount) زۆنی چالاک هەیە. چاوەڕێی پەکەوتنەوە بۆ زۆنەکان بکە یان لە ڕێکخستن فلتەرەکان ڕێکبخە.")
                            .font(.caption)
                            .foregroundColor(.gray)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                        if isDemo {
                            Text("لە دۆخی Demo دا سیگنالی نموونەیی پیشان دەدرێت ئەگەر زۆنێک تاقی بکرێتەوە.")
                                .font(.caption2)
                                .foregroundColor(.orange.opacity(0.8))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                        }
                        if let onReload {
                            Button {
                                onReload()
                            } label: {
                                Label("نوێکردنەوەی داتا", systemImage: "arrow.clockwise")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(signals) { s in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(s.isBuy ? "BUY" : "SELL")
                                    .font(.headline)
                                    .foregroundColor(s.isBuy ? .teal : .red)
                                Text(s.name).font(.subheadline).foregroundColor(.white)
                                Spacer()
                                Text("R:R \(String(format: "%.1f", s.rr))")
                                    .font(.caption).foregroundColor(.gray)
                            }
                            HStack(spacing: 12) {
                                Text("E \(String(format: "%.2f", s.entry))")
                                Text("SL \(String(format: "%.2f", s.sl))").foregroundColor(.red.opacity(0.9))
                                Text("TP \(String(format: "%.2f", s.tp))").foregroundColor(.teal)
                            }
                            .font(.caption.monospaced())
                            Text("RSI: \(String(format: "%.1f", s.rsiAtSignal))")
                                .font(.caption2).foregroundColor(.gray)
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(Color.white.opacity(0.06))
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("سیگنالەکان")
        }
    }
}
