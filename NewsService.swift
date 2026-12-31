import Foundation

struct NewsService: Sendable {
    func fetchUpcomingNews() async throws -> [NewsEvent] {
        // هێشتا سەرچاوەی هەواڵی ڕاستەقینە نییە، بۆیە هەواڵی ساختە ناگەڕێنینەوە
        return []
    }
}