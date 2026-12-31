import SwiftUI
import Combine
import AVFoundation
import UserNotifications

func pipSize(_ symbol: String) -> Double {
    switch symbol {
    case "EUR/USD", "GBP/USD": return 0.0001
    case "USD/JPY", "XAG/USD": return 0.01
    case "BTC/USD": return 1
    default: return 0.1
    }
}
private var currentSymbol: String { UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD" }
private func date(_ ms: Int64) -> Date { Date(timeIntervalSince1970: Double(ms) / 1000) }

/// تەنها ئەو تۆمارانەی تارگێتیان ١٠٠ پیپە
private func closed100() -> [TradeRecord] {
    HistoryStore.load().filter { $0.result != 0 && abs(abs($0.tp - $0.entry) / pipSize($0.symbol) - 100) < 1 }
}

// MARK: - قفڵی دیسپلین
enum Discipline {
    static var locked: Bool {
        guard UserDefaults.standard.bool(forKey: "discipline") else { return false }
        return HistoryStore.load().filter { $0.result == -1 && Calendar.current.isDateInToday(date($0.time)) }.count >= 2
    }
}

// MARK: - ئاگادارکردنەوەی نزیکبوونەوە
enum Proximity {
    static func check(price: Double, zones: [Zone], symbol: String) {
        for z in zones where z.tf == "H1" && !z.dead {
            let edge = z.dir == 1 ? z.top : z.bot
            let pips = Double(z.dir) * (price - edge) / pipSize(symbol)
            guard pips > 0, pips <= 30 else { continue }
            let id = "near-\(symbol)-\(z.born)"
            guard !UserDefaults.standard.bool(forKey: id) else { continue }
            UserDefaults.standard.set(true, forKey: id)
            let c = UNMutableNotificationContent()
            c.title = "نرخ نزیک بووەتەوە"
            c.body = "\(symbol): \(Int(pips)) پیپ ماوە بگاتە زۆنی H1"
            c.sound = .default
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
        }
    }
}

// MARK: - دەنگی کوردی (دەنگی تۆمارکراوی خۆت)
@MainActor
final class Voice {
    static let shared = Voice()
    private var player: AVAudioPlayer?
    private var recorder: AVAudioRecorder?
    private func url(_ n: String) -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(n + ".m4a")
    }
    func play(_ n: String) {
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        player = try? AVAudioPlayer(contentsOf: url(n))
        player?.play()
    }
    func record(_ n: String) {
        AVAudioSession.sharedInstance().requestRecordPermission { @Sendable ok in
            Task { @MainActor in
                guard ok else { return }
                try? AVAudioSession.sharedInstance().setCategory(.playAndRecord, options: .defaultToSpeaker)
                try? AVAudioSession.sharedInstance().setActive(true)
                self.recorder = try? AVAudioRecorder(url: self.url(n), settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1])
                self.recorder?.record(forDuration: 4)
            }
        }
    }
}

struct VoiceView: View {
    var body: some View {
        List {
            ForEach([("buy", "BUY"), ("sell", "SELL")], id: \.0) { n, title in
                HStack {
                    Text(title).bold()
                    Spacer()
                    Button("تۆمارکردن (٤ چرکە)") { Voice.shared.record(n) }.buttonStyle(.borderless)
                    Button { Voice.shared.play(n) } label: { Image(systemName: "play.fill") }.buttonStyle(.borderless)
                }
            }
        }.themed().navigationTitle("دەنگی کوردی")
    }
}

// MARK: - کارنامەی زۆن و نەخشەی کاتژمێر
struct StatsView: View {
    let byTime: Bool
    private func zoneType(_ name: String) -> String {
        name.components(separatedBy: " + M5")[0].components(separatedBy: " ✕")[0]
    }
    private func groups(_ key: (TradeRecord) -> String) -> [(String, Int, Int)] {
        Dictionary(grouping: closed100(), by: key).map { k, v in (k, v.filter { $0.result == 1 }.count, v.count) }.sorted { $0.0 < $1.0 }
    }
    private func section(_ title: String, _ rows: [(String, Int, Int)]) -> some View {
        Section(title) {
            if rows.isEmpty { Text("هێشتا هیچ سیگنالێکی داخراو نییە") }
            ForEach(rows, id: \.0) { r in
                VStack(alignment: .leading) {
                    HStack { Text(r.0); Spacer(); Text("\(r.1)/\(r.2) · \(r.1 * 100 / r.2)%").monospacedDigit() }
                    ProgressView(value: Double(r.1), total: Double(r.2)).tint(r.1 * 2 >= r.2 ? Theme.accent : Theme.sell)
                }
            }
        }
    }
    var body: some View {
        List {
            if byTime {
                section("سێشن (UTC)", groups { r in
                    var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
                    let h = cal.component(.hour, from: date(r.time))
                    return h < 7 ? "ئاسیا" : h < 13 ? "لەندەن" : h < 21 ? "نیویۆرک" : "دوای داخستن"
                })
                section("کاتژمێر", groups { String(format: "%02d:00", Calendar.current.component(.hour, from: date($0.time))) })
                section("ڕۆژ", groups { date($0.time).formatted(.dateTime.weekday(.wide)) })
            } else {
                section("جۆری زۆن", groups { zoneType($0.name) })
            }
            Text("ژمارەی کەم متمانەپێکراو نییە.").font(.k(.caption))
        }.themed().navigationTitle(byTime ? "نەخشەی کاتژمێر" : "کارنامەی زۆن")
    }
}

// MARK: - دەفتەری هەڵە
struct MistakeView: View {
    private let tags = ["—", "درەنگ چوومە ژوورەوە", "SL م گواستەوە", "لۆتی گەورە", "زوو داخست", "دژی پلان"]
    @State private var marks = UserDefaults.standard.dictionary(forKey: "mistakes") as? [String: String] ?? [:]
    private let records = HistoryStore.load()
    var body: some View {
        let week = records.filter { date($0.time) > Date().addingTimeInterval(-7 * 86400) }
        let worst = Dictionary(grouping: week.filter { $0.result == -1 && marks[$0.id] != nil }, by: { marks[$0.id]! })
            .max { $0.value.count < $1.value.count }
        List {
            if let w = worst { Text("ئەم هەفتەیە: «\(w.key)» لە \(w.value.count) زیاندا هەبوو").bold() }
            ForEach(records) { r in
                Picker(selection: Binding(get: { marks[r.id] ?? "—" }, set: {
                    marks[r.id] = $0 == "—" ? nil : $0
                    UserDefaults.standard.set(marks, forKey: "mistakes")
                })) {
                    ForEach(tags, id: \.self) { Text($0) }
                } label: {
                    Text("\(r.buy ? "BUY" : "SELL") \(date(r.time).formatted(date: .abbreviated, time: .shortened))")
                }
            }
        }.themed().navigationTitle("دەفتەری هەڵە")
    }
}

// MARK: - کێشانی کاندڵ
struct CandleCanvas: View {
    let candles: [Candle]
    var slots: Int
    var lines: [(Double, Color)] = []
    var zone: (Double, Double)? = nil
    var body: some View {
        Canvas { g, size in
            let extra = lines.map { $0.0 } + (zone.map { [$0.0, $0.1] } ?? [])
            guard let lo = (candles.map(\.low) + extra).min(), let hi = (candles.map(\.high) + extra).max(), hi > lo else { return }
            let y = { (p: Double) -> CGFloat in 8 + CGFloat((hi - p) / (hi - lo)) * (size.height - 16) }
            let w = size.width / CGFloat(max(slots, 1))
            if let z = zone {
                g.fill(Path(CGRect(x: 0, y: y(z.0), width: size.width, height: y(z.1) - y(z.0))), with: .color(.gray.opacity(0.35)))
            }
            for (i, c) in candles.enumerated() {
                let x = (CGFloat(i) + 0.5) * w, col: Color = c.isBullish ? Color(red: 0.36, green: 0.45, blue: 0.72) : Color(white: 0.27)
                g.fill(Path(CGRect(x: x - 0.5, y: y(c.high), width: 1, height: y(c.low) - y(c.high))), with: .color(col))
                g.fill(Path(CGRect(x: x - w * 0.35, y: y(max(c.open, c.close)), width: w * 0.7, height: max(1, y(min(c.open, c.close)) - y(max(c.open, c.close))))), with: .color(col))
            }
            for l in lines {
                g.stroke(Path { $0.move(to: CGPoint(x: 0, y: y(l.0))); $0.addLine(to: CGPoint(x: size.width, y: y(l.0))) }, with: .color(l.1), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            }
        }
        .frame(height: 320).background(Color(white: 0.86)).cornerRadius(10)
    }
}

// MARK: - ڕاهێنانی Replay
struct ReplayView: View {
    @EnvironmentObject var vm: TradingViewModel
    @State private var all: [Candle] = []
    @State private var shown = 60
    @State private var side = 0
    @State private var result = ""
    private let timer = Timer.publish(every: 0.35, on: .main, in: .common).autoconnect()
    private var entry: Double { all.count >= 60 ? all[59].close : 0 }
    private var dist: Double { 100 * pipSize(currentSymbol) }
    private func next() {
        let data = vm.m5Candles
        side = 0; result = ""; shown = 60
        guard data.count > 150 else { all = []; return }
        let start = Int.random(in: 0...(data.count - 140))
        all = Array(data[start..<start + 140])
    }
    var body: some View {
        VStack(spacing: 14) {
            if all.isEmpty { Text("داتای پێویست نییە، سەرەتا چارت بار بکە") } else {
                CandleCanvas(candles: Array(all.prefix(shown)), slots: max(shown, 80),
                             lines: side == 0 ? [] : [(entry, .black), (entry + Double(side) * dist, .green), (entry - Double(side) * dist, .red)])
                HStack {
                    Button("BUY") { side = 1 }.tint(.green)
                    Button("SELL") { side = -1 }.tint(.red)
                    Button("دواتر") { next() }
                }.buttonStyle(.borderedProminent)
                Text(result).font(.k(.headline))
                Text("TP و SL هەردووکیان ١٠٠ پیپن").font(.k(.caption)).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding().background(Theme.bg).navigationTitle("Replay")
        .onAppear { next() }
        .onReceive(timer) { _ in
            guard side != 0, result.isEmpty, !all.isEmpty else { return }
            guard shown < all.count else { result = "هیچیان لێ نەدرا"; return }
            let c = all[shown]; shown += 1
            let s = Double(side)
            let lost = side == 1 ? c.low <= entry - s * dist : c.high >= entry - s * dist
            let won = side == 1 ? c.high >= entry + s * dist : c.low <= entry + s * dist
            if lost { result = "❌ SL" } else if won { result = "✅ TP +100 پیپ" }
        }
    }
}

// MARK: - فیلمی سیگنال
struct MovieView: View {
    let signal: Signal
    let all: [Candle]
    @State private var shown = 1
    private let timer = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()
    var body: some View {
        let at = all.firstIndex { $0.time >= signal.time } ?? all.count - 1
        let from = max(0, at - 60), to = min(all.count, at + 30)
        let part = from < to ? Array(all[from..<to]) : []
        let entryIndex = at - from
        VStack(spacing: 14) {
            CandleCanvas(candles: Array(part.prefix(shown)), slots: part.count,
                         lines: shown > entryIndex ? [(signal.entry, .black), (signal.tp, .green), (signal.sl, .red)] : [],
                         zone: signal.zTop.isNaN ? nil : (signal.zTop, signal.zBot))
            Text(shown <= entryIndex ? "نرخ بەرەو زۆنەکە دەجوڵێت…" : "کۆنفێرم: \(signal.name)").font(.k(.headline))
            Button("دووبارە") { shown = 1 }
            Spacer()
        }
        .padding().background(Theme.bg).navigationTitle("فیلمی سیگنال")
        .onReceive(timer) { _ in if shown < part.count { shown += 1 } }
    }
}

struct MovieListView: View {
    @EnvironmentObject var vm: TradingViewModel
    var body: some View {
        List {
            if vm.visibleSignals.isEmpty { Text("هیچ سیگنالێک نییە") }
            ForEach(vm.visibleSignals) { s in
                NavigationLink("\(s.isBuy ? "BUY" : "SELL") \(date(s.time).formatted(date: .abbreviated, time: .shortened))") {
                    MovieView(signal: s, all: vm.m5Candles)
                }
            }
        }.themed().navigationTitle("فیلمی سیگنال")
    }
}

// MARK: - ژمێرەری مەترسی
struct RiskView: View {
    @EnvironmentObject var vm: TradingViewModel
    @AppStorage("balance") private var balance = ""
    @AppStorage("riskPct") private var pct = "1"
    var body: some View {
        List {
            HStack { Text("پارەی هەژمار $"); TextField("0", text: $balance).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
            HStack { Text("مەترسی %"); TextField("1", text: $pct).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
            if let s = vm.visibleSignals.first {
                let perLot = abs(dollarMove(currentSymbol, from: s.entry, to: s.sl))
                let lots = perLot > 0 ? floor(number(balance) * number(pct) / 100 / perLot * 100) / 100 : 0
                Text("دوا سیگنال: \(s.isBuy ? "BUY" : "SELL")")
                Text(String(format: "لۆت: %.2f", lots)).bold()
                Text(String(format: "ئەگەر SL بدات: -%.2f $", lots * perLot)).foregroundStyle(Theme.sell)
                Text(String(format: "ئەگەر TP بدات: +%.2f $", lots * abs(dollarMove(currentSymbol, from: s.entry, to: s.tp)))).foregroundStyle(Theme.accent)
                if lots < 0.01 { Text("بەم مەترسییە تەنانەت 0.01 لۆتیش زۆرە") }
            } else { Text("هیچ سیگنالێک نییە") }
        }.themed().navigationTitle("ژمێرەری مەترسی")
    }
}
