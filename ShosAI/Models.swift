import Foundation
import SwiftUI

// ShosAI 3.6.0 — data types mirrored from the Android app
// (com.shos.ai, versionName 3.6.0, versionCode 26).

enum ThemeMode: String, CaseIterable, Identifiable, Codable {
    case system, light, dark
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "Системная"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }
}

enum ThinkingLevel: String, CaseIterable, Identifiable, Codable {
    case low, medium, high, xhigh
    var id: String { rawValue }
    var label: String {
        switch self {
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        case .xhigh: return "Extra High"
        }
    }
    var title: String {
        switch self {
        case .low: return "Низкий"
        case .medium: return "Средний"
        case .high: return "Высокий"
        case .xhigh: return "Максимальный"
        }
    }
    var apiValue: String { rawValue }
}

enum ApiProvider: String, CaseIterable, Identifiable, Codable {
    case opencode, custom
    var id: String { rawValue }
    var label: String {
        switch self {
        case .opencode: return "ShosAI"
        case .custom: return "Custom"
        }
    }
}

struct DiffLine: Identifiable, Equatable, Codable {
    enum Kind: String, Codable { case add, remove, context }
    let id: UUID
    let kind: Kind
    let text: String

    init(kind: Kind, text: String) {
        self.id = UUID()
        self.kind = kind
        self.text = text
    }

    private enum CodingKeys: String, CodingKey { case kind, text }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decode(Kind.self, forKey: .kind)
        text = try c.decode(String.self, forKey: .text)
        id = UUID()
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(kind, forKey: .kind)
        try c.encode(text, forKey: .text)
    }
}

struct ToolRun: Identifiable, Codable, Equatable {
    enum Status: String, Codable { case running, success, failure }

    let id: UUID
    var name: String
    var input: String
    var output: String
    var status: Status
    var diff: [DiffLine]

    init(id: UUID = UUID(), name: String, input: String, output: String = "",
         status: Status = .running, diff: [DiffLine] = []) {
        self.id = id
        self.name = name
        self.input = input
        self.output = output
        self.status = status
        self.diff = diff
    }
}

struct ChatMsg: Identifiable, Codable, Equatable {
    enum Role: String, Codable { case user, assistant, tool, system }

    let id: UUID
    var role: Role
    var text: String
    var thinking: String
    var tools: [ToolRun]
    var time: Date
    var name: String?

    init(id: UUID = UUID(), role: Role, text: String, thinking: String = "",
         tools: [ToolRun] = [], time: Date = .now, name: String? = nil) {
        self.id = id
        self.role = role
        self.text = text
        self.thinking = thinking
        self.tools = tools
        self.time = time
        self.name = name
    }
}

struct Session: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var messages: [ChatMsg]
    var updatedAt: Date
    var favorite: Bool

    init(id: UUID = UUID(), title: String = "New session", messages: [ChatMsg] = [],
         updatedAt: Date = .now, favorite: Bool = false) {
        self.id = id
        self.title = title
        self.messages = messages
        self.updatedAt = updatedAt
        self.favorite = favorite
    }
}

struct MCPServer: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var url: String
    var enabled: Bool
    var status: String
    var accessKey: String

    init(id: UUID = UUID(), name: String, url: String, enabled: Bool = true,
         status: String = "Not checked", accessKey: String = "") {
        self.id = id
        self.name = name
        self.url = url
        self.enabled = enabled
        self.status = status
        self.accessKey = accessKey
    }
}

struct SkillItem: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var summary: String
    var instructions: String
    var enabled: Bool

    init(id: UUID = UUID(), name: String, summary: String = "",
         instructions: String, enabled: Bool = true) {
        self.id = id
        self.name = name
        self.summary = summary
        self.instructions = instructions
        self.enabled = enabled
    }
}

struct AttachedFile: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var text: String

    init(id: UUID = UUID(), name: String, text: String) {
        self.id = id
        self.name = name
        self.text = text
    }
}

struct ModelGroup: Identifiable {
    let id = UUID()
    let title: String
    let models: [ModelEntry]
}

struct ModelEntry: Identifiable, Codable, Equatable {
    let id: String
    var name: String
    var family: String

    init(id: String, name: String, family: String) {
        self.id = id
        self.name = name
        self.family = family
    }
}

struct TerminalOutput: Identifiable {
    let id = UUID()
    var command: String
    var text: String
    var ok: Bool
}

// Model families, in the order the Android app groups them.
enum ModelGroups {
    static let order = ["Claude", "GPT", "Gemini", "Grok", "GLM", "Kimi", "Qwen",
                        "DeepSeek", "MiniMax", "MiMo", "Muse", "Mistral", "Llama"]
    static let brands: [String: String] = [
        "gpt": "GPT", "glm": "GLM", "deepseek": "DeepSeek", "minimax": "MiniMax",
        "mimo": "MiMo", "longcat": "LongCat", "vl": "VL", "xai": "xAI",
        "llama": "Llama", "claude": "Claude", "gemini": "Gemini", "qwen": "Qwen",
        "grok": "Grok", "kimi": "Kimi", "mistral": "Mistral", "muse": "Muse"
    ]

    static func family(for id: String) -> String {
        let lower = id.lowercased()
        for key in brands.keys.sorted(by: { $0.count > $1.count }) {
            if lower.contains(key) { return brands[key] ?? "Other" }
        }
        return "More models"
    }
}
