import Foundation

struct NewsService: Sendable {
    func fetchUpcomingNews() async throws -> [NewsEvent] {
        return [
            NewsEvent(title: "FOMC Statement", impact: "High",
                      date: Date().addingTimeInterval(3600), currency: "USD"),
            NewsEvent(title: "NFP", impact: "High",
                      date: Date().addingTimeInterval(86400), currency: "USD")
        ]
    }
}
