import Foundation

enum Timeframe: String, CaseIterable {
    case m1 = "1m"
    case m5 = "5m"
    case m15 = "15m"
    case m30 = "30m"
    case h1 = "1h"
    case h4 = "4h"
    case d1 = "1d"

    var seconds: Int {
        switch self {
        case .m1: return 60
        case .m5: return 300
        case .m15: return 900
        case .m30: return 1800
        case .h1: return 3600
        case .h4: return 14400
        case .d1: return 86400
        }
    }

    var lowerTF: Timeframe? {
        switch self {
        case .h4: return .m30
        case .h1: return .m15
        case .m30: return .m5
        default: return nil
        }
    }

    var skippedTF: Timeframe? {
        switch self {
        case .h4: return .h1
        case .h1: return .m30
        case .m30: return .m15
        default: return nil
        }
    }
}