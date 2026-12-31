import Foundation

enum Timeframe: String, CaseIterable, Identifiable {
    case m1 = "1m"
    case m5 = "5m"
    case m10 = "10m"
    case m15 = "15m"
    case m20 = "20m"
    case m30 = "30m"
    case h1 = "1h"
    case h4 = "4h"
    case d1 = "1d"
    case w1 = "1w"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .m1: return "M1"
        case .m5: return "M5"
        case .m10: return "M10"
        case .m15: return "M15"
        case .m20: return "M20"
        case .m30: return "M30"
        case .h1: return "H1"
        case .h4: return "H4"
        case .d1: return "D1"
        case .w1: return "W1"
        }
    }

    /// ناوی ئینتەرڤاڵ بۆ TwelveData API
    var twelveInterval: String {
        switch self {
        case .m1: return "1min"
        case .m5: return "5min"
        case .m10: return "10min"
        case .m15: return "15min"
        case .m20: return "20min"
        case .m30: return "30min"
        case .h1: return "1h"
        case .h4: return "4h"
        case .d1: return "1day"
        case .w1: return "1week"
        }
    }

    var seconds: Int {
        switch self {
        case .m1: return 60
        case .m5: return 300
        case .m10: return 600
        case .m15: return 900
        case .m20: return 1200
        case .m30: return 1800
        case .h1: return 3600
        case .h4: return 14400
        case .d1: return 86400
        case .w1: return 604800
        }
    }

    /// بەپێی خشتەی PDF
    var lowerTF: Timeframe? {
        switch self {
        case .h4: return .m30
        case .h1: return .m15
        case .m30: return .m5
        case .m15: return .m1
        default: return nil
        }
    }

    var skippedTF: Timeframe? {
        switch self {
        case .h4: return .h1
        case .h1: return .m30
        case .m30: return .m15
        case .m15: return .m5
        default: return nil
        }
    }

    var defaultVisibleBars: CGFloat {
        switch self {
        case .m1, .m5: return 90
        case .m10, .m15, .m20, .m30: return 85
        case .h1, .h4: return 75
        case .d1, .w1: return 65
        }
    }
}
