import SwiftUI

struct ConfirmationView: View {
    @EnvironmentObject var vm: TradingViewModel

    private func countdownText(_ sec: Int) -> String {
        if sec >= 3600 { return String(format: "%d:%02d:%02d", sec/3600, (sec%3600)/60, sec%60) }
        return String(format: "%02d:%02d", sec/60, sec%60)
    }

    var body: some View {
        NavigationView {
            List {
                Section("Live") {
                    HStack {
                        Circle().fill(vm.isDemoMode ? Color.orange : Color.green).frame(width: 8, height: 8)
                        Text(vm.feedSource)
                        Spacer()
                        Text(String(format: "%.2f", vm.livePrice))
                            .font(.system(.subheadline, design: .monospaced).bold())
                    }
                    HStack {
                        Image(systemName: "clock")
                        Text("\(vm.selectedTimeframe.displayName) · \(countdownText(vm.secondsToCandleClose))")
                        Spacer()
                        Text(vm.statusMessage).font(.caption).foregroundColor(.gray).lineLimit(1)
                    }
                }

                Section("پشکنینەکان") {
                    HStack {
                        Image(systemName: vm.currentRSI <= 40 || vm.currentRSI >= 60 ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundColor(vm.currentRSI <= 40 || vm.currentRSI >= 60 ? .green : .red)
                        Text("RSI: \(String(format: "%.1f", vm.currentRSI))")
                        Spacer()
                        Text("M15 Filter").font(.caption).foregroundColor(.gray)
                    }
                    HStack {
                        Image(systemName: vm.newsSafe ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundColor(vm.newsSafe ? .green : .red)
                        Text(vm.newsSafe ? "هەواڵ: سەلامەت" : "هەواڵ: مەترسی")
                    }
                }

                Section("زۆنە چالاکەکان (\(vm.zones.filter { !$0.dead }.count))") {
                    ForEach(vm.zones.filter { !$0.dead }) { z in
                        VStack(alignment: .leading) {
                            Text(z.name()).font(.headline)
                            Text("Top: \(String(format: "%.2f", z.top)) · Bot: \(String(format: "%.2f", z.bot))").font(.caption)
                            Text("State: \(z.state.rawValue) · Touches: \(z.touches)").font(.caption2).foregroundColor(.gray)
                        }
                    }
                }
            }
            .navigationTitle("پشتڕاستکردنەوە")
        }
    }
}
