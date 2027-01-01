import SwiftUI
import AuthenticationServices

let apiURL = "https://kivorabrands.com/api.php"

struct Me: Decodable { let email, username: String; let vip: Bool }

struct ProfileInfo: Decodable {
    struct Login: Decodable, Hashable { let model, ip, seen: String; let me: Bool }
    let avatar: String
    let haspass, google: Bool
    let logins: [Login]
}

@MainActor
final class AccountStore: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    @Published var me: Me? {
        didSet { UserDefaults.standard.set(me?.vip == true, forKey: "isVIP") }
    }
    @Published var message = ""
    @Published var info: ProfileInfo?
    @Published var vipLink: URL?

    func loadVIPLink() async {
        do {
            let d = try await call("viplink")
            vipLink = try JSONDecoder().decode([String: String].self, from: d)["url"].flatMap(URL.init(string:))
        } catch { message = error.localizedDescription }
    }

    func loadInfo() async {
        if let d = try? await call("profile") { info = try? JSONDecoder().decode(ProfileInfo.self, from: d) }
    }

    func change(_ action: String, _ body: [String: String]) async -> Bool {
        do {
            let d = try await call(action, body)
            if let t = (try? JSONDecoder().decode([String: String].self, from: d))?["token"] { token = t }
            if action == "delete" { logout() } else { await refresh(); await loadInfo(); message = L("پاشەکەوت کرا ✓") }
            return true
        } catch { message = error.localizedDescription; return false }
    }
    private var token: String {
        get { Vault.get("token") ?? UserDefaults.standard.string(forKey: "authToken") ?? "" }
        set { Vault.set("token", newValue); UserDefaults.standard.removeObject(forKey: "authToken") }
    }
    private var web: ASWebAuthenticationSession?

    private func call(_ action: String, _ body: [String: String]? = nil) async throws -> Data {
        var r = URLRequest(url: URL(string: "\(apiURL)?a=\(action)")!)
        r.setValue(token, forHTTPHeaderField: "X-Token")
        r.setValue(Vault.device, forHTTPHeaderField: "X-Device")
        r.setValue(deviceModel, forHTTPHeaderField: "X-Model")
        if let body { r.httpMethod = "POST"; r.httpBody = try JSONEncoder().encode(body) }
        let (data, response) = try await URLSession.shared.data(for: r)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            if code == 401 && action == "me" { token = ""; me = nil }
            let text = (try? JSONDecoder().decode([String: String].self, from: data))?["error"]
            throw NSError(domain: "api", code: code, userInfo: [NSLocalizedDescriptionKey: text ?? "\(L("هەڵەی سێرڤەر")) \(code)"])
        }
        return data
    }

    func refresh() async {
        guard !token.isEmpty else { return }
        do { me = try JSONDecoder().decode(Me.self, from: try await call("me")); message = "" }
        catch { message = error.localizedDescription }
    }

    func submit(_ action: String, _ body: [String: String]) async {
        do {
            let data = try await call(action, body)
            token = try JSONDecoder().decode([String: String].self, from: data)["token"] ?? ""
            await refresh()
        } catch { message = error.localizedDescription }
    }

    func google() {
        web = ASWebAuthenticationSession(url: URL(string: "\(apiURL)?a=google")!, callbackURLScheme: "snrz") { url, _ in
            guard let url, let t = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "token" })?.value else { return }
            Task { @MainActor in self.token = t; await self.refresh() }
        }
        web?.presentationContextProvider = self
        web?.start()
    }

    func redeem(_ code: String) async {
        do {
            _ = try await call("redeem", ["code": code])
            await refresh()
            message = L("VIP چالاک کرا ✓")
        } catch { message = error.localizedDescription }
    }

    func logout() { token = ""; me = nil; info = nil; message = ""; vipLink = nil }

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
        }
    }
}

struct LoginSections: View {
    @ObservedObject var account: AccountStore
    @State private var register = false
    @State private var email = ""
    @State private var user = ""
    @State private var pass = ""

    var body: some View {
        Section(register ? L("دروستکردنی هەژمار") : L("چوونەژوورەوە")) {
            TextField(register ? L("ئیمێل") : L("ئیمێل یان یوزەر"), text: $email)
            if register { TextField(L("یوزەر"), text: $user) }
            SecureField(L("پاسوۆرد"), text: $pass)
            Button(register ? L("تۆمارکردن") : L("چوونەژوورەوە")) {
                Task {
                    await account.submit(register ? "register" : "login",
                        register ? ["email": email, "username": user, "password": pass] : ["login": email, "password": pass])
                }
            }
            Button(L("بەردەوامبە بە Google")) { account.google() }
            Button(register ? L("هەژمارم هەیە") : L("هەژماری نوێ")) { register.toggle() }
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
    }
}
