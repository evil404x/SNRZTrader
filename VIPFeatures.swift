import SwiftUI

/// دوگمەی سەرەکی: هەموو جەستەکەی دەکلیک دەبێت
struct BigButton: View {
    let title: String
    var color = Theme.gold
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.k(.headline)).foregroundStyle(.black)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(color, in: RoundedRectangle(cornerRadius: 16))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// لیستی تایبەتمەندییەکانی VIP
struct VIPFeatures: View {
    let unlocked: Bool
    private let items = [
        ("bell.badge.fill", "هەموو سیگنالەکان", "ئاسایی: تەنها ٢ سیگنال لە ڕۆژێکدا"),
        ("mic.fill", "دەنگی کوردی", "ئاگادارییەکان بە دەنگ"),
        ("shield.lefthalf.filled", "ژمێرەری مەترسی", "مەترسییەکەت بزانە"),
        ("film", "فیلمی سیگنال", "سیگنالەکان ببینەوە"),
        ("play.rectangle", "ڕاهێنانی Replay", "ڕاهێنان لەسەر بازاڕی ڕابردوو"),
        ("exclamationmark.bubble", "دەفتەری هەڵە", "لە هەڵەکانت فێربە"),
        ("calendar", "نەخشەی کاتژمێر", "باشترین کاتەکان"),
        ("checklist", "کارنامەی زۆن", "ئەنجامی هەر جۆرە زۆنێک")]
    var body: some View {
        VStack(spacing: 10) {
            Label("VIP", systemImage: "crown.fill").font(.k(.title2)).foregroundStyle(Theme.gold)
            ForEach(items, id: \.1) { i in
                HStack(spacing: 12) {
                    Image(systemName: i.0).foregroundStyle(Theme.gold)
                        .frame(width: 42, height: 42)
                        .background(Theme.gold.opacity(0.14), in: Circle())
                    VStack(alignment: textH, spacing: 2) {
                        Text(L(i.1)).font(.k(.headline))
                        Text(L(i.2)).font(.k(.caption)).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: textF)
                    Image(systemName: unlocked ? "checkmark.circle.fill" : "lock.fill")
                        .foregroundStyle(unlocked ? Theme.accent : .secondary)
                }
                .padding(12)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// بەشی داخراو تەنها بۆ VIP
struct VIPGate<Content: View>: View {
    @AppStorage("isVIP") private var isVIP = false
    @ViewBuilder let content: () -> Content
    var body: some View {
        if isVIP { content() }
        else {
            ScrollView {
                VIPFeatures(unlocked: false).padding(20)
                H(L("بۆ کردنەوە، لە بەشی VIP کۆدەکەت چالاک بکە."))
                    .padding(.horizontal, 20)
            }
            .background(Theme.bg.ignoresSafeArea())
        }
    }
}

/// دوای بوون بە VIP: لینکی چەناڵی تایبەت
struct VIPChannelCard: View {
    @ObservedObject var account: AccountStore
    var body: some View {
        VStack(spacing: 10) {
            Text(L("پیرۆزە، تۆ VIP ـیت! جۆینی ئەم چەناڵە بکە، ئیتر سیگنالەکانت لەوێ دەبینی.")).font(.k(.headline)).multilineTextAlignment(.center)
            if let url = account.vipLink {
                Link(destination: url) {
                    Label(L("جۆینی چەناڵی VIP"), systemImage: "paperplane.fill")
                        .font(.k(.headline)).foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Theme.gold, in: RoundedRectangle(cornerRadius: 16))
                        .contentShape(Rectangle())
                }
            } else {
                BigButton(title: L("وەرگرتنی لینک")) { Task { await account.loadVIPLink() } }
            }
        }
        .padding(16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
        .task { await account.loadVIPLink() }
    }
}
