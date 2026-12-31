import SwiftUI

struct AccountView: View {
    @StateObject private var account = AccountStore()
    @AppStorage("isVIP") private var isVIP = false
    @State private var register = false
    @State private var email = ""
    @State private var user = ""
    @State private var pass = ""
    @State private var code = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let me = account.me { profile(me) } else { login }
                if !account.message.isEmpty {
                    Text(account.message).font(.footnote).foregroundStyle(Theme.sell)
                }
            }
            .padding(20)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .task(id: isVIP) { await account.refresh() }
    }

    @ViewBuilder private func profile(_ me: Me) -> some View {
        VStack(spacing: 10) {
            Text(String(me.username.prefix(1)).uppercased())
                .font(.largeTitle.bold()).foregroundStyle(.black)
                .frame(width: 84, height: 84)
                .background(me.vip ? Theme.gold : Theme.accent, in: Circle())
            Text(me.username).font(.title2.bold())
            Text(me.email).font(.subheadline).foregroundStyle(.secondary)
            Label(me.vip ? L("ئەندامی VIP") : L("هەژماری ئاسایی"), systemImage: me.vip ? "crown.fill" : "person.fill")
                .font(.caption.bold()).foregroundStyle(me.vip ? Theme.gold : .secondary)
        }
        .frame(maxWidth: .infinity).padding(24)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 24))
        TextField(L("کۆدی VIP"), text: $code)
            .textInputAutocapitalization(.characters).autocorrectionDisabled()
            .padding(15).background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
        main(L("چالاککردنی کۆد")) { Task { await account.redeem(code); code = "" } }
        Button(L("نوێکردنەوە")) { Task { await account.refresh() } }.tint(Theme.accent)
        Button(L("چوونەدەرەوە"), role: .destructive) { account.logout() }.padding(8)
    }

    @ViewBuilder private var login: some View {
        Text(register ? L("هەژماری نوێ") : L("بەخێربێیتەوە")).font(.largeTitle.bold())
        Picker("", selection: $register) {
            Text(L("چوونەژوورەوە")).tag(false)
            Text(L("تۆمارکردن")).tag(true)
        }.pickerStyle(.segmented)
        Group {
            TextField(register ? L("ئیمێل") : L("ئیمێل یان یوزەر"), text: $email)
            if register { TextField(L("یوزەر"), text: $user) }
            SecureField(L("پاسوۆرد"), text: $pass)
        }
        .textInputAutocapitalization(.never).autocorrectionDisabled()
        .padding(15).background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
        main(register ? L("دروستکردنی هەژمار") : L("بچۆ ژوورەوە")) {
            Task {
                await account.submit(register ? "register" : "login",
                    register ? ["email": email, "username": user, "password": pass] : ["login": email, "password": pass])
            }
        }
        Button(L("بەردەوامبە بە Google")) { account.google() }.tint(Theme.accent)
    }

    private func main(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.headline).foregroundStyle(.black)
                .frame(maxWidth: .infinity).padding(15)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 14))
        }
    }
}
