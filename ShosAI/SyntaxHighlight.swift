import SwiftUI

// Short, readable code highlighting: one token pass, no regex backtracking on
// long lines. Used by CodeBlockView for fenced blocks in model output.

struct HighlightToken: Identifiable {
    let id = UUID()
    let text: String
    let kind: Kind

    enum Kind {
        case plain, keyword, string, number, comment, type, attribute
    }
}

enum SyntaxHighlighter {
    private static let keywords: Set<String> = [
        "func", "let", "var", "if", "else", "for", "while", "return", "import", "struct",
        "class", "enum", "protocol", "extension", "switch", "case", "default", "guard",
        "final", "static", "private", "public", "internal", "init", "self", "nil", "true",
        "false", "try", "catch", "throw", "async", "await", "in", "as", "is", "do",
        "def", "lambda", "None", "True", "False", "with", "yield", "from", "not", "and", "or",
        "package", "interface", "type", "go", "defer", "chan", "select", "range",
        "const", "function", "export", "default", "new", "this", "null", "undefined",
        "public", "void", "int", "float", "double", "string", "bool", "using", "namespace",
        "local", "then", "end", "elseif", "require"
    ]

    private static let typeLike: Set<String> = [
        "String", "Int", "Double", "Float", "Bool", "Array", "Dictionary", "Set",
        "Void", "Any", "Self", "Optional", "Result", "Error", "Data", "Date", "URL",
        "CGFloat", "View", "Color", "Font", "Image", "List", "Map", "Object", "Promise"
    ]

    static func tokens(for line: String) -> [HighlightToken] {
        var out: [HighlightToken] = []
        let trimmed = line.trimmingCharacters(in: .whitespaces)

        if trimmed.hasPrefix("//") || trimmed.hasPrefix("#") && !trimmed.hasPrefix("#!") {
            return [HighlightToken(text: line, kind: .comment)]
        }

        var buffer = ""
        var i = line.startIndex

        func flush() {
            guard !buffer.isEmpty else { return }
            let kind: HighlightToken.Kind
            if keywords.contains(buffer) {
                kind = .keyword
            } else if typeLike.contains(buffer) {
                kind = .type
            } else if Double(buffer) != nil || Int(buffer) != nil {
                kind = .number
            } else if buffer.hasPrefix("@") || buffer.hasPrefix(".") && buffer.count > 1 {
                kind = .attribute
            } else {
                kind = .plain
            }
            out.append(HighlightToken(text: buffer, kind: kind))
            buffer = ""
        }

        while i < line.endIndex {
            let ch = line[i]
            if ch == "\"" || ch == "'" {
                flush()
                var lit = String(ch)
                var j = line.index(after: i)
                while j < line.endIndex {
                    let c = line[j]
                    lit.append(c)
                    if c == "\\" {
                        j = line.index(after: j)
                        if j < line.endIndex { lit.append(line[j]); j = line.index(after: j) }
                        continue
                    }
                    j = line.index(after: j)
                    if c == ch { break }
                }
                out.append(HighlightToken(text: lit, kind: .string))
                i = j
                continue
            }
            if ch == "/" {
                let next = line.index(after: i)
                if next < line.endIndex, line[next] == "/" {
                    flush()
                    out.append(HighlightToken(text: String(line[i...]), kind: .comment))
                    i = line.endIndex
                    break
                }
                buffer.append(ch)
                i = next
                continue
            }
            if ch.isLetter || ch.isNumber || ch == "_" || ch == "@" {
                buffer.append(ch)
            } else {
                flush()
                if !ch.isWhitespace {
                    out.append(HighlightToken(text: String(ch), kind: .plain))
                } else {
                    out.append(HighlightToken(text: String(ch), kind: .plain))
                }
            }
            i = line.index(after: i)
        }
        flush()
        return out
    }

    static func color(for kind: HighlightToken.Kind) -> Color {
        switch kind {
        case .keyword: return Color(red: 0.78, green: 0.60, blue: 1.0)
        case .string: return Color(red: 0.62, green: 0.86, blue: 0.62)
        case .number: return Color(red: 1.0, green: 0.78, blue: 0.42)
        case .comment: return ShosPalette.textFaint
        case .type: return Color(red: 0.55, green: 0.78, blue: 1.0)
        case .attribute: return Color(red: 1.0, green: 0.62, blue: 0.78)
        case .plain: return Color(red: 0.86, green: 0.88, blue: 0.92)
        }
    }
}
