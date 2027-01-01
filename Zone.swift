
import Foundation

enum ZoneState: Int, Codable {
    case firstMove = 0
    case pullback = 1
    case valid = 2
    case inverted = 3
}

final class Zone: Identifiable, ObservableObject {
    let id = UUID()
    var top: Double
    var bot: Double
    var dir: Int
    var state: ZoneState
    var ext: Double
    var born: Int64
    var tf: String
    var respected: Bool = false
    var away: Bool = false
    var touches: Int = 0
    var bos: Bool = false
    var lvl: Double = .nan
    var dead: Bool = false
    var cs: Int = 0
    var kind: String = ""
    var note: String = ""
    var from: Int64 = 0
    var t0: Int = 0
    var key: Double = .nan
    var brk: Double = .nan
    var worst: Double = .nan

    /// Beginning and size of the first impulse.
    var moveStart: Double = .nan
    var firstMoveSize: Double = 0

    init(top: Double, bot: Double, dir: Int, state: ZoneState,
         ext: Double, born: Int64, tf: String) {
        self.top = top
        self.bot = bot
        self.dir = dir
        self.state = state
        self.ext = ext
        self.born = born
        self.from = born
        self.tf = tf
    }

    func name() -> String {
        var s = dir == 1 ? "VS" : "VR"

        if state == .inverted {
            s = dir == 1 ? "IVR" : "IVS"

            if bos {
                s += " PO2"
            } else if touches == 0 {
                s += " waiting pullback"
            } else {
                s += " 1 touch"
            }

            if !respected {
                s += " (no respect)"
            }
        }

        if !kind.isEmpty {
            s += " " + kind
        }

        if !note.isEmpty {
            s += " ✕ " + note
        }

        return "\(tf) \(s)"
    }
}
