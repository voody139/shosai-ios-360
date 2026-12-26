import Foundation
import UIKit

// Tool layer mirroring the 3.6.0 tool registry. Names and argument shapes
// follow ClaudeTools / FileTools / WebTools / SkillTools from the APK.
// bash runs through a small POSIX-subset interpreter over the app sandbox;
// there is no process spawn on iOS.

enum ToolRunner {
    static let maxOutput = 6000
    static let maxRead = 200_000

    // MARK: Sandbox

    /// Folder the user picked in Files, or the app's own Documents folder when
    /// nothing is picked. Set once at the top of run(); every tool resolves
    /// relative paths here.
    static var activeRoot: URL = ToolRunner.defaultSandbox

    static var defaultSandbox: URL {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("ShosSandbox", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static var sandbox: URL { activeRoot }

    static func resolve(_ path: String) -> URL? {
        let cleaned = path.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.contains("..") { return nil }
        if cleaned.hasPrefix("/") { return nil }
        if cleaned.isEmpty { return activeRoot }
        return activeRoot.appendingPathComponent(cleaned)
    }

    private static func readText(_ url: URL) -> String? {
        guard let data = try? Data(contentsOf: url), data.count <= maxRead else { return nil }
        return String(data: data, encoding: .utf8)
    }

    // MARK: Definitions

    private static func prop(_ description: String) -> [String: Any] {
        ["type": "string", "description": description]
    }

    private static func def(_ name: String, _ description: String,
                            _ properties: [String: [String: Any]], required: [String] = []) -> [String: Any] {
        [
            "type": "function",
            "function": [
                "name": name,
                "description": description,
                "parameters": [
                    "type": "object",
                    "properties": properties,
                    "required": required
                ] as [String: Any]
            ] as [String: Any]
        ]
    }

    @MainActor
    static func definitions(store: ShosStore) -> [[String: Any]] {
        var out: [[String: Any]] = [
            def("Read", "Read a text file inside the sandbox.",
                ["file_path": prop("Sandbox-relative path"),
                 "offset": prop("1-based first line"),
                 "limit": prop("Line count")], required: ["file_path"]),
            def("ReadFiles", "Read up to ten sandbox files in one call.",
                ["paths": prop("Comma-separated paths")], required: ["paths"]),
            def("Write", "Create or replace a file in the sandbox.",
                ["file_path": prop("Sandbox-relative path"),
                 "content": prop("Full file content")], required: ["file_path", "content"]),
            def("Edit", "Replace a unique substring in a file and return a diff.",
                ["file_path": prop("Sandbox-relative path"),
                 "old_string": prop("Exact text to replace"),
                 "new_string": prop("Replacement text")], required: ["file_path", "old_string", "new_string"]),
            def("Glob", "Find files by glob pattern.",
                ["pattern": prop("Pattern such as **/*.swift"),
                 "path": prop("Directory to search")]),
            def("Grep", "Search file contents with a regular expression.",
                ["pattern": prop("Regular expression"),
                 "path": prop("Directory or file"),
                 "glob": prop("Optional filename filter")], required: ["pattern"]),
            def("LS", "List a directory.",
                ["path": prop("Sandbox-relative path")]),
            def("Bash", "Run a command in the app sandbox. Supported: pwd, ls, cat, echo, mkdir, touch, rm, cp, mv, wc, head, tail, grep, find, date.",
                ["command": prop("Command line")], required: ["command"]),
            def("run_command", "Run a command through the sandbox interpreter.",
                ["command": prop("Command line")], required: ["command"]),
            def("read_file", "Alias of Read.", ["path": prop("Path")], required: ["path"]),
            def("write_file", "Alias of Write.",
                ["path": prop("Path"), "content": prop("Content")], required: ["path", "content"]),
            def("edit_file", "Alias of Edit.",
                ["path": prop("Path"), "old": prop("Old text"), "new": prop("New text")],
                required: ["path", "old", "new"]),
            def("glob", "Alias of Glob.", ["pattern": prop("Pattern")], required: ["pattern"]),
            def("grep", "Alias of Grep.", ["pattern": prop("Pattern")], required: ["pattern"]),
            def("list_dir", "Alias of LS.", ["path": prop("Path")]),
            def("make_dir", "Create a directory.", ["path": prop("Path")], required: ["path"]),
            def("delete_path", "Delete a file or directory recursively.", ["path": prop("Path")], required: ["path"]),
            def("rename_path", "Rename inside the same folder.",
                ["path": prop("Path"), "new_name": prop("New name")], required: ["path", "new_name"]),
            def("move_path", "Move a file or directory.",
                ["path": prop("Source"), "destination": prop("Destination")], required: ["path", "destination"]),
            def("copy_path", "Copy a file or directory.",
                ["path": prop("Source"), "destination": prop("Destination")], required: ["path", "destination"]),
            def("stat", "Show metadata for a path.", ["path": prop("Path")], required: ["path"]),
            def("TodoWrite", "Track the task list for the current session.",
                ["todos": prop("JSON array of {text, done}")], required: ["todos"]),
            def("WebFetch", "Fetch a public HTTP(S) page as text.", ["url": prop("Address")], required: ["url"]),
            def("WebSearch", "Search the public web.", ["query": prop("Search query")], required: ["query"]),
            def("AskUserQuestion", "Ask the user a decision that tools cannot resolve.",
                ["question": prop("Question"), "options": prop("Option labels, comma separated")],
                required: ["question"]),
            def("Skill", "Load one installed skill by name.", ["name": prop("Skill name")], required: ["name"]),
            def("SkillList", "List installed skills.", [:]),
            def("SkillInstall", "Install a skill from a name and instructions.",
                ["name": prop("Skill name"), "instructions": prop("Skill text")], required: ["name", "instructions"]),
            def("SkillRemove", "Delete one installed skill.", ["name": prop("Skill name")], required: ["name"]),
            def("VoiceListening", "Turn the voice listener on or off.",
                ["enabled": prop("true or false")]),
            def("ImageStatus", "Report the configured image model and recent images.", [:]),
            def("GenerateImage", "Report that image generation needs an image model.",
                ["prompt": prop("Image prompt")], required: ["prompt"]),
            def("EditImage", "Report that image editing needs an image model.",
                ["image_ref": prop("Image id"), "prompt": prop("Edit prompt")],
                required: ["image_ref", "prompt"]),
            def("SendImage", "Show an existing sandbox image in the chat.",
                ["image_ref": prop("Path inside the sandbox")], required: ["image_ref"])
        ]

        for plugin in store.plugins where plugin.enabled {
            out.append(def("plugin_\(plugin.id.uuidString.prefix(8))_call",
                           "Call a tool on the MCP server \(plugin.name).",
                           ["tool": prop("Tool name"), "arguments": prop("JSON arguments")],
                           required: ["tool"]))
        }
        return out
    }

    // MARK: Execution

    @MainActor
    static func run(name: String, arguments: String, store: ShosStore) async -> ToolRun {
        activeRoot = store.pickedSandboxURL() ?? defaultSandbox
        let args = parse(arguments)
        switch name {
        case "Read", "read_file":
            return read(args["file_path"] ?? args["path"] ?? "")
        case "ReadFiles":
            return readFiles(args["paths"] ?? "")
        case "Write", "write_file":
            return write(args["file_path"] ?? args["path"] ?? "", args["content"] ?? "")
        case "Edit", "edit_file":
            return edit(args["file_path"] ?? args["path"] ?? "",
                        args["old_string"] ?? args["old"] ?? "",
                        args["new_string"] ?? args["new"] ?? "")
        case "Glob", "glob":
            return glob(args["pattern"] ?? "", args["path"] ?? "")
        case "Grep", "grep":
            return grep(args["pattern"] ?? "", args["path"] ?? "", args["glob"] ?? "")
        case "LS", "list_dir":
            return list(args["path"] ?? "")
        case "Bash", "run_command":
            return bash(args["command"] ?? "")
        case "make_dir":
            return makeDir(args["path"] ?? "")
        case "delete_path":
            return delete(args["path"] ?? "")
        case "rename_path":
            return rename(args["path"] ?? "", args["new_name"] ?? "")
        case "move_path":
            return move(args["path"] ?? "", args["destination"] ?? "", copy: false)
        case "copy_path":
            return move(args["path"] ?? "", args["destination"] ?? "", copy: true)
        case "stat":
            return stat(args["path"] ?? "")
        case "TodoWrite":
            return todo(args["todos"] ?? "", store: store)
        case "WebFetch":
            return await fetch(args["url"] ?? "")
        case "WebSearch":
            return await search(args["query"] ?? "")
        case "AskUserQuestion":
            return await ask(args["question"] ?? "", args["options"] ?? "", store: store)
        case "Skill":
            return skill(args["name"] ?? "", store: store)
        case "SkillList":
            return skillList(store: store)
        case "SkillInstall":
            store.addSkill(name: args["name"] ?? "", instructions: args["instructions"] ?? "")
            return ToolRun(name: "SkillInstall", input: args["name"] ?? "", output: "Installed.", status: .success)
        case "SkillRemove":
            if let found = store.skills.first(where: { $0.name.lowercased() == (args["name"] ?? "").lowercased() }) {
                store.removeSkill(found)
                return ToolRun(name: "SkillRemove", input: args["name"] ?? "", output: "Removed.", status: .success)
            }
            return ToolRun(name: "SkillRemove", input: args["name"] ?? "", output: "No skill named \(args["name"] ?? "").", status: .failure)
        case "VoiceListening":
            let enabled = (args["enabled"] ?? "true").lowercased() != "false"
            store.voiceListen = enabled
            store.saveSettings()
            return ToolRun(name: "VoiceListening", input: args["enabled"] ?? "", output: enabled ? "Listening on." : "Listening off.", status: .success)
        case "ImageStatus":
            return ToolRun(name: "ImageStatus", input: "", output: "No image model is configured on this device.", status: .success)
        case "GenerateImage", "EditImage":
            return ToolRun(name: name, input: args["prompt"] ?? "",
                           output: "No image model is configured. Add one in Settings to use this tool.", status: .failure)
        case "SendImage":
            return ToolRun(name: "SendImage", input: args["image_ref"] ?? "",
                           output: "Image display is not wired in this build.", status: .failure)
        default:
            if name.hasPrefix("plugin_") {
                return await callPlugin(name: name, args: args, store: store)
            }
            return ToolRun(name: name, input: arguments, output: "Error: unknown tool \(name)", status: .failure)
        }
    }

    private static func parse(_ raw: String) -> [String: String] {
        guard let data = raw.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        var out: [String: String] = [:]
        for (k, v) in object {
            if let s = v as? String { out[k] = s }
            else if let n = v as? NSNumber { out[k] = n.stringValue }
            else if let a = v as? [Any] {
                if let d = try? JSONSerialization.data(withJSONObject: a),
                   let s = String(data: d, encoding: .utf8) { out[k] = s }
            } else if let d = v as? [String: Any],
                      let data = try? JSONSerialization.data(withJSONObject: d),
                      let s = String(data: data, encoding: .utf8) { out[k] = s }
        }
        return out
    }

    // MARK: File tools

    private static func read(_ path: String) -> ToolRun {
        guard let url = resolve(path) else {
            return ToolRun(name: "Read", input: path, output: "Invalid project file path.", status: .failure)
        }
        guard let text = readText(url) else {
            return ToolRun(name: "Read", input: path, output: "Not found: \(path)", status: .failure)
        }
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        let numbered = lines.enumerated().map { String(format: "%5d\t%@", $0.offset + 1, $0.element) }
        let joined = numbered.joined(separator: "\n")
        return ToolRun(name: "Read", input: path, output: String(joined.prefix(maxOutput)), status: .success)
    }

    private static func readFiles(_ list: String) -> ToolRun {
        let paths = list.split(whereSeparator: { $0 == "," || $0 == "\n" }).map { $0.trimmingCharacters(in: .whitespaces) }
        var out: [String] = []
        for p in paths.prefix(10) {
            guard let url = resolve(p), let text = readText(url) else {
                out.append("--- \(p) (not found)")
                continue
            }
            out.append("--- \(p)\n" + text)
        }
        return ToolRun(name: "ReadFiles", input: list, output: String(out.joined(separator: "\n\n").prefix(maxOutput)), status: .success)
    }

    private static func write(_ path: String, _ content: String) -> ToolRun {
        guard let url = resolve(path), !path.isEmpty else {
            return ToolRun(name: "Write", input: path, output: "Invalid project file path.", status: .failure)
        }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try content.write(to: url, atomically: true, encoding: .utf8)
            return ToolRun(name: "Write", input: path, output: "Wrote \(content.count) bytes to \(path)",
                           status: .success, diff: diff(old: "", new: content))
        } catch {
            return ToolRun(name: "Write", input: path, output: error.localizedDescription, status: .failure)
        }
    }

    private static func edit(_ path: String, _ old: String, _ new: String) -> ToolRun {
        guard let url = resolve(path), let text = readText(url) else {
            return ToolRun(name: "Edit", input: path, output: "Not a file: \(path)", status: .failure)
        }
        guard !old.isEmpty else {
            return ToolRun(name: "Edit", input: path, output: "old_string is empty.", status: .failure)
        }
        let hits = text.components(separatedBy: old).count - 1
        if hits == 0 {
            return ToolRun(name: "Edit", input: path, output: "Text to replace was not found.", status: .failure)
        }
        if hits > 1 {
            return ToolRun(name: "Edit", input: path, output: "Text matched \(hits) times. Give a longer, unique fragment.", status: .failure)
        }
        do {
            try text.replacingOccurrences(of: old, with: new).write(to: url, atomically: true, encoding: .utf8)
            return ToolRun(name: "Edit", input: path, output: "Replaced 1 occurrence.",
                           status: .success, diff: diff(old: old, new: new))
        } catch {
            return ToolRun(name: "Edit", input: path, output: error.localizedDescription, status: .failure)
        }
    }

    private static func glob(_ pattern: String, _ path: String) -> ToolRun {
        let root = resolve(path) ?? sandbox
        let p = pattern.isEmpty ? "*" : pattern
        let all = walk(root)
        let matched = all.filter { fnmatchAny(p, $0.path.replacingOccurrences(of: root.path + "/", with: "")) }
        let listing = matched.isEmpty ? "OK: no matches" : matched.map { $0.path.replacingOccurrences(of: sandbox.path + "/", with: "") }.joined(separator: "\n")
        return ToolRun(name: "Glob", input: pattern, output: String(listing.prefix(maxOutput)), status: .success)
    }

    private static func grep(_ pattern: String, _ path: String, _ filter: String) -> ToolRun {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return ToolRun(name: "Grep", input: pattern, output: "Invalid regular expression.", status: .failure)
        }
        guard pattern.count >= 1, pattern.count <= 500 else {
            return ToolRun(name: "Grep", input: pattern, output: "Search pattern must be 1 to 500 characters.", status: .failure)
        }
        let root = resolve(path) ?? sandbox
        var hits: [String] = []
        for file in walk(root) {
            if !filter.isEmpty && !fnmatchAny(filter, file.lastPathComponent) { continue }
            guard let text = readText(file) else { continue }
            let base = file.path.replacingOccurrences(of: sandbox.path + "/", with: "")
            var lineNumber = 0
            for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
                lineNumber += 1
                let s = String(line)
                let range = NSRange(location: 0, length: (s as NSString).length)
                if regex.firstMatch(in: s, options: [], range: range) != nil {
                    hits.append("\(base):\(lineNumber): \(s)")
                }
            }
        }
        let out = hits.isEmpty ? "OK: no matches" : String(hits.joined(separator: "\n").prefix(maxOutput))
        return ToolRun(name: "Grep", input: pattern, output: out, status: .success)
    }

    private static func list(_ path: String) -> ToolRun {
        guard let url = resolve(path) else {
            return ToolRun(name: "LS", input: path, output: "Empty path", status: .failure)
        }
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: url.path) else {
            return ToolRun(name: "LS", input: path, output: "Not found: \(path)", status: .failure)
        }
        let out = items.sorted().joined(separator: "\n")
        return ToolRun(name: "LS", input: path, output: out.isEmpty ? "(empty)" : out, status: .success)
    }

    private static func makeDir(_ path: String) -> ToolRun {
        guard let url = resolve(path), !path.isEmpty else {
            return ToolRun(name: "make_dir", input: path, output: "Invalid project file path.", status: .failure)
        }
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            return ToolRun(name: "make_dir", input: path, output: "Created.", status: .success)
        } catch {
            return ToolRun(name: "make_dir", input: path, output: error.localizedDescription, status: .failure)
        }
    }

    private static func delete(_ path: String) -> ToolRun {
        guard let url = resolve(path), !path.isEmpty else {
            return ToolRun(name: "delete_path", input: path, output: "Invalid project file path.", status: .failure)
        }
        do {
            try FileManager.default.removeItem(at: url)
            return ToolRun(name: "delete_path", input: path, output: "Removed \(path)", status: .success)
        } catch {
            return ToolRun(name: "delete_path", input: path, output: error.localizedDescription, status: .failure)
        }
    }

    private static func rename(_ path: String, _ name: String) -> ToolRun {
        guard !name.contains("/") else {
            return ToolRun(name: "rename_path", input: path, output: "Invalid new name", status: .failure)
        }
        guard let url = resolve(path) else {
            return ToolRun(name: "rename_path", input: path, output: "Invalid project file path.", status: .failure)
        }
        let dest = url.deletingLastPathComponent().appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: dest.path) {
            return ToolRun(name: "rename_path", input: path, output: "Target already exists: \(name)", status: .failure)
        }
        do {
            try FileManager.default.moveItem(at: url, to: dest)
            return ToolRun(name: "rename_path", input: path, output: "Rename failed: no", status: .success)
        } catch {
            return ToolRun(name: "rename_path", input: path, output: "Rename failed: \(error.localizedDescription)", status: .failure)
        }
    }

    private static func move(_ path: String, _ destination: String, copy: Bool) -> ToolRun {
        guard let src = resolve(path), let dst = resolve(destination) else {
            return ToolRun(name: copy ? "copy_path" : "move_path", input: path, output: "Invalid project file path.", status: .failure)
        }
        do {
            if copy {
                try FileManager.default.copyItem(at: src, to: dst)
            } else {
                try FileManager.default.moveItem(at: src, to: dst)
            }
            return ToolRun(name: copy ? "copy_path" : "move_path", input: path, output: "Done.", status: .success)
        } catch {
            return ToolRun(name: copy ? "copy_path" : "move_path", input: path, output: error.localizedDescription, status: .failure)
        }
    }

    private static func stat(_ path: String) -> ToolRun {
        guard let url = resolve(path) else {
            return ToolRun(name: "stat", input: path, output: "Invalid project file path.", status: .failure)
        }
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path) else {
            return ToolRun(name: "stat", input: path, output: "Not found: \(path)", status: .failure)
        }
        let size = (attrs[.size] as? NSNumber)?.intValue ?? 0
        let kind = (attrs[.type] as? FileAttributeType) == .typeDirectory ? "directory" : "file"
        let when = (attrs[.modificationDate] as? Date)?.formatted() ?? "-"
        let out = "path: \(path)\ntype: \(kind)\nsize: \(size)\nmodified: \(when)"
        return ToolRun(name: "stat", input: path, output: out, status: .success)
    }

    // MARK: Bash subset

    private static func bash(_ command: String) -> ToolRun {
        let line = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else {
            return ToolRun(name: "Bash", input: command, output: "Empty command.", status: .failure)
        }
        let parts = splitArgs(line)
        guard let verb = parts.first else {
            return ToolRun(name: "Bash", input: command, output: "Empty command.", status: .failure)
        }
        let rest = parts.dropFirst().joined(separator: " ")

        switch verb {
        case "pwd":
            return ToolRun(name: "Bash", input: command, output: sandbox.path, status: .success)
        case "echo":
            return ToolRun(name: "Bash", input: command, output: rest, status: .success)
        case "date":
            return ToolRun(name: "Bash", input: command, output: Date().formatted(), status: .success)
        case "ls":
            let r = list(rest.isEmpty ? "." : rest)
            return ToolRun(name: "Bash", input: command, output: r.output, status: r.status)
        case "cat":
            let r = read(rest)
            return ToolRun(name: "Bash", input: command, output: r.output, status: r.status)
        case "mkdir":
            let r = makeDir(stripFlags(rest))
            return ToolRun(name: "Bash", input: command, output: r.output, status: r.status)
        case "touch":
            let r = write(stripFlags(rest), "")
            return ToolRun(name: "Bash", input: command, output: r.status == .success ? "Created." : r.output, status: r.status)
        case "rm":
            let r = delete(stripFlags(rest))
            return ToolRun(name: "Bash", input: command, output: r.output, status: r.status)
        case "cp", "mv":
            let pieces = splitArgs(stripFlags(rest))
            guard pieces.count >= 2 else {
                return ToolRun(name: "Bash", input: command, output: "Usage: \(verb) source destination", status: .failure)
            }
            let r = move(pieces[0], pieces[1], copy: verb == "cp")
            return ToolRun(name: "Bash", input: command, output: r.output, status: r.status)
        case "wc":
            guard let url = resolve(stripFlags(rest)), let t = readText(url) else {
                return ToolRun(name: "Bash", input: command, output: "Not found", status: .failure)
            }
            let lines = t.split(separator: "\n", omittingEmptySubsequences: false).count
            return ToolRun(name: "Bash", input: command, output: "\(lines) \(t.count) \(stripFlags(rest))", status: .success)
        case "head", "tail":
            let pieces = splitArgs(stripFlags(rest))
            guard let p = pieces.last, let url = resolve(p), let t = readText(url) else {
                return ToolRun(name: "Bash", input: command, output: "Not found", status: .failure)
            }
            let lines = t.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            let out = verb == "head" ? lines.prefix(10).joined(separator: "\n") : lines.suffix(10).joined(separator: "\n")
            return ToolRun(name: "Bash", input: command, output: out, status: .success)
        case "grep":
            let pieces = splitArgs(stripFlags(rest))
            guard pieces.count >= 1 else {
                return ToolRun(name: "Bash", input: command, output: "Usage: grep pattern [path]", status: .failure)
            }
            let r = grep(pieces[0], pieces.count > 1 ? pieces[1] : "", "")
            return ToolRun(name: "Bash", input: command, output: r.output, status: r.status)
        case "find":
            let r = glob("**/*", stripFlags(rest))
            return ToolRun(name: "Bash", input: command, output: r.output, status: r.status)
        default:
            return ToolRun(name: "Bash", input: command, output: "Unsupported command on iOS: \(verb). Use the file tools instead.", status: .failure)
        }
    }

    private static func stripFlags(_ s: String) -> String {
        s.split(separator: " ").filter { !$0.hasPrefix("-") }.joined(separator: " ")
    }

    private static func splitArgs(_ s: String) -> [String] {
        var out: [String] = []
        var current = ""
        var quote: Character?
        for ch in s {
            if let q = quote {
                if ch == q { quote = nil } else { current.append(ch) }
            } else if ch == "\"" || ch == "'" {
                quote = ch
            } else if ch == " " {
                if !current.isEmpty { out.append(current); current = "" }
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty { out.append(current) }
        return out
    }

    // MARK: Web

    private static func fetch(_ address: String) async -> ToolRun {
        guard let url = URL(string: address), let scheme = url.scheme,
              scheme == "http" || scheme == "https" else {
            return ToolRun(name: "WebFetch", input: address, output: "Only http and https addresses are allowed.", status: .failure)
        }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 30
            request.setValue("ShosAI/3.6.0 iOS", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return ToolRun(name: "WebFetch", input: address, output: "The server answered HTTP error.", status: .failure)
            }
            let raw = String(data: data, encoding: .utf8) ?? ""
            let text = stripHTML(raw)
            return ToolRun(name: "WebFetch", input: address, output: String(text.prefix(maxOutput)), status: .success)
        } catch {
            return ToolRun(name: "WebFetch", input: address, output: error.localizedDescription, status: .failure)
        }
    }

    private static func search(_ query: String) async -> ToolRun {
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://html.duckduckgo.com/html/?q=\(encoded)") else {
            return ToolRun(name: "WebSearch", input: query, output: "Некорректный запрос.", status: .failure)
        }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 30
            request.setValue("ShosAI/3.6.0 iOS", forHTTPHeaderField: "User-Agent")
            let (data, _) = try await URLSession.shared.data(for: request)
            let html = String(data: data, encoding: .utf8) ?? ""
            let titles = matches(html, pattern: "result__a[^>]*>(.*?)</a>").prefix(10)
            let links = matches(html, pattern: "result__url[^>]*>(.*?)</a>").prefix(10)
            var lines: [String] = []
            for (i, t) in titles.enumerated() {
                let link = i < links.count ? links[i] : ""
                lines.append("\(i + 1). \(stripHTML(t))\n   \(stripHTML(link))")
            }
            let out = lines.isEmpty ? "No results." : lines.joined(separator: "\n")
            return ToolRun(name: "WebSearch", input: query, output: String(out.prefix(maxOutput)), status: .success)
        } catch {
            return ToolRun(name: "WebSearch", input: query, output: error.localizedDescription, status: .failure)
        }
    }

    private static func matches(_ text: String, pattern: String) -> [String] {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else { return [] }
        let ns = text as NSString
        return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap {
            $0.numberOfRanges > 1 ? ns.substring(with: $0.range(at: 1)) : nil
        }
    }

    private static func stripHTML(_ html: String) -> String {
        var t = html
        t = t.replacingOccurrences(of: "<script[^>]*>.*?</script>", with: " ", options: [.regularExpression, .caseInsensitive])
        t = t.replacingOccurrences(of: "<style[^>]*>.*?</style>", with: " ", options: [.regularExpression, .caseInsensitive])
        t = t.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        t = t.replacingOccurrences(of: "&nbsp;", with: " ")
        t = t.replacingOccurrences(of: "&amp;", with: "&")
        t = t.replacingOccurrences(of: "&quot;", with: "\"")
        t = t.replacingOccurrences(of: "&#39;", with: "'")
        t = t.replacingOccurrences(of: "&lt;", with: "<")
        t = t.replacingOccurrences(of: "&gt;", with: ">")
        return t.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }.joined(separator: "\n")
    }

    // MARK: Other tools

    @MainActor
    private static func todo(_ raw: String, store: ShosStore) -> ToolRun {
        guard let data = raw.data(using: .utf8),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return ToolRun(name: "TodoWrite", input: raw, output: "todos must be a JSON array of {text, done}.", status: .failure)
        }
        store.todos = arr.map { item in
            (text: item["text"] as? String ?? "", done: item["done"] as? Bool ?? false)
        }
        let listing = store.todos.map { ($0.done ? "- [x] " : "- [ ] ") + $0.text }.joined(separator: "\n")
        return ToolRun(name: "TodoWrite", input: raw, output: listing, status: .success)
    }

    @MainActor
    private static func ask(_ question: String, _ options: String, store: ShosStore) async -> ToolRun {
        let labels = options.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let body = labels.isEmpty ? question : question + "\n" + labels.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        store.errorMessage = body
        return ToolRun(name: "AskUserQuestion", input: question,
                       output: "The question is shown to the user. Wait for the next message.", status: .success)
    }

    @MainActor
    private static func skill(_ name: String, store: ShosStore) -> ToolRun {
        guard let found = store.skills.first(where: { $0.name.lowercased() == name.lowercased() }) else {
            return ToolRun(name: "Skill", input: name, output: "No skill named \(name)", status: .failure)
        }
        return ToolRun(name: "Skill", input: name, output: found.instructions, status: .success)
    }

    @MainActor
    private static func skillList(store: ShosStore) -> ToolRun {
        if store.skills.isEmpty {
            return ToolRun(name: "SkillList", input: "", output: "(no skills)", status: .success)
        }
        let out = store.skills.map { "\($0.name) — \($0.instructions.prefix(80))" }.joined(separator: "\n")
        return ToolRun(name: "SkillList", input: "", output: out, status: .success)
    }

    @MainActor
    private static func callPlugin(name: String, args: [String: String], store: ShosStore) async -> ToolRun {
        let key = String(name.dropFirst("plugin_".count).prefix(8))
        guard let plugin = store.plugins.first(where: { $0.id.uuidString.prefix(8).lowercased() == key }),
              let url = URL(string: plugin.url) else {
            return ToolRun(name: name, input: args["tool"] ?? "", output: "Plugin not found.", status: .failure)
        }
        let result = await McpClient.shared.call(url: url, tool: args["tool"] ?? "",
                                                 arguments: args["arguments"] ?? "{}",
                                                 accessKey: plugin.accessKey)
        return ToolRun(name: name, input: args["tool"] ?? "", output: result.0, status: result.1 ? .success : .failure)
    }

    // MARK: Helpers

    private static func walk(_ root: URL) -> [URL] {
        guard let e = FileManager.default.enumerator(at: root,
                                                     includingPropertiesForKeys: [.isRegularFileKey],
                                                     options: [.skipsHiddenFiles]) else { return [] }
        var out: [URL] = []
        for case let url as URL in e {
            if (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true {
                out.append(url)
            }
        }
        return out
    }

    static func fnmatchAny(_ pattern: String, _ path: String) -> Bool {
        let regex = "^" + NSRegularExpression.escapedPattern(for: pattern)
            .replacingOccurrences(of: "\\*\\*", with: ".*")
            .replacingOccurrences(of: "\\*", with: "[^/]*")
            .replacingOccurrences(of: "\\?", with: ".") + "$"
        return path.range(of: regex, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func diff(old: String, new: String) -> [DiffLine] {
        let oldLines = old.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        let newLines = new.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        let oldSet = Set(oldLines), newSet = Set(newLines)
        var out: [DiffLine] = []
        for line in oldLines where !old.isEmpty && !newSet.contains(line) {
            out.append(DiffLine(kind: .remove, text: line))
        }
        for line in newLines where !new.isEmpty && !oldSet.contains(line) {
            out.append(DiffLine(kind: .add, text: line))
        }
        return Array(out.prefix(120))
    }
}
