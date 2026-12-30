import Foundation

struct NewsEvent: Identifiable, Codable {
    let id = UUID()
    let title: String
    let impact: String
    let date: Date
    let currency: String

    var isHighImpact: Bool { impact.lowercased() == "high" }
}