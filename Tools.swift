import SwiftUI

struct ToolsView: View {
    @AppStorage("discipline") private var discipline = false
    var body: some View {
        NavigationView {
            List {
                link("function", L("ژمێرەری Lot")) { LotView() }
                link("clock", L("کاتەکانی بازاڕ")) { SessionsView() }
                link("chart.bar", L("مێژوو و ئامار")) { HistoryView() }
                link("book", L("دەفتەری مامەڵە")) { JournalView() }
                link("checklist", "کارنامەی زۆن") { VIPGate { StatsView(byTime: false) } }
                link("calendar", "نەخشەی کاتژمێر") { VIPGate { StatsView(byTime: true) } }
                link("exclamationmark.bubble", "دەفتەری هەڵە") { VIPGate { MistakeView() } }
                link("play.rectangle", "ڕاهێنانی Replay") { VIPGate { ReplayView() } }
                link("film", "فیلمی سیگنال") { VIPGate { MovieListView() } }
                link("shield.lefthalf.filled", "ژمێرەری مەترسی") { VIPGate { RiskView() } }
                link("mic", "دەنگی کوردی") { VIPGate { VoiceView() } }
                Toggle("قفڵی دیسپلین (دوای ٢ SL)", isOn: $discipline).listRowBackground(Theme.card)
            }
            .themed()
            .navigationTitle(L("ئامرازەکان"))
        }
    }

    private func link<V: View>(_ icon: String, _ title: String, @ViewBuilder _ to: @escaping () -> V) -> some View {
        NavigationLink(destination: to) { Label(L(title), systemImage: icon).padding(.vertical, 8) }
            .listRowBackground(Theme.card)
    }
}

/// ژمارە بە هەر کیبۆردێک: ٠-٩ و فاریزە قبوڵ دەکرێت
func number(_ s: String) -> Double {
    let latin = String(s.map { c -> Character in
        if let n = c.wholeNumberValue { return Character(String(n)) }
        return c == "," || c == "\u{066B}" ? "." : c
    })
    return Double(latin) ?? 0
}

let tradeSymbols = ["XAU/USD", "XAG/USD", "EUR/USD", "GBP/USD", "USD/JPY", "BTC/USD"]

/// قەبارەی ١ lot
func contractSize(_ symbol: String) -> Double {
    switch symbol {
    case "XAU/USD": return 100
    case "XAG/USD": return 5000
    case "BTC/USD": return 1
    default: return 100_000
    }
}

/// قازانج یان زیانی ١ lot بە دۆلار
func dollarMove(_ symbol: String, from: Double, to: Double) -> Double {
    let raw = (to - from) * contractSize(symbol)
    return symbol == "USD/JPY" ? (to > 0 ? raw / to : 0) : raw
}

private func field(_ title: String, _ text: Binding<String>) -> some View {
    HStack {
        Text(L(title))
        TextField("0", text: text).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
    }
}

struct LotView: View {
    @EnvironmentObject var vm: TradingViewModel
    @AppStorage("symbol") private var current = "XAU/USD"
    @AppStorage("lotBalance") private var balance = "1000"
    @AppStorage("lotRisk") private var risk = "1"
    @State private var symbol = "XAU/USD"
    @State private var entry = ""
    @State private var sl = ""

    var body: some View {
        let money = number(balance) * number(risk) / 100
        let e = number(entry), s = number(sl)
        let perLot = e > 0 && s > 0 ? abs(dollarMove(symbol, from: e, to: s)) : 0
        let lots = perLot > 0 ? (money / perLot * 100 + 1e-9).rounded(.down) / 100 : 0
        Form {
            Picker(L("جووتە دراو"), selection: $symbol) { ForEach(tradeSymbols, id: \.self) { Text($0) } }
            field(L("باڵانس ($)"), $balance)
            field(L("مەترسی (%)"), $risk)
            field(L("نرخی چوونەژوورەوە"), $entry)
            field("SL", $sl)
            if symbol == current, let signal = vm.visibleSignals.first {
                Button(L("دوا سیگنال بەکاربهێنە")) {
                    entry = String(format: "%.5f", signal.entry)
                    sl = String(format: "%.5f", signal.sl)
                }
            }
            Section {
                HStack { Text(L("بڕی مەترسی")); Spacer(); Text(String(format: "$%.2f", money)) }
                HStack {
                    Text(L("قەبارەی مامەڵە")); Spacer()
                    Text(String(format: "%.2f lot", lots)).font(.k(.title2).bold()).foregroundStyle(Theme.accent)
                }
                if perLot > 0 && lots < 0.01 { Text(L("مەترسییەکە بۆ 0.01 lot زۆر کەمە")).foregroundStyle(.orange) }
                Text(L("قەبارەی کۆنتراکت لای برۆکەرەکەت بپشکنە")).font(.k(.caption)).foregroundStyle(.secondary)
            }
        }
        .themed()
        .navigationTitle(L("ژمێرەری Lot"))
        .onAppear { symbol = current }
    }
}

struct SessionsView: View {
    private let sessions = [(L("سیدنی"), "Australia/Sydney", 7, 16), (L("تۆکیۆ"), "Asia/Tokyo", 9, 18),
                            (L("لەندەن"), "Europe/London", 8, 17), (L("نیویۆرک"), "America/New_York", 8, 17)]

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            List {
                ForEach(sessions, id: \.0) { s in
                    let state = status(s.1, s.2, s.3, now: context.date)
                    HStack {
                        Circle().fill(state.open ? Theme.accent : Color.gray).frame(width: 9, height: 9)
                        VStack(alignment: textH) {
                            Text(L(s.0)).font(.k(.headline))
                            Text(L(state.open ? L("کراوەیە") : L("داخراوە"))).font(.k(.caption)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing) {
                            Text(L(state.open ? L("دادەخرێت دوای") : L("دەکرێتەوە دوای"))).font(.k(.caption)).foregroundStyle(.secondary)
                            Text(clock(state.left)).font(.k(.body).monospacedDigit())
                        }
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .themed()
        }
        .navigationTitle(L("کاتەکانی بازاڕ"))
    }

    // کاتی ناوخۆی هەر شارێک، بۆیە گۆڕانی کاتی هاوینە خۆی حیساب دەکرێت. پشووەکان حیساب ناکرێن
    private func status(_ zone: String, _ from: Int, _ to: Int, now: Date) -> (open: Bool, left: TimeInterval) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: zone) ?? .current
        for offset in 0...4 {
            guard let day = cal.date(byAdding: .day, value: offset, to: now), !cal.isDateInWeekend(day),
                  let start = cal.date(bySettingHour: from, minute: 0, second: 0, of: day),
                  let end = cal.date(bySettingHour: to, minute: 0, second: 0, of: day),
                  now < end else { continue }
            return now >= start ? (true, end.timeIntervalSince(now)) : (false, start.timeIntervalSince(now))
        }
        return (false, 0)
    }

    private func clock(_ t: TimeInterval) -> String {
        let s = Int(t)
        return String(format: "%02d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
    }
}

struct TradeRecord: Codable, Identifiable {
    var id: String { "\(symbol)-\(time)" }
    let symbol: String
    let time: Int64
    let buy: Bool
    let entry, sl, tp: Double
    let name: String
    var result: Int
}

enum HistoryStore {
    static func load() -> [TradeRecord] {
        guard let data = UserDefaults.standard.data(forKey: "history") else { return [] }
        return (try? JSONDecoder().decode([TradeRecord].self, from: data)) ?? []
    }

    static func record(_ signals: [Signal], symbol: String, dataStart: Int64, outcome: (Signal) -> Int) {
        var all = load()
        for s in signals {
            // ئەنجام تەنها کاتێک دیاری دەکرێت کە داتاکە لە کاتی سیگنالەکەوە دەست پێ بکات
            let result = dataStart <= s.time ? outcome(s) : 0
            if let i = all.firstIndex(where: { $0.symbol == symbol && $0.time == s.time }) {
                if all[i].result == 0 { all[i].result = result }
            } else {
                all.append(TradeRecord(symbol: symbol, time: s.time, buy: s.isBuy, entry: s.entry,
                                       sl: s.sl, tp: s.tp, name: s.name, result: result))
            }
        }
        all.sort { $0.time > $1.time }
        UserDefaults.standard.set(try? JSONEncoder().encode(Array(all.prefix(500))), forKey: "history")
    }
}

struct HistoryView: View {
    @AppStorage("isVIP") private var isVIP = false
    @State private var records: [TradeRecord] = []
    @State private var days = 0

    var body: some View {
        List {
            if !isVIP {
                Text(L("🔒 سیگنالەکان تەنها بۆ VIP ـن"))
            } else {
                let since = days == 0 ? 0 : Int64((Date().timeIntervalSince1970 - Double(days) * 86400) * 1000)
                let shown = records.filter { $0.time >= since }
                let wins = shown.filter { $0.result == 1 }
                let losses = shown.filter { $0.result == -1 }
                let net = (wins + losses).reduce(0.0) { sum, r in
                    sum + Double(r.result) * abs((r.result == 1 ? r.tp : r.sl) - r.entry) / pipSize(r.symbol)
                }
                Picker("", selection: $days) {
                    Text(L("هەفتە")).tag(7)
                    Text(L("مانگ")).tag(30)
                    Text(L("هەموو")).tag(0)
                }.pickerStyle(.segmented)
                let closed = wins.count + losses.count
                let totalR = wins.reduce(0.0) { $0 + abs($1.tp - $1.entry) / max(abs($1.entry - $1.sl), 1e-9) } - Double(losses.count)
                Section {
                    row(L("ڕێژەی بردنەوە"), closed > 0 ? "\(wins.count * 100 / closed)%" : "—")
                    row("TP / SL", "\(wins.count) / \(losses.count)")
                    row(L("کۆی پیپ"), String(format: "%+.0f", net))
                    row(L("کۆی R"), String(format: "%+.1f", totalR))
                    Text(L("تەنها ئەو سیگنالانە تۆمار دەکرێن کە ئەپەکە بینیونی")).font(.k(.caption)).foregroundStyle(.secondary)
                }
                ForEach(shown) { r in
                    HStack {
                        VStack(alignment: textH) {
                            Text("\(r.buy ? "BUY" : "SELL") · \(r.symbol)").font(.k(.subheadline).bold())
                            Text(Date(timeIntervalSince1970: Double(r.time) / 1000), format: .dateTime.month().day().hour().minute())
                                .font(.k(.caption)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(r.result == 1 ? "TP ✓" : r.result == -1 ? "SL ✕" : L("چالاک"))
                            .foregroundStyle(r.result == 1 ? Theme.accent : r.result == -1 ? Theme.sell : .gray)
                    }
                }
            }
        }
        .themed()
        .navigationTitle(L("مێژوو و ئامار"))
        .onAppear { records = HistoryStore.load() }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack { Text(L(title)); Spacer(); Text(value).font(.k(.title3).bold().monospacedDigit()) }
    }
}

struct JournalEntry: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    let symbol: String
    let buy: Bool
    let lots, entry, exit: Double
    let note: String

    var profit: Double { dollarMove(symbol, from: entry, to: exit) * lots * (buy ? 1 : -1) }
}

struct JournalView: View {
    @AppStorage("journal") private var stored = Data()
    @State private var symbol = "XAU/USD"
    @State private var buy = true
    @State private var lots = ""
    @State private var entry = ""
    @State private var exit = ""
    @State private var note = ""

    private var entries: [JournalEntry] { (try? JSONDecoder().decode([JournalEntry].self, from: stored)) ?? [] }
    private func save(_ list: [JournalEntry]) { stored = (try? JSONEncoder().encode(list)) ?? stored }

    var body: some View {
        let list = entries
        let total = list.reduce(0) { $0 + $1.profit }
        Form {
            Section {
                HStack {
                    Text(L("کۆی قازانج و زیان")); Spacer()
                    Text(String(format: "%+.2f $", total)).font(.k(.title3).bold()).foregroundStyle(total < 0 ? Theme.sell : Theme.accent)
                }
            }
            Section(header: H(L("مامەڵەی نوێ"))) {
                Picker(L("جووتە دراو"), selection: $symbol) { ForEach(tradeSymbols, id: \.self) { Text($0) } }
                Picker("", selection: $buy) { Text("BUY").tag(true); Text("SELL").tag(false) }.pickerStyle(.segmented)
                field("Lot", $lots)
                field(L("نرخی چوونەژوورەوە"), $entry)
                field(L("نرخی دەرچوون"), $exit)
                TextField(L("تێبینی"), text: $note)
                Button(L("زیادکردن")) {
                    save([JournalEntry(symbol: symbol, buy: buy, lots: number(lots), entry: number(entry),
                                       exit: number(exit), note: note)] + list)
                    lots = ""; entry = ""; exit = ""; note = ""
                }
                .disabled(number(lots) <= 0 || number(entry) <= 0 || number(exit) <= 0)
            }
            Section {
                if list.isEmpty { Text(L("هیچ مامەڵەیەک نییە")).foregroundStyle(.secondary) }
                ForEach(list) { t in
                    HStack {
                        VStack(alignment: textH) {
                            Text("\(t.buy ? "BUY" : "SELL") \(String(format: "%.2f", t.lots)) · \(t.symbol)").font(.k(.subheadline).bold())
                            Text(t.date, format: .dateTime.month().day()).font(.k(.caption)).foregroundStyle(.secondary)
                            if !t.note.isEmpty { Text(t.note).font(.k(.caption)) }
                        }
                        Spacer()
                        Text(String(format: "%+.2f $", t.profit)).foregroundStyle(t.profit < 0 ? Theme.sell : Theme.accent)
                    }
                }
                .onDelete { offsets in
                    var copy = list
                    copy.remove(atOffsets: offsets)
                    save(copy)
                }
            }
        }
        .themed()
        .navigationTitle(L("دەفتەری مامەڵە"))
    }
}
