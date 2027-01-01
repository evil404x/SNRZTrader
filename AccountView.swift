import SwiftUI
import PhotosUI

struct AccountView: View {
    @StateObject private var account = AccountStore()
    @AppStorage("isVIP") private var isVIP = false
    @State private var register = false
    @State private var email = ""
    @State private var user = ""
    @State private var pass = ""

    var body: some View {
        Group {
            if let me = account.me { NavigationView { ProfileForm(account: account, me: me).navigationBarTitleDisplayMode(.inline) }.navigationViewStyle(.stack) }
            else {
                ScrollView {
                    VStack(spacing: 16) {
                        login
                        Text(account.message).font(.k(.footnote)).foregroundStyle(Theme.sell)
                    }
                    .padding(20).frame(maxWidth: 480).frame(maxWidth: .infinity)
                }
            }
        }
        .task(id: isVIP) { await account.refresh() }
    }

    @ViewBuilder private var login: some View {
        Text(register ? L("هەژماری نوێ") : L("بەخێربێیتەوە")).font(.k(.largeTitle).bold())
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
        BigButton(title: L("بەردەوامبە بە Google"), color: .white) { account.google() }
    }

    private func main(_ title: String, _ action: @escaping () -> Void) -> some View {
        BigButton(title: title, color: Theme.accent, action: action)
    }
}

struct ProfileForm: View {
    enum Edit: String, Identifiable { case rename, email, password, delete; var id: String { rawValue } }
    @ObservedObject var account: AccountStore
    let me: Me
    @State private var picking = false
    @State private var photo: PhotosPickerItem?
    @State private var sheet: Edit?
    @State private var code = ""

    var body: some View {
        Form {
            Section {
                VStack(spacing: 10) {
                    Button { picking = true } label: { avatar }.buttonStyle(.plain)
                    Text(me.username).font(.k(.title2))
                    Text(me.email).font(.k(.subheadline)).foregroundStyle(.secondary)
                    Label(me.vip ? L("ئەندامی VIP") : L("هەژماری ئاسایی"), systemImage: me.vip ? "crown.fill" : "person.fill")
                        .font(.k(.caption)).foregroundStyle(me.vip ? Theme.gold : .secondary)
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .background(Theme.card, in: Capsule())
                }
                .frame(maxWidth: .infinity).listRowBackground(Color.clear)
            }
            if me.vip {
                Section { VIPChannelCard(account: account).listRowBackground(Color.clear).listRowInsets(EdgeInsets()) }
            }
            if !me.vip {
                Section(header: H(L("کۆدی VIP"))) {
                    TextField(L("کۆدی VIP"), text: $code).textInputAutocapitalization(.characters).autocorrectionDisabled()
                    BigButton(title: L("چالاککردنی کۆد")) { Task { await account.redeem(code); code = "" } }
                }
            }
            Section {
                NavigationLink { settings } label: { Label(L("ڕێکخستنی هەژمار"), systemImage: "gearshape.fill") }
                NavigationLink { devices } label: { Label(L("مۆبایلەکانی چوونەژوورەوە"), systemImage: "iphone") }
            }
            if !account.message.isEmpty { H(account.message) }
            Section {
                Button { account.logout() } label: {
                    Label(L("چوونەدەرەوە"), systemImage: "rectangle.portrait.and.arrow.right")
                        .frame(maxWidth: .infinity).contentShape(Rectangle())
                }
            }
        }
        .themed()
        .task { await account.loadInfo() }
        .refreshable { await account.refresh(); await account.loadInfo() }
        .photosPicker(isPresented: $picking, selection: $photo, matching: .images)
        .onChange(of: photo) { item in Task { await upload(item) } }
    }

    private var settings: some View {
        Form {
            Section {
                row("person.fill", L("گۆڕینی ناو"), .rename)
                if account.info?.google == false { row("envelope.fill", L("گۆڕینی ئیمێل"), .email) }
                row("lock.fill", L("گۆڕینی پاسوۆرد"), .password)
            }
            Section {
                Button(L("سڕینەوەی هەژمار"), role: .destructive) { sheet = .delete }
            }
        }
        .themed()
        .sheet(item: $sheet) { EditSheet(account: account, edit: $0) }
    }

    private var devices: some View {
        Form {
            ForEach(account.info?.logins ?? [], id: \.self) { l in
                HStack {
                    Image(systemName: "iphone").foregroundStyle(l.me ? Theme.accent : .secondary)
                    VStack(alignment: textH) {
                        Text(l.model)
                        Text("\(l.ip)  \(String(l.seen.prefix(16))) UTC").font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if l.me { Text(L("ئەم مۆبایلە")).font(.k(.caption)).foregroundStyle(Theme.accent) }
                }
            }
            H(L("مۆبایلێک ناناسیت؟ پاسوۆردەکەت بگۆڕە."))
        }
        .themed()
    }

    private var avatar: some View {
        AsyncImage(url: URL(string: account.info?.avatar ?? "")) { $0.resizable().scaledToFill() } placeholder: {
            ZStack {
                me.vip ? Theme.gold : Theme.accent
                Text(String(me.username.prefix(1)).uppercased()).font(.largeTitle.bold()).foregroundStyle(.black)
            }
        }
        .frame(width: 100, height: 100).clipShape(Circle())
        .overlay(alignment: .bottomTrailing) { Image(systemName: "camera.circle.fill").font(.title).foregroundStyle(.white, .black) }
    }

    private func row(_ icon: String, _ title: String, _ edit: Edit) -> some View {
        Button { account.message = ""; sheet = edit } label: {
            HStack { Image(systemName: icon).frame(width: 26); Text(title).foregroundStyle(.white); Spacer(); Image(systemName: "chevron.right").foregroundStyle(.secondary) }
                .contentShape(Rectangle())
        }
    }

    private func upload(_ item: PhotosPickerItem?) async {
        guard let data = try? await item?.loadTransferable(type: Data.self), let img = UIImage(data: data) else { return }
        let side = 512.0, k = side / min(img.size.width, img.size.height)
        let w = img.size.width * k, h = img.size.height * k
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let jpg = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).jpegData(withCompressionQuality: 0.8) { _ in
            img.draw(in: CGRect(x: (side - w) / 2, y: (side - h) / 2, width: w, height: h))
        }
        _ = await account.change("avatar", ["image": jpg.base64EncodedString()])
    }
}

struct EditSheet: View {
    @ObservedObject var account: AccountStore
    let edit: ProfileForm.Edit
    @Environment(\.dismiss) private var dismiss
    @State private var value = ""
    @State private var pass = ""

    var body: some View {
        NavigationView {
            Form {
                if edit != .rename && account.info?.haspass == true { SecureField(L("پاسوۆردی ئێستا"), text: $pass) }
                switch edit {
                case .rename: TextField(L("ناوی نوێ"), text: $value)
                case .email: TextField(L("ئیمێلی نوێ"), text: $value).keyboardType(.emailAddress)
                case .password: SecureField(L("پاسوۆردی نوێ"), text: $value)
                case .delete: H(L("هەژمار و VIP بە یەکجاری دەسڕێنەوە."))
                }
                Button(edit == .delete ? L("سڕینەوەی هەژمار") : L("پاشەکەوت"), role: edit == .delete ? .destructive : nil) {
                    let key = edit == .rename ? "username" : edit == .password ? "new" : "email"
                    Task { if await account.change(edit.rawValue, [key: value, "password": pass]) { dismiss() } }
                }
                if !account.message.isEmpty { H(account.message) }
            }
            .textInputAutocapitalization(.never).autocorrectionDisabled()
            .themed()
            .toolbar { Button(L("داخستن")) { dismiss() } }
        }
    }
}
