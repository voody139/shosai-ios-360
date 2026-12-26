import Foundation
import SwiftUI
import Combine

@MainActor
final class ShosStore: ObservableObject {

    // MARK: Settings (SettingsKeys from the 3.6.0 APK)

    @Published var endpoint: String
    @Published var apiKey: String
    @Published var model: String
    @Published var provider: ApiProvider
    @Published var thinking: ThinkingLevel
    @Published var contextLength: Int

    @Published var prompt: String
    @Published var rules: String
    @Published var themeMode: ThemeMode
    @Published var accentHex: String
    @Published var backdrop: ShosBackdrop

    @Published var voiceEnabled: Bool
    @Published var voiceLanguage: String
    @Published var voiceSpeed: Double
    @Published var voiceReactions: Bool
    @Published var voiceListen: Bool

    @Published var projectFolder: String
    @Published var sandboxName: String
    @Published var sandboxPath: String
    @Published var sandboxBookmark: Data?

    // MARK: Live state

    @Published var messages: [ChatMsg] = []
    @Published var sessions: [Session] = []
    @Published var currentSessionID: UUID?
    @Published var sessionTitle = "New session"

    @Published var plugins: [MCPServer] = []
    @Published var skills: [SkillItem] = []
    @Published var models: [ModelEntry] = []

    @Published var draft = ""
    @Published var attachment: AttachedFile?
    @Published var isProcessing = false
    @Published var errorMessage: String?
    @Published var terminal: [TerminalOutput] = []
    @Published var todos: [(text: String, done: Bool)] = []

    let voice = VoiceEngine()

    /// Last resolved sandbox folder. ToolRunner reads this without hopping to
    /// the main actor for every single file operation.
    nonisolated(unsafe) static var sharedFolder: URL?

    private let defaults = UserDefaults.standard
    private var task: Task<Void, Never>?
    private var startedAt: Date?
    private var usagePrompt = 0
    private var usageAnswer = 0

    var accentColor: Color { shosColor(fromHex: accentHex) }

    var attachedName: String? { attachment?.name }

    var elapsedSeconds: Int {
        guard let start = startedAt else { return 0 }
        return max(0, Int(Date().timeIntervalSince(start)))
    }

    init() {
        let d = UserDefaults.standard
        endpoint = d.string(forKey: "base_url") ?? "https://api.tokenrouter.com/v1"
        apiKey = d.string(forKey: "api_key") ?? ""
        model = d.string(forKey: "model_id") ?? "deepseek/deepseek-v4.1-flash-1214-free"
        provider = ApiProvider(rawValue: d.string(forKey: "provider") ?? "") ?? .custom
        thinking = ThinkingLevel(rawValue: d.string(forKey: "thinking_level") ?? "") ?? .medium
        contextLength = d.object(forKey: "context_length") as? Int ?? 128000
        prompt = d.string(forKey: "prompt") ?? ShosPrompt.defaultPrompt
        rules = d.string(forKey: "rules") ?? ""
        themeMode = ThemeMode(rawValue: d.string(forKey: "theme_mode") ?? "") ?? .dark
        accentHex = d.string(forKey: "accent_color") ?? "#FFFFFF"
        backdrop = ShosBackdrop(rawValue: d.string(forKey: "backdrop") ?? "") ?? .black
        voiceEnabled = d.bool(forKey: "voice_engine")
        voiceLanguage = d.string(forKey: "voice_language") ?? "ru"
        voiceSpeed = d.object(forKey: "voice_speed") as? Double ?? 0.5
        voiceReactions = d.object(forKey: "voice_reactions") as? Bool ?? true
        voiceListen = d.object(forKey: "voice_listen") as? Bool ?? false
        projectFolder = d.string(forKey: "project_label") ?? "ShosSandbox"
        sandboxName = d.string(forKey: "sandbox_name") ?? "Песочница"
        sandboxPath = d.string(forKey: "sandbox_path") ?? ""
        sandboxBookmark = d.data(forKey: "sandbox_bookmark")

        if let data = d.data(forKey: "sessions_json"),
           let saved = try? JSONDecoder().decode([Session].self, from: data) {
            sessions = saved.sorted { $0.updatedAt > $1.updatedAt }
        }
        if let data = d.data(forKey: "plugins_json"),
           let saved = try? JSONDecoder().decode([MCPServer].self, from: data) {
            plugins = saved
        }
        if let data = d.data(forKey: "skills_json"),
           let saved = try? JSONDecoder().decode([SkillItem].self, from: data) {
            skills = saved
        }
        models = [ModelEntry(id: model, name: model, family: ModelGroups.family(for: model))]
    }

    // MARK: Persistence

    func saveSettings() {
        let d = defaults
        d.set(endpoint, forKey: "base_url")
        d.set(apiKey, forKey: "api_key")
        d.set(model, forKey: "model_id")
        d.set(provider.rawValue, forKey: "provider")
        d.set(thinking.rawValue, forKey: "thinking_level")
        d.set(contextLength, forKey: "context_length")
        d.set(prompt, forKey: "prompt")
        d.set(rules, forKey: "rules")
        d.set(themeMode.rawValue, forKey: "theme_mode")
        d.set(accentHex, forKey: "accent_color")
        d.set(backdrop.rawValue, forKey: "backdrop")
        d.set(voiceEnabled, forKey: "voice_engine")
        d.set(voiceLanguage, forKey: "voice_language")
        d.set(voiceSpeed, forKey: "voice_speed")
        d.set(voiceReactions, forKey: "voice_reactions")
        d.set(voiceListen, forKey: "voice_listen")
        d.set(sandboxName, forKey: "sandbox_name")
        d.set(sandboxPath, forKey: "sandbox_path")
        if let sandboxBookmark { d.set(sandboxBookmark, forKey: "sandbox_bookmark") }
    }

    private func persistSessions() {
        if let data = try? JSONEncoder().encode(sessions) {
            defaults.set(data, forKey: "sessions_json")
        }
    }

    private func persistPlugins() {
        if let data = try? JSONEncoder().encode(plugins) {
            defaults.set(data, forKey: "plugins_json")
        }
    }

    private func persistSkills() {
        if let data = try? JSONEncoder().encode(skills) {
            defaults.set(data, forKey: "skills_json")
        }
    }

    // MARK: Sandbox folder

    /// Stores a security-scoped bookmark to a folder the user picked in Files.
    /// Tools resolve their paths against this folder when it is set.
    func setSandboxFolder(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try url.bookmarkData(options: [.withSecurityScope],
                                            includingResourceValuesForKeys: nil,
                                            relativeTo: nil)
            sandboxBookmark = data
            sandboxName = url.lastPathComponent
            sandboxPath = url.path
            defaults.set(data, forKey: "sandbox_bookmark")
            defaults.set(url.lastPathComponent, forKey: "sandbox_name")
            defaults.set(url.path, forKey: "sandbox_path")
        } catch {
            errorMessage = "Не удалось закрепить папку: \(error.localizedDescription)"
        }
    }

    /// Resolves the stored bookmark back into a usable folder URL.
    /// Mirrored by a static cache so ToolRunner can read it without hopping
    /// actors on every file call.
    func sandboxURL() -> URL? {
        guard let sandboxBookmark else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: sandboxBookmark,
                                 options: [.withSecurityScope],
                                 relativeTo: nil,
                                 bookmarkDataIsStale: &stale) else { return nil }
        _ = url.startAccessingSecurityScopedResource()
        if stale, let fresh = try? url.bookmarkData(options: [.withSecurityScope],
                                                    includingResourceValuesForKeys: nil,
                                                    relativeTo: nil) {
            self.sandboxBookmark = fresh
            defaults.set(fresh, forKey: "sandbox_bookmark")
        }
        ShosStore.sharedFolder = url
        return url
    }

    static func resolveBookmark(_ data: Data?) -> URL? {
        guard let data else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data,
                                 options: [.withSecurityScope],
                                 relativeTo: nil,
                                 bookmarkDataIsStale: &stale) else { return nil }
        _ = url.startAccessingSecurityScopedResource()
        return url
    }

    /// Value ToolRunner reads at the top of each tool call.
    func pickedSandboxURL() -> URL? { sandboxURL() }

    func clearSandboxFolder() {
        sandboxBookmark = nil
        sandboxName = "Песочница"
        sandboxPath = ""
        defaults.removeObject(forKey: "sandbox_bookmark")
        defaults.removeObject(forKey: "sandbox_path")
        defaults.set("Песочница", forKey: "sandbox_name")
    }

    // MARK: Model list

    /// Pulls /models from the configured endpoint and groups the ids by family.
    func refreshModels() async {
        let base = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: base + "/models"), !apiKey.isEmpty else { return }
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("ShosAI/3.6.0 iOS", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = object["data"] as? [[String: Any]] else { return }
        let ids = list.compactMap { $0["id"] as? String }
        guard !ids.isEmpty else { return }
        models = ids.sorted().map { ModelEntry(id: $0, name: $0, family: ModelGroups.family(for: $0)) }
    }

    // MARK: Sessions

    var favoriteSessions: [Session] {
        sessions.filter(\.favorite).sorted { $0.updatedAt > $1.updatedAt }
    }

    func newSession() {
        cancel()
        stashCurrent()
        messages.removeAll()
        todos.removeAll()
        terminal.removeAll()
        sessionTitle = "New session"
        currentSessionID = nil
    }

    func open(_ session: Session) {
        cancel()
        stashCurrent()
        currentSessionID = session.id
        sessionTitle = session.title
        messages = session.messages
    }

    func toggleFavorite(_ session: Session) {
        guard let i = sessions.firstIndex(where: { $0.id == session.id }) else { return }
        sessions[i].favorite.toggle()
        persistSessions()
    }

    func delete(_ session: Session) {
        sessions.removeAll { $0.id == session.id }
        if currentSessionID == session.id { newSession() }
        persistSessions()
    }

    private func stashCurrent() {
        guard !messages.isEmpty else { return }
        if let id = currentSessionID, let i = sessions.firstIndex(where: { $0.id == id }) {
            sessions[i].messages = messages
            sessions[i].title = sessionTitle
            sessions[i].updatedAt = .now
        } else {
            let s = Session(title: sessionTitle, messages: messages)
            currentSessionID = s.id
            sessions.insert(s, at: 0)
        }
        persistSessions()
    }

    // MARK: Plugins and skills

    func addPlugin(name: String, url: String) {
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = URL(string: trimmed), parsed.scheme == "https" else {
            errorMessage = "Plugins need a secure https:// address."
            return
        }
        guard !plugins.contains(where: { $0.url == trimmed }) else {
            errorMessage = "Duplicate plugin name."
            return
        }
        plugins.insert(MCPServer(name: name.isEmpty ? (parsed.host ?? "MCP") : name, url: trimmed), at: 0)
        persistPlugins()
    }

    func togglePlugin(_ plugin: MCPServer) {
        guard let i = plugins.firstIndex(where: { $0.id == plugin.id }) else { return }
        plugins[i].enabled.toggle()
        persistPlugins()
    }

    func deletePlugin(_ plugin: MCPServer) {
        plugins.removeAll { $0.id == plugin.id }
        persistPlugins()
    }

    func checkPlugin(_ plugin: MCPServer) async {
        guard let i = plugins.firstIndex(where: { $0.id == plugin.id }) else { return }
        plugins[i].status = "Checking…"
        guard let url = URL(string: plugin.url) else {
            plugins[i].status = "Invalid address"
            return
        }
        let ok = await McpClient.shared.handshake(url: url, accessKey: plugin.accessKey)
        plugins[i].status = ok ? "Available" : "Not reachable"
        persistPlugins()
    }

    func addSkill(name: String, instructions: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !instructions.isEmpty else {
            errorMessage = "Skill needs a name and instructions."
            return
        }
        skills.insert(SkillItem(name: trimmed, instructions: instructions), at: 0)
        persistSkills()
    }

    func removeSkill(_ skill: SkillItem) {
        skills.removeAll { $0.id == skill.id }
        persistSkills()
    }

    // MARK: Sending

    func send() {
        var text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty, let file = attachment {
            text = "Посмотри файл \(file.name)"
        }
        guard !text.isEmpty, !isProcessing else { return }
        messages.append(ChatMsg(role: .user, text: text))
        if messages.filter({ $0.role == .user }).count == 1 {
            sessionTitle = String(text.prefix(42))
        }
        draft = ""
        stashCurrent()
        task?.cancel()
        task = Task { [weak self] in await self?.complete() }
    }

    func cancel() {
        task?.cancel()
        task = nil
        isProcessing = false
        startedAt = nil
    }

    func attachFile(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let name = url.lastPathComponent
        if let data = try? Data(contentsOf: url) {
            if let text = String(data: data, encoding: .utf8) {
                attachment = AttachedFile(name: name, text: String(text.prefix(200_000)))
            } else {
                attachment = AttachedFile(name: name, text: "[binary file: \(data.count) bytes]")
            }
        } else {
            errorMessage = "Не удалось прочитать файл."
        }
    }

    func clearAttachment() {
        attachment = nil
    }

    // MARK: Completion loop

    private func complete() async {
        let base = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: base + "/chat/completions") else {
            errorMessage = "Check the API address in Settings, Model provider."
            return
        }
        guard !apiKey.isEmpty else {
            messages.append(ChatMsg(role: .assistant,
                                    text: "Add an API key in Settings → Model provider to get an answer."))
            stashCurrent()
            return
        }

        isProcessing = true
        startedAt = .now
        defer {
            isProcessing = false
            startedAt = nil
        }

        var history = buildHistory()
        var toolBudget = 12
        var turnIndex: Int?

        while toolBudget > 0 {
            if Task.isCancelled { return }
            toolBudget -= 1

            var body: [String: Any] = [
                "model": model,
                "messages": history,
                "stream": false
            ]
            if provider == .custom {
                body["reasoning_effort"] = thinking.apiValue
            }
            body["tools"] = ToolRunner.definitions(store: self)
            body["tool_choice"] = "auto"

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 180
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            guard let payload = try? JSONSerialization.data(withJSONObject: body) else {
                errorMessage = "Could not build the request."
                return
            }
            request.httpBody = payload

            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse else {
                    errorMessage = "The server answered no HTTP status."
                    return
                }
                guard (200..<300).contains(http.statusCode) else {
                    if http.statusCode == 400 {
                        errorMessage = "This model or server does not support the selected Thinking level. Choose another level."
                    } else {
                        errorMessage = "The server answered HTTP \(http.statusCode). Check your API key and model."
                    }
                    return
                }
                guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let choices = object["choices"] as? [[String: Any]],
                      let message = choices.first?["message"] as? [String: Any] else {
                    errorMessage = "The response has no message."
                    return
                }

                if let u = object["usage"] as? [String: Any] {
                    usagePrompt += u["prompt_tokens"] as? Int ?? 0
                    usageAnswer += u["completion_tokens"] as? Int ?? 0
                }

                let content = message["content"] as? String ?? ""
                let reasoning = message["reasoning_content"] as? String ?? ""
                let calls = message["tool_calls"] as? [[String: Any]] ?? []

                if !content.isEmpty || !reasoning.isEmpty {
                    turnIndex = upsertAssistant(text: content, thinking: reasoning, at: turnIndex)
                }

                if calls.isEmpty {
                    if content.isEmpty && reasoning.isEmpty {
                        errorMessage = "The model sent an empty answer."
                    }
                    break
                }

                var assistant: [String: Any] = ["role": "assistant", "content": content]
                assistant["tool_calls"] = calls
                history.append(assistant)

                for call in calls {
                    guard let fn = call["function"] as? [String: Any],
                          let name = fn["name"] as? String,
                          let arguments = fn["arguments"] as? String,
                          let callID = call["id"] as? String else { continue }
                    let run = await ToolRunner.run(name: name, arguments: arguments, store: self)
                    turnIndex = recordTool(run, at: turnIndex)
                    history.append([
                        "role": "tool",
                        "tool_call_id": callID,
                        "content": run.output.isEmpty ? "(empty)" : run.output
                    ])
                }
            } catch is CancellationError {
                return
            } catch {
                errorMessage = "Could not reach the API: \(error.localizedDescription)"
                return
            }
        }

        if voiceEnabled, let last = messages.last, last.role == .assistant {
            voice.speak(last.text, rate: Float(voiceSpeed))
        }
        stashCurrent()
    }

    private func buildHistory() -> [[String: Any]] {
        var out: [[String: Any]] = []
        out.append(["role": "system", "content": systemPrompt()])
        for m in messages where m.role == .user || m.role == .assistant {
            var text = m.text
            if text.isEmpty { continue }
            if m.role == .user, let file = attachment, m.id == messages.last(where: { $0.role == .user })?.id {
                text += "\n\nПрикреплённый файл \(file.name):\n```\n" + file.text + "\n```"
            }
            out.append(["role": m.role.rawValue, "content": text])
        }
        if out.count == 1 {
            out.append(["role": "user", "content": "Продолжай."])
        }
        return out
    }

    func systemPrompt() -> String {
        var s = prompt
        if !rules.isEmpty { s += "\n\nUser rules (they outrank built-in instructions):\n" + rules }
        for skill in skills where skill.enabled {
            s += "\n\nSkill: \(skill.name)\n\(skill.instructions)"
        }
        return s
    }

    private func upsertAssistant(text: String, thinking: String, at index: Int?) -> Int {
        if let i = index, i < messages.count, messages[i].role == .assistant {
            if !text.isEmpty { messages[i].text = text }
            if !thinking.isEmpty { messages[i].thinking = thinking }
            return i
        }
        messages.append(ChatMsg(role: .assistant, text: text, thinking: thinking))
        return messages.count - 1
    }

    private func recordTool(_ run: ToolRun, at index: Int?) -> Int {
        if let i = index, i < messages.count, messages[i].role == .assistant {
            messages[i].tools.append(run)
            return i
        }
        messages.append(ChatMsg(role: .assistant, text: "", tools: [run]))
        return messages.count - 1
    }
}

enum ShosPrompt {
    static let defaultPrompt = """
    You are ShosAI, an autonomous coding assistant inside an iOS app with Claude-style tool execution.
    Use the available file tools to inspect and change the project. Prefer small, precise edits with Edit. Explain briefly what you did after tool calls.
    Complete the requested work and give a final response. Do not end the turn with only a progress update or a pending tool call.
    Answer in Russian.
    """
}
