import Foundation

final class WebSocketManager: NSObject, URLSessionWebSocketDelegate, @unchecked Sendable {
    private var task: URLSessionWebSocketTask?
    private var session: URLSession?
    private let symbol: String
    private let apiKey: String
    private var isReceiving = false

    var onTick: (@Sendable (Double, Int64) -> Void)?
    var onStateChange: (@Sendable (Bool) -> Void)?

    private(set) var connected: Bool = false

    init(symbol: String, apiKey: String) {
        self.symbol = symbol
        self.apiKey = apiKey
        super.init()
    }

    func connect() {
        disconnect()
        guard !apiKey.isEmpty else {
            onStateChange?(false)
            return
        }
        var comps = URLComponents(string: "wss://ws.twelvedata.com/v1/quotes/price")!
        comps.queryItems = [.init(name: "apikey", value: apiKey)]
        guard let url = comps.url else {
            onStateChange?(false)
            return
        }

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        task = session?.webSocketTask(with: url)
        task?.resume()
        isReceiving = true
        receiveLoop()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.sendSubscribe()
        }
    }

    private func sendSubscribe() {
        guard let task = task else { return }
        let payload: [String: Any] = [
            "action": "subscribe",
            "params": ["symbols": symbol]
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload),
           let str = String(data: data, encoding: .utf8) {
            task.send(.string(str)) { _ in }
        }
    }

    /// TwelveData داوای heartbeat دەکات تا پەیوەندی نەپچڕێت
    func sendHeartbeat() {
        task?.send(.string("{\"action\":\"heartbeat\"}")) { _ in }
    }

    private func receiveLoop() {
        guard isReceiving, let task = task else { return }
        task.receive { [weak self] result in
            guard let self = self, self.isReceiving else { return }
            switch result {
            case .success(let message):
                switch message {
                case .string(let s):
                    self.handleMessage(s)
                case .data(let d):
                    if let s = String(data: d, encoding: .utf8) {
                        self.handleMessage(s)
                    }
                @unknown default:
                    break
                }
                self.receiveLoop()
            case .failure:
                self.connected = false
                self.onStateChange?(false)
                self.isReceiving = false
            }
        }
    }

    private func handleMessage(_ text: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }

        let event = (json["event"] as? String)?.lowercased() ?? ""
        if event == "price" {
            if let price = (json["price"] as? NSNumber)?.doubleValue {
                let tsSec: Double
                if let tsNum = json["timestamp"] as? NSNumber {
                    tsSec = tsNum.doubleValue
                } else {
                    tsSec = Date().timeIntervalSince1970
                }
                let tsMs = Int64(tsSec * 1000)
                if !connected {
                    connected = true
                    onStateChange?(true)
                }
                onTick?(price, tsMs)
            }
        } else if event == "error" || (json["status"] as? String)?.lowercased() == "error" {
            connected = false
            onStateChange?(false)
            disconnect()
        }
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        sendSubscribe()
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        connected = false
        isReceiving = false
        onStateChange?(false)
    }

    func disconnect() {
        isReceiving = false
        connected = false
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        session?.invalidateAndCancel()
        session = nil
    }

    deinit {
        disconnect()
    }
}
