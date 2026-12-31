import SwiftUI

struct ConfirmationView: View {
    @EnvironmentObject var vm: TradingViewModel

    var body: some View {
        let zones = vm.zones.filter { !$0.dead }
        let rsiOK = vm.currentRSI <= 40 || vm.currentRSI >= 60
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                VStack(spacing: 6) {
                    Text(vm.feedSource).font(.caption).foregroundStyle(vm.isDemoMode ? .orange : Theme.accent)
                    Text(String(format: "%.6g", vm.livePrice)).font(.system(size: 40, weight: .bold, design: .rounded))
                }
                .frame(maxWidth: .infinity).modifier(Card())

                Text(L("پشکنینەکان")).font(.headline)
                HStack(spacing: 12) {
                    tile("RSI (\(vm.selectedTimeframe.displayName))", String(format: "%.1f", vm.currentRSI), rsiOK)
                    tile(L("هەواڵ"), vm.newsSafe ? L("ئارامە") : L("مەترسی"), vm.newsSafe)
                }

                Text("\(L("زۆنە چالاکەکان")) (\(zones.count))").font(.headline)
                ForEach(zones) { z in
                    HStack {
                        Capsule().fill(z.dir == 1 ? Theme.accent : .orange).frame(width: 4, height: 38)
                        VStack(alignment: .leading) {
                            Text(z.name()).font(.subheadline.bold())
                            Text("\(z.state.rawValue) · \(z.touches)×").font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(String(format: "%.6g\n%.6g", z.top, z.bot)).font(.caption.monospacedDigit())
                    }
                    .modifier(Card())
                }
            }
            .padding(16)
        }
        .background(Theme.bg)
    }

    private func tile(_ title: String, _ value: String, _ ok: Bool) -> some View {
        VStack(spacing: 6) {
            Image(systemName: ok ? "checkmark.seal.fill" : "xmark.seal.fill").font(.title2).foregroundStyle(ok ? Theme.accent : Theme.sell)
            Text(value).font(.headline)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).modifier(Card())
    }
}

private struct Card: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(14).background(Theme.card, in: RoundedRectangle(cornerRadius: 18))
    }
}
