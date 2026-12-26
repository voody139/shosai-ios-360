import Foundation

// JSON-RPC 2.0 MCP client, mirroring McpClient.kt from the 3.6.0 APK:
// initialize + notifications/initialized handshake, tools/list with cursor
// pagination, tools/call, Mcp-Session-Id header, 401 -> access key.

final class McpClient {
    static let shared = McpClient()

    private var sessions: [String: String] = [:]
    private var toolCache: [String: [(name: String, description: String, schema: String)]] = [:]

    private init() {}

    private func send(url: URL, payload: [String: Any], accessKey: String, session: String?) async -> (Data?, HTTPURLResponse?) {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue("2025-06-18", forHTTPHeaderField: "MCP-Protocol-Version")
        request.setValue("ShosAI/3.6.0 iOS", forHTTPHeaderField: "User-Agent")
        if !accessKey.isEmpty {
            request.setValue("Bearer \(accessKey)", forHTTPHeaderField: "Authorization")
        }
        if let session {
            request.setValue(session, forHTTPHeaderField: "Mcp-Session-Id")
        }
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else { return (nil, nil) }
        request.httpBody = body
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            return (data, response as? HTTPURLResponse)
        } catch {
            return (nil, nil)
        }
    }

    private func parse(_ data: Data?, contentType: String?) -> [String: Any]? {
        guard let data, !data.isEmpty else { return nil }
        if let ct = contentType, ct.lowercased().contains("text/event-stream") {
            guard let text = String(data: data, encoding: .utf8) else { return nil }
            for line in text.split(separator: "\n") where line.hasPrefix("data:") {
                let json = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                if let obj = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any],
                   obj["result"] != nil || obj["error"] != nil {
                    return obj
                }
            }
            return nil
        }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    func handshake(url: URL, accessKey: String) async -> Bool {
        let initPayload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": 1,
            "method": "initialize",
            "params": [
                "protocolVersion": "2025-06-18",
                "capabilities": [String: Any](),
                "clientInfo": ["name": "ShosAI", "version": "3.6.0"]
            ]
        ]
        let (data, http) = await send(url: url, payload: initPayload, accessKey: accessKey, session: nil)
        guard let http, (200..<300).contains(http.statusCode) else {
            if let http, http.statusCode == 401 {
                return false
            }
            return false
        }
        if let sid = http.value(forHTTPHeaderField: "Mcp-Session-Id") {
            sessions[url.absoluteString] = sid
        }
        guard let object = parse(data, contentType: http.value(forHTTPHeaderField: "Content-Type")),
              object["result"] != nil else { return false }

        _ = await send(url: url, payload: ["jsonrpc": "2.0", "method": "notifications/initialized"],
                       accessKey: accessKey, session: sessions[url.absoluteString])
        _ = await listTools(url: url, accessKey: accessKey)
        return true
    }

    func listTools(url: URL, accessKey: String) async -> [(name: String, description: String, schema: String)] {
        var collected: [(name: String, description: String, schema: String)] = []
        var cursor: String?
        for _ in 0..<10 {
            var params: [String: Any] = [:]
            if let cursor { params["cursor"] = cursor }
            let payload: [String: Any] = ["jsonrpc": "2.0", "id": 2, "method": "tools/list", "params": params]
            let (data, http) = await send(url: url, payload: payload, accessKey: accessKey,
                                          session: sessions[url.absoluteString])
            guard let http, (200..<300).contains(http.statusCode) else { break }
            guard let object = parse(data, contentType: http.value(forHTTPHeaderField: "Content-Type")),
                  let result = object["result"] as? [String: Any],
                  let tools = result["tools"] as? [[String: Any]] else { break }
            for t in tools {
                let name = t["name"] as? String ?? ""
                let desc = t["description"] as? String ?? ""
                let schema = (t["inputSchema"] as? [String: Any])
                    .flatMap { try? JSONSerialization.data(withJSONObject: $0) }
                    .flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
                collected.append((name, desc, schema))
            }
            cursor = result["nextCursor"] as? String
            if cursor == nil { break }
        }
        toolCache[url.absoluteString] = collected
        return collected
    }

    func call(url: URL, tool: String, arguments: String, accessKey: String) async -> (String, Bool) {
        var argObject: [String: Any] = [:]
        if let data = arguments.data(using: .utf8),
           let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            argObject = parsed
        }
        let payload: [String: Any] = [
            "jsonrpc": "2.0", "id": 3, "method": "tools/call",
            "params": ["name": tool, "arguments": argObject]
        ]
        let (data, http) = await send(url: url, payload: payload, accessKey: accessKey,
                                      session: sessions[url.absoluteString])
        guard let http else {
            return ("No answer from the plugin server.", false)
        }
        if http.statusCode == 401 {
            return ("This plugin needs an access key.", false)
        }
        guard (200..<300).contains(http.statusCode) else {
            return ("The server answered HTTP \(http.statusCode).", false)
        }
        guard let object = parse(data, contentType: http.value(forHTTPHeaderField: "Content-Type")) else {
            return ("This address is not a plugin server.", false)
        }
        if let error = object["error"] as? [String: Any] {
            return (error["message"] as? String ?? "Plugin error.", false)
        }
        guard let result = object["result"] as? [String: Any] else {
            return ("This address is not a plugin server.", false)
        }
        if let content = result["content"] as? [[String: Any]] {
            let texts = content.compactMap { $0["text"] as? String }
            let joined = texts.joined(separator: "\n")
            let isError = (result["isError"] as? Bool) ?? false
            return (joined.isEmpty ? "(empty result)" : String(joined.prefix(ToolRunner.maxOutput)), !isError)
        }
        if let data = try? JSONSerialization.data(withJSONObject: result),
           let s = String(data: data, encoding: .utf8) {
            return (String(s.prefix(ToolRunner.maxOutput)), true)
        }
        return ("(empty result)", true)
    }
}
