import SwiftUI
import AuthenticationServices

let apiURL = "https://kivorabrands.com/snrz/api.php"

struct Me: Decodable { let email, username: String; let vip: Bool }

@MainActor
final class AccountStore: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    @Published var me: Me? {
        didSet { UserDefaults.standard.set(me?.vip == true, forKey: "isVIP") }
    }
    @Published var message = ""
    private var token: String {
        get { UserDefaults.standard.string(forKey: "authToken") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "authToken") }
    }
    private var web: ASWebAuthenticationSession?

    private func call(_ action: String, _ body: [String: String]? = nil) async throws -> Data {
        var r = URLRequest(url: URL(string: "\(apiURL)?a=\(action)")!)
        r.setValue(token, forHTTPHeaderField: "X-Token")
        if let body { r.httpMethod = "POST"; r.httpBody = try JSONEncoder().encode(body) }
        let (data, response) = try await URLSession.shared.data(for: r)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            if code == 401 && action == "me" { token = ""; me = nil }
            let text = (try? JSONDecoder().decode([String: String].self, from: data))?["error"]
            throw NSError(domain: "api", code: code, userInfo: [NSLocalizedDescriptionKey: text ?? "هەڵەی سێرڤەر \(code)"])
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

    func logout() { token = ""; me = nil }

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
        Section(register ? "دروستکردنی هەژمار" : "چوونەژوورەوە") {
            TextField(register ? "ئیمێل" : "ئیمێل یان یوزەر", text: $email)
            if register { TextField("یوزەر", text: $user) }
            SecureField("پاسوۆرد", text: $pass)
            Button(register ? "تۆمارکردن" : "چوونەژوورەوە") {
                Task {
                    await account.submit(register ? "register" : "login",
                        register ? ["email": email, "username": user, "password": pass] : ["login": email, "password": pass])
                }
            }
            Button("بەردەوامبە بە Google") { account.google() }
            Button(register ? "هەژمارم هەیە" : "هەژماری نوێ") { register.toggle() }
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
    }
}
