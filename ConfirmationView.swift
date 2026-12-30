import SwiftUI

struct ConfirmationView: View {
    @EnvironmentObject var vm: TradingViewModel

    var body: some View {
        NavigationView {
            List {
                Section("پشکنینەکان") {
                    HStack {
                        Image(systemName: vm.currentRSI <= 40 || vm.currentRSI >= 60
                              ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundColor(vm.currentRSI <= 40 || vm.currentRSI >= 60
                                             ? .green : .red)
                        Text("RSI: \(String(format: "%.1f", vm.currentRSI))")
                        Spacer()
                        Text("M15 Filter")
                            .font(.caption).foregroundColor(.gray)
                    }
                    HStack {
                        Image(systemName: vm.newsSafe
                              ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundColor(vm.newsSafe ? .green : .red)
                        Text(vm.newsSafe ? "هەواڵ: سەلامەت" : "هەواڵ: مەترسی")
                    }
                }
                Section("زۆنە چالاکەکان") {
                    ForEach(vm.zones.filter { !$0.dead }) { z in
                        VStack(alignment: .leading) {
                            Text(z.name()).font(.headline)
                            Text("Top: \(String(format: "%.5f", z.top)) · Bot: \(String(format: "%.5f", z.bot))")
                                .font(.caption)
                            Text("State: \(z.state) · Touches: \(z.touches)")
                                .font(.caption2).foregroundColor(.gray)
                        }
                    }
                }
            }
            .navigationTitle("پشتڕاستکردنەوە")
        }
    }
}