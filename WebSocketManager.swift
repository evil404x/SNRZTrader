import Foundation

final class WebSocketManager: NSObject, URLSessionWebSocketDelegate {
    private var task: URLSessionWebSocketTask?
    private var onMessage: ((Candle) -> Void)?
    private let apiKey = "YOUR_TWELVEDATA_API_KEY"

    func connect(symbols: [String], onMessage: @escaping (Candle) -> Void) {
        self.onMessage = onMessage
        let url = URL(string: "wss://ws.twelvedata.com/v1/quotes/price?apikey=\(apiKey)")!
        let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        task = session.webSocketTask(with: url)
        task?.resume()
        subscribe(symbols: symbols)
        receiveLoop()
    }

    private func subscribe(symbols: [String]) {
        let payload: [String: Any] = [
            "action": "subscribe",
            "params": ["symbols": symbols.joined(separator: ",")]
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload),
           let str = String(data: data, encoding: .utf8) {
            task?.send(.string(str)) { _ in }
        }
    }

    private func receiveLoop() {
        task?.receive { [weak self] result in
            guard let self = self else { return }
            if case .success(.string(let s)) = result,
               let data = s.data(using: .utf8),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let price = json["price"] as? Double,
               let ts = json["timestamp"] as? Int64 {
                let c = Candle(time: ts * 1000, open: price,
                               high: price, low: price, close: price)
                self.onMessage?(c)
            }
            self.receiveLoop()
        }
    }

    func disconnect() { task?.cancel(with: .goingAway, reason: nil) }
}