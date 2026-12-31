import SwiftUI

enum Theme {
    static let bg = Color(red: 0.035, green: 0.04, blue: 0.06)
    static let card = Color(red: 0.08, green: 0.09, blue: 0.13)
    static let accent = Color(red: 0.18, green: 0.90, blue: 0.66)
    static let sell = Color(red: 1.0, green: 0.36, blue: 0.45)
    static let gold = Color(red: 0.96, green: 0.78, blue: 0.36)
}

extension View {
    func themed() -> some View {
        scrollContentBackground(.hidden).background(Theme.bg).tint(Theme.accent)
    }
}

/// فێرکاری یەکەم جار
struct IntroView: View {
    let done: () -> Void
    @State private var page = 0
    @State private var float = false
    private var pages: [(String, String, String)] {
        let icons = ["chart.xyaxis.line", "bell.badge.fill", "crown.fill", "sparkles"]
        let fallback = "چارتی زیندوو|زۆن و سیگنالەکان لەسەر چارتن\nسیگنالی تەواو|Entry، SL و TP لە یەک کارتدا\nVIP|تاجی سەرەوە دابگرە"
        let server = UserDefaults.standard.string(forKey: "intro")
        let text = (UserDefaults.standard.string(forKey: "lang") ?? "ku") == "ku" ? (server ?? fallback) : L(fallback)
        return text.split(separator: "\n").enumerated().map { i, line in
            let p = line.split(separator: "|", maxSplits: 1).map(String.init)
            return (icons[i % icons.count], p.first ?? "", p.count > 1 ? p[1] : "")
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.bg, Theme.card], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack {
                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { i in
                        VStack(spacing: 22) {
                            Image(systemName: pages[i].0)
                                .font(.system(size: 68, weight: .light))
                                .foregroundStyle(LinearGradient(colors: [Theme.accent, .cyan], startPoint: .top, endPoint: .bottom))
                                .frame(width: 160, height: 160)
                                .background(Circle().fill(Theme.accent.opacity(0.12)).scaleEffect(float ? 1.15 : 0.85).blur(radius: 6))
                                .rotation3DEffect(.degrees(float ? 12 : -12), axis: (x: 0, y: 1, z: 0))
                                .offset(y: float ? -10 : 10)
                            Text(pages[i].1).font(.title.bold())
                            Text(pages[i].2).multilineTextAlignment(.center).foregroundStyle(.secondary).padding(.horizontal, 36)
                        }.tag(i)
                    }
                }
                .tabViewStyle(.page)
                Button(page == pages.count - 1 ? L("دەست پێ بکە") : L("دواتر")) {
                    if page == pages.count - 1 { done() } else { withAnimation(.spring()) { page += 1 } }
                }
                .font(.headline).foregroundStyle(.black)
                .frame(maxWidth: .infinity).padding(16)
                .background(Theme.accent, in: Capsule()).padding(24)
            }
        }
        .onAppear { withAnimation(.easeInOut(duration: 1.8).repeatForever()) { float = true } }
    }
}
