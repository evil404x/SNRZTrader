import Foundation

/// هەمان سیگنالی ئەپەکە دەنێرێت بۆ سێرڤەر، سێرڤەریش بۆ چەناڵ. تەنها ئامێری خاوەن کلیل
enum Telegram {
    static func sync(_ signals: [Signal], outcome: (Signal) -> Int) {
        let d = UserDefaults.standard
        guard let key = d.string(forKey: "tgKey"), !key.isEmpty else { return }
        let symbol = d.string(forKey: "symbol") ?? "XAU/USD"
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let name = symbol.replacingOccurrences(of: "/", with: "")
        for s in signals.prefix(5) {
            let id = "\(symbol)|\(s.time)"
            let result = outcome(s)
            if result == 0, now - s.time < 900_000 {
                let pips = abs(s.tp - s.entry) / pipSize(symbol)
                let text = String(format: "%@ %@\nEntry: %.6g\nTP: %.6g (+%.0f pips)\nSL: %.6g",
                                  s.isBuy ? "🟢 BUY" : "🔴 SELL", name, s.entry, s.tp, pips, s.sl)
                post(id + "|new", text, key)
            } else if result != 0 {
                let text = String(format: "%@ %@ (Entry %.6g)", result == 1 ? "✅ TP" : "❌ SL", name, s.entry)
                post(id + (result == 1 ? "|tp" : "|sl"), text, key)
            }
        }
    }

    private static func post(_ id: String, _ text: String, _ key: String) {
        guard !UserDefaults.standard.bool(forKey: "tg-" + id),
              let url = URL(string: apiURL.replacingOccurrences(of: "api.php", with: "tg.php")) else { return }
        var r = URLRequest(url: url)
        r.httpMethod = "POST"
        r.setValue(key, forHTTPHeaderField: "X-TG-Key")
        r.httpBody = try? JSONSerialization.data(withJSONObject: ["id": id, "text": text])
        URLSession.shared.dataTask(with: r) { data, _, _ in
            if let data, ["ok", "dup"].contains(String(decoding: data, as: UTF8.self)) {
                UserDefaults.standard.set(true, forKey: "tg-" + id)
            }
        }.resume()
    }
}
