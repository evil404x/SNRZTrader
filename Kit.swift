import SwiftUI
import Security
var rtl: Bool { (UserDefaults.standard.string(forKey: "lang") ?? "ku") != "en" }
var textH: HorizontalAlignment { rtl ? .trailing : .leading }
var textF: Alignment { rtl ? .trailing : .leading }
extension Font {
    static func k(_ s: Font.TextStyle) -> Font {
        let z: [Font.TextStyle: CGFloat] = [.largeTitle: 34, .title: 28, .title2: 22, .title3: 20, .headline: 17, .body: 17, .subheadline: 15, .footnote: 13, .caption: 12, .caption2: 11]
        return .custom("PeshangDes5-Bold", size: z[s] ?? 17, relativeTo: s)
    }
}
struct H: View {
    let s: String
    init(_ s: String) { self.s = s }
    var body: some View { Text(s).font(.k(.footnote)).frame(maxWidth: .infinity, alignment: textF) }
}
var deviceModel: String {
    var u = utsname(); uname(&u)
    let m = withUnsafeBytes(of: &u.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    let v = ProcessInfo.processInfo.operatingSystemVersion
    return "\(m), iOS \(v.majorVersion).\(v.minorVersion)"
}
enum Vault {
    static func query(_ k: String) -> [String: Any] { [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: k] }
    static func get(_ k: String) -> String? {
        var q = query(k); q[kSecReturnData as String] = true
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    static func set(_ k: String, _ v: String) {
        SecItemDelete(query(k) as CFDictionary)
        var q = query(k); q[kSecValueData as String] = Data(v.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
    static var device: String {
        if let d = get("device") { return d }
        let d = UUID().uuidString; set("device", d); return d
    }
}
