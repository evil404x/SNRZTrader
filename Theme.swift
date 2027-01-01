import SwiftUI

enum Theme {
    static let bg = Color(red: 0.043, green: 0.055, blue: 0.09)
    static let card = Color(red: 0.09, green: 0.11, blue: 0.17)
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
                        ScrollView {
                            VStack(spacing: 20) {
                                Image(systemName: pages[i].0)
                                    .font(.system(size: 56, weight: .semibold))
                                    .foregroundStyle(.black)
                                    .frame(width: 128, height: 128)
                                    .background(LinearGradient(colors: [Theme.gold, Theme.gold.opacity(0.6)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 36))
                                    .shadow(color: Theme.gold.opacity(0.35), radius: 24)
                                    .offset(y: float ? -6 : 6)
                                Text(pages[i].1).font(.k(.largeTitle))
                                Text(pages[i].2).font(.k(.body)).multilineTextAlignment(.center).foregroundStyle(.secondary)
                                if i == pages.count - 1 { VIPFeatures(unlocked: false) }
                            }
                            .padding(.horizontal, 24).padding(.top, 48).padding(.bottom, 56)
                        }.tag(i)
                    }
                }
                .tabViewStyle(.page)
                BigButton(title: page == pages.count - 1 ? L("دەست پێ بکە") : L("دواتر")) {
                    if page >= pages.count - 1 { done() } else { withAnimation(.spring()) { page += 1 } }
                }
                .padding(.horizontal, 24).padding(.top, 8)
                Button { done() } label: {
                    Text(L("تێپەڕاندن")).font(.k(.subheadline)).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                }
            }
        }
        .onAppear { withAnimation(.easeInOut(duration: 1.8).repeatForever()) { float = true } }
    }
}
