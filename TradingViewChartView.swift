import SwiftUI

// MARK: - TradingView Chart View

struct TradingViewChartView: View {
    @EnvironmentObject var vm: TradingViewModel
    @AppStorage("symbol") private var symbol = "XAU/USD"
    @State private var isFullScreen = false
    @State private var resetToken = 0

    var body: some View {
        VStack(spacing: 0) {
            if !isFullScreen {
                header
                signalBanner
            }
            TradingViewWidgetView(vm: vm, symbol: symbol, resetToken: resetToken)
                .overlay(alignment: .topTrailing) { fullScreenButton.padding(.top, 8).padding(.trailing, 72) }
        }
        .background(Color.black)
        .toolbar(isFullScreen ? .hidden : .visible, for: .tabBar)
    }

    private var header: some View {
        HStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Timeframe.allCases) { tf in
                        let isSelected = vm.selectedTimeframe == tf
                        Button {
                            vm.selectTimeframe(tf)
                        } label: {
                            Text(tf.displayName)
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundColor(isSelected ? .black : .white.opacity(0.85))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(isSelected ? Color.white : Color.white.opacity(0.12))
                                .cornerRadius(6)
                        }
                    }
                }
            }
            Button {
                resetToken += 1
                vm.reload()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 32, height: 28)
                    .background(Color.white.opacity(0.12))
                    .cornerRadius(7)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    /// دوا سیگنالی SNRZ (لە M30) لە سەرووی چارتی TradingView
    private var signalBanner: some View {
        Button {
            vm.selectTimeframe(.m30)
        } label: {
            VStack(alignment: textH, spacing: 4) {
                if vm.isDemoMode {
                    Text(L("DEMO — داتای هەڕەمەکی، ترەیدی پێ مەکە"))
                        .font(.k(.caption2).bold())
                        .foregroundColor(.orange)
                }
                if let s = vm.visibleSignals.first {
                    HStack {
                        Text(s.isBuy ? "BUY" : "SELL")
                            .font(.k(.subheadline).bold())
                            .foregroundColor(s.isBuy ? .green : .red)
                        Text(s.name).font(.k(.caption)).foregroundColor(.white)
                        Spacer()
                        Text(Date(timeIntervalSince1970: Double(s.time) / 1000)
                            .formatted(date: .abbreviated, time: .shortened))
                            .font(.k(.caption2))
                            .foregroundColor(.gray)
                    }
                    Text("E \(String(format: "%.6g", s.entry))   SL \(String(format: "%.6g", s.sl))   TP \(String(format: "%.6g", s.tp))")
                        .font(.k(.caption).monospaced())
                        .foregroundColor(.white)
                } else {
                    Text(UserDefaults.standard.bool(forKey: "isVIP") ? L("هێشتا هیچ سیگنالێک نییە") : L("🔒 سیگنال تەنها بۆ VIP"))
                        .font(.k(.caption))
                        .foregroundColor(.gray)
                }
            }
            .frame(maxWidth: .infinity, alignment: textF)
            .padding(8)
            .background(Color.white.opacity(0.08))
            .cornerRadius(8)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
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
}
