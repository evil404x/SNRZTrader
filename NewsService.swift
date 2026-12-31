import SwiftUI

struct NewsService: Sendable {
    private struct Item: Decodable { let title, country, date, impact: String }

    func fetchUpcomingNews() async throws -> [NewsEvent] {
        let (data, _) = try await URLSession.shared.data(from: URL(string: apiURL + "?a=news")!)
        let iso = ISO8601DateFormatter()
        return try JSONDecoder().decode([Item].self, from: data).compactMap { i in
            iso.date(from: i.date).map { NewsEvent(title: i.title, impact: i.impact, date: $0, currency: i.country) }
        }
    }
}

struct NewsView: View {
    @State private var events: [NewsEvent] = []
    @State private var status = L("بار دەبێت...")

    var body: some View {
        NavigationView {
            List {
                if events.isEmpty { Text(status).foregroundStyle(.secondary) }
                ForEach(events) { e in
                    HStack(spacing: 12) {
                        Circle().fill(e.isHighImpact ? Theme.sell : e.impact == "Medium" ? .orange : .gray).frame(width: 9, height: 9)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(e.title).font(.subheadline.bold())
                            Text(e.date, format: .dateTime.weekday().hour().minute()).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(e.currency).font(.caption.bold())
                    }
                    .opacity(e.date < Date() ? 0.45 : 1)
                    .listRowBackground(Theme.card)
                }
            }
            .themed()
            .navigationTitle(L("هەواڵەکانی هەفتە"))
            .task {
                do { events = try await NewsService().fetchUpcomingNews(); status = L("هەواڵ نییە") }
                catch { status = L("هەواڵ بەردەست نییە") }
            }
        }
    }
}
