import SwiftUI

struct ConfirmationView: View {
    @EnvironmentObject var vm: TradingViewModel

    var body: some View {
        NavigationView {
            List {
                Section("دۆخ") {
                    Text(vm.statusMessage)
                        .font(.caption)
                        .foregroundColor(.gray)
                }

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

                Section("زۆنە چالاکەکان (\(vm.zones.filter { !$0.dead }.count))") {
                    ForEach(vm.zones.filter { !$0.dead }) { z in
                        VStack(alignment: .leading) {
                            Text(z.name()).font(.headline)
                            Text("Top: \(String(format: "%.2f", z.top)) · Bot: \(String(format: "%.2f", z.bot))")
                                .font(.caption)
                            Text("State: \(z.state.rawValue) · Touches: \(z.touches)")
                                .font(.caption2).foregroundColor(.gray)
                        }
                    }
                }
            }
            .navigationTitle("پشتڕاستکردنەوە")
        }
    }
}
