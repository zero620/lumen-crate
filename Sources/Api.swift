import Foundation

enum Api {
    static var base: String { UserDefaults.standard.string(forKey: "base") ?? "" }
    static var token: String { UserDefaults.standard.string(forKey: "token") ?? "" }

    static func request(_ path: String, method: String = "GET",
                        body: [String: Any]? = nil, timeout: TimeInterval = 4,
                        completion: @escaping ([String: Any]?) -> Void) {
        guard let url = URL(string: base + path) else { completion(nil); return }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = timeout
        req.setValue(token, forHTTPHeaderField: "X-Token")
        if let body = body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        URLSession.shared.dataTask(with: req) { data, _, _ in
            var obj: [String: Any]? = nil
            if let data = data {
                obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            }
            DispatchQueue.main.async { completion(obj) }
        }.resume()
    }

    static func action(source: String, orderId: String, action: String, words: [String],
                       completion: @escaping (Bool) -> Void) {
        let body: [String: Any] = ["source": source, "order_id": orderId,
                                   "action": action, "words": words]
        request("/api/action", method: "POST", body: body) { obj in
            completion((obj?["ok"] as? Bool) ?? false)
        }
    }

    static func ping(_ baseUrl: String, completion: @escaping (Bool) -> Void) {
        guard let url = URL(string: baseUrl + "/api/ping") else { completion(false); return }
        var req = URLRequest(url: url)
        req.timeoutInterval = 1.5
        URLSession.shared.dataTask(with: req) { data, _, _ in
            let ok = data != nil
            DispatchQueue.main.async { completion(ok) }
        }.resume()
    }

    static func pair(baseUrl: String, code: String,
                     completion: @escaping ([String: Any]?) -> Void) {
        guard let url = URL(string: baseUrl + "/api/pair") else { completion(nil); return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 4
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["code": code])
        URLSession.shared.dataTask(with: req) { data, _, _ in
            var obj: [String: Any]? = nil
            if let data = data {
                obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            }
            DispatchQueue.main.async { completion(obj) }
        }.resume()
    }
}
