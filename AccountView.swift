import SwiftUI

struct AccountView: View {
    @StateObject private var account = AccountStore()
    @AppStorage("isVIP") private var isVIP = false
    @State private var register = false
    @State private var email = ""
    @State private var user = ""
    @State private var pass = ""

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
            Label(me.vip ? "ئەندامی VIP" : "هەژماری ئاسایی", systemImage: me.vip ? "crown.fill" : "person.fill")
                .font(.caption.bold()).foregroundStyle(me.vip ? Theme.gold : .secondary)
        }
        .frame(maxWidth: .infinity).padding(24)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 24))
        main("نوێکردنەوە") { Task { await account.refresh() } }
        Button("چوونەدەرەوە", role: .destructive) { account.logout() }.padding(8)
    }

    @ViewBuilder private var login: some View {
        Text(register ? "هەژماری نوێ" : "بەخێربێیتەوە").font(.largeTitle.bold())
        Picker("", selection: $register) {
            Text("چوونەژوورەوە").tag(false)
            Text("تۆمارکردن").tag(true)
        }.pickerStyle(.segmented)
        Group {
            TextField(register ? "ئیمێل" : "ئیمێل یان یوزەر", text: $email)
            if register { TextField("یوزەر", text: $user) }
            SecureField("پاسوۆرد", text: $pass)
        }
        .textInputAutocapitalization(.never).autocorrectionDisabled()
        .padding(15).background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
        main(register ? "دروستکردنی هەژمار" : "بچۆ ژوورەوە") {
            Task {
                await account.submit(register ? "register" : "login",
                    register ? ["email": email, "username": user, "password": pass] : ["login": email, "password": pass])
            }
        }
        Button("بەردەوامبە بە Google") { account.google() }.tint(Theme.accent)
    }

    private func main(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.headline).foregroundStyle(.black)
                .frame(maxWidth: .infinity).padding(15)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 14))
        }
    }
}
