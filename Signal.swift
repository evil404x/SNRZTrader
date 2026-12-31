import Foundation

struct Signal: Identifiable, Equatable {
    let id = UUID()
    let direction: Int
    let entry: Double
    let sl: Double
    let tp: Double
    let name: String
    let time: Int64
    let rsiAtSignal: Double

    var zTop: Double = .nan
    var zBot: Double = .nan

    var isBuy: Bool { direction == 1 }
    var riskPips: Double { abs(entry - sl) * 10 }
    var rewardPips: Double { abs(tp - entry) * 10 }
    var rr: Double { riskPips > 0 ? rewardPips / riskPips : 0 }
}