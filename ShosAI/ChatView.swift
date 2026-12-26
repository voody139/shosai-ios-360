import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct AgentView: View {
    @EnvironmentObject private var store: ShosStore
    @State private var showSessions = false
    @State private var showModels = false
    @State private var importing = false

    var body: some View {
        NavigationStack {
            ZStack {
                ShosBackground()
                VStack(spacing: 0) {
                    topBar
                    if store.messages.isEmpty {
                        EmptyStateView(onPick: pickTool)
                    } else {
                        transcript
                        quickChips.padding(.bottom, 6)
                    }
                    composer
                }
            }
            .sheet(isPresented: $showSessions) { SessionsSheet() }
            .sheet(isPresented: $showModels) { ModelPickerSheet() }
            .fileImporter(isPresented: $importing,
                          allowedContentTypes: [.data, .plainText, .image, .sourceCode],
                          allowsMultipleSelection: false) { result in
                if case .success(let urls) = result, let url = urls.first {
                    store.attachFile(url)
                }
            }
            .alert("ShosAI", isPresented: Binding(get: { store.errorMessage != nil },
                                                 set: { if !$0 { store.errorMessage = nil } })) {
                Button("Понятно") { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 12) {
            Button { showSessions = true } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(ShosPalette.text)
                    .frame(width: 40, height: 40, alignment: .leading)
            }
            Spacer(minLength: 0)
            Button { showModels = true } label: {
                HStack(spacing: 5) {
                    Text("ShosAI")
                        .font(ShosFont.semibold(19))
                        .foregroundStyle(ShosPalette.text)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(ShosPalette.textDim)
                }
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
            Button { store.newSession() } label: {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(ShosPalette.text)
                    .frame(width: 40, height: 40, alignment: .trailing)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }

    // MARK: Transcript

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(store.messages) { message in
                        MessageBlock(message: message).id(message.id)
                    }
                    if store.isProcessing {
                        HStack(spacing: 8) {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .tint(ShosPalette.textDim)
                                .scaleEffect(0.75)
                            Text("Работаю")
                                .font(ShosFont.regular(13))
                                .foregroundStyle(ShosPalette.textDim)
                        }
                        .padding(.horizontal, 4)
                    }
                    if !store.todos.isEmpty { todoList }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .padding(.bottom, 60)
            }
            .onChange(of: store.messages.count) { _, _ in
                if let last = store.messages.last {
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
    }

    private var todoList: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Задачи")
                .font(ShosFont.semibold(12))
                .foregroundStyle(ShosPalette.textDim)
            ForEach(Array(store.todos.enumerated()), id: \.offset) { _, item in
                HStack(spacing: 8) {
                    Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 12))
                        .foregroundStyle(item.done ? ShosPalette.green : ShosPalette.textFaint)
                    Text(item.text)
                        .font(ShosFont.regular(13))
                        .foregroundStyle(item.done ? ShosPalette.textDim : ShosPalette.text)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ShosPalette.surface.opacity(0.7),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: Chips

    private var quickChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ToolHint.all, id: \.title) { hint in
                    Button {
                        store.draft = hint.prompt
                        store.send()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: hint.icon)
                                .font(.system(size: 12, weight: .medium))
                            Text(hint.title)
                                .font(ShosFont.medium(12.5))
                        }
                        .foregroundStyle(ShosPalette.text)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(ShosPalette.surface,
                                    in: Capsule())
                        .overlay(Capsule().stroke(ShosPalette.line, lineWidth: 1))
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func pickTool(_ hint: ToolHint) {
        switch hint.kind {
        case .files:
            importing = true
        case .ask, .other:
            store.draft = hint.prompt
            store.send()
        }
    }

    // MARK: Composer

    private var composer: some View {
        VStack(spacing: 8) {
            if let name = store.attachedName {
                HStack(spacing: 8) {
                    Image(systemName: "paperclip")
                        .font(.system(size: 11))
                    Text(name)
                        .font(ShosFont.regular(12))
                        .lineLimit(1)
                    Spacer()
                    Button {
                        store.clearAttachment()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                    }
                }
                .foregroundStyle(ShosPalette.textDim)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(ShosPalette.surface, in: Capsule())
                .padding(.horizontal, 20)
            }

            HStack(alignment: .center, spacing: 10) {
                Button { importing = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(ShosPalette.text)
                        .frame(width: 38, height: 38)
                        .background(ShosPalette.surface, in: Circle())
                }
                .buttonStyle(.plain)

                ZStack(alignment: .leading) {
                    if store.draft.isEmpty {
                        Text("Сообщение...")
                            .font(ShosFont.regular(16))
                            .foregroundStyle(ShosPalette.textFaint)
                    }
                    TextField("", text: $store.draft, axis: .vertical)
                        .font(ShosFont.regular(16))
                        .foregroundStyle(ShosPalette.text)
                        .lineLimit(1...6)
                        .textFieldStyle(.plain)
                        .tint(ShosPalette.text)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if store.isProcessing {
                    Button { store.cancel() } label: {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(ShosPalette.text)
                            .frame(width: 38, height: 38)
                            .background(ShosPalette.surfaceHi, in: Circle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Button { store.send() } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(canSend ? ShosPalette.canvas : ShosPalette.textFaint)
                            .frame(width: 38, height: 38)
                            .background(canSend ? ShosPalette.text : ShosPalette.surface, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSend)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(ShosPalette.surface.opacity(0.92), in: Capsule())
            .overlay(Capsule().stroke(ShosPalette.line, lineWidth: 1))
            .padding(.horizontal, 14)
        }
        .padding(.bottom, 8)
    }

    private var canSend: Bool {
        !store.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !store.isProcessing
    }
}

// MARK: - Empty state (matches the reference screen)

struct EmptyStateView: View {
    let onPick: (ToolHint) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 20)

            Image("Rosette")
                .renderingMode(.original)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 92, height: 92)
                .opacity(0.92)

            Text("ShosAI")
                .font(ShosFont.extraBold(30))
                .foregroundStyle(ShosPalette.text)
                .padding(.top, 18)

            Text("Задай вопрос, начни диалог\nили воспользуйся инструментами")
                .font(ShosFont.regular(14.5))
                .foregroundStyle(ShosPalette.textDim)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.top, 10)
                .padding(.horizontal, 40)

            Spacer(minLength: 16)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10),
                                GridItem(.flexible(), spacing: 10)],
                      spacing: 10) {
                ForEach(ToolHint.all, id: \.title) { hint in
                    Button { onPick(hint) } label: {
                        HStack(spacing: 9) {
                            Image(systemName: hint.icon)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(ShosPalette.text)
                                .frame(width: 22)
                            Text(hint.title)
                                .font(ShosFont.medium(13.5))
                                .foregroundStyle(ShosPalette.text)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 14)
                        .frame(maxWidth: .infinity)
                        .background(ShosPalette.surface, in: Capsule())
                        .overlay(Capsule().stroke(ShosPalette.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }
}

// MARK: - Tool hints

struct ToolHint {
    enum Kind { case ask, files, other }
    let title: String
    let icon: String
    var prompt: String = ""
    var kind: Kind = .ask

    static let all: [ToolHint] = [
        ToolHint(title: "Песочница", icon: "shippingbox",
                 prompt: "Покажи, что лежит в песочнице, и опиши коротко"),
        ToolHint(title: "Поиск в интернете", icon: "globe",
                 prompt: "Найди в интернете свежие новости по теме и дай ссылки"),
        ToolHint(title: "Генерация изображений", icon: "photo",
                 prompt: "Опиши, какое изображение ты хочешь сгенерировать"),
        ToolHint(title: "Анализ файлов", icon: "doc.text", kind: .files),
        ToolHint(title: "Выполнить код", icon: "chevron.left.forwardslash.chevron.right",
                 prompt: "Выполни в песочнице: ls -la"),
        ToolHint(title: "Больше инструментов", icon: "ellipsis",
                 prompt: "Покажи список доступных инструментов и расскажи, как ими пользоваться")
    ]
}

// MARK: - Message rendering

struct MessageBlock: View {
    let message: ChatMsg

    var body: some View {
        if message.role == .user {
            HStack {
                Spacer(minLength: 44)
                Text(message.text)
                    .font(ShosFont.regular(15.5))
                    .foregroundStyle(ShosPalette.text)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(ShosPalette.surfaceHi,
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        } else {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    if !message.thinking.isEmpty { thinkingPill }
                    if !message.text.isEmpty {
                        MarkdownishText(text: message.text)
                    }
                    ForEach(message.tools) { tool in
                        ToolBlock(run: tool)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var thinkingPill: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: "brain")
                    .font(.system(size: 11))
                Text("Размышления")
                    .font(ShosFont.semibold(11.5))
            }
            .foregroundStyle(ShosPalette.textDim)

            Text(message.thinking)
                .font(ShosFont.regular(12.5))
                .foregroundStyle(ShosPalette.textDim)
                .lineSpacing(2)
                .textSelection(.enabled)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ShosPalette.surface.opacity(0.75),
                    in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }
}

/// Splits model output into paragraphs and fenced code blocks. Fences get the
/// highlighter; prose stays normal text.
struct MarkdownishText: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .prose(let s):
                    Text(inline(s))
                        .font(ShosFont.regular(15.5))
                        .foregroundStyle(ShosPalette.text)
                        .lineSpacing(3)
                        .textSelection(.enabled)
                case .code(let lang, let body):
                    CodeBlockView(language: lang, code: body)
                }
            }
        }
    }

    enum Block {
        case prose(String)
        case code(String, String)
    }

    private var blocks: [Block] {
        var out: [Block] = []
        var pending = ""
        var inCode = false
        var lang = ""
        var codeLines: [String] = []

        for line in text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                if inCode {
                    out.append(.code(lang, codeLines.joined(separator: "\n")))
                    codeLines = []
                    lang = ""
                    inCode = false
                } else {
                    if !pending.isEmpty { out.append(.prose(pending)); pending = "" }
                    lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                    inCode = true
                }
                continue
            }
            if inCode {
                codeLines.append(line)
            } else {
                pending += pending.isEmpty ? line : "\n" + line
            }
        }
        if inCode {
            out.append(.code(lang, codeLines.joined(separator: "\n")))
        } else if !pending.isEmpty {
            out.append(.prose(pending))
        }
        return out.isEmpty ? [.prose(text)] : out
    }

    private func inline(_ s: String) -> AttributedString {
        let bold = s.replacingOccurrences(of: "**", with: "")
        guard var attr = try? AttributedString(markdown: bold) else {
            return AttributedString(bold)
        }
        attr.foregroundColor = ShosPalette.text
        return attr
    }
}

struct CodeBlockView: View {
    let language: String
    let code: String
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.isEmpty ? "код" : language)
                    .font(ShosFont.monoMedium(10.5))
                    .foregroundStyle(ShosPalette.textFaint)
                Spacer()
                Button {
                    UIPasteboard.general.string = code
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { copied = false }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 10, weight: .semibold))
                        Text(copied ? "Скопировано" : "Копировать")
                            .font(ShosFont.regular(10.5))
                    }
                    .foregroundStyle(copied ? ShosPalette.green : ShosPalette.textDim)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider().overlay(ShosPalette.line)

            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(code.split(separator: "\n", omittingEmptySubsequences: false).enumerated()),
                            id: \.offset) { _, line in
                        highlightedLine(String(line))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
        }
        .background(ShosPalette.surface.opacity(0.85),
                    in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous)
            .stroke(ShosPalette.line, lineWidth: 1))
    }

    private func highlightedLine(_ line: String) -> some View {
        let tokens = SyntaxHighlighter.tokens(for: line)
        var text = AttributedString("")
        for token in tokens {
            var piece = AttributedString(token.text)
            piece.foregroundColor = SyntaxHighlighter.color(for: token.kind)
            text += piece
        }
        return Text(text)
            .font(ShosFont.mono(12))
            .fixedSize(horizontal: true, vertical: false)
            .frame(minHeight: 18, alignment: .leading)
    }
}

struct ToolBlock: View {
    let run: ToolRun
    @State private var expanded = false

    private var tint: Color {
        switch run.status {
        case .running: return ShosPalette.yellow
        case .success: return ShosPalette.green
        case .failure: return ShosPalette.red
        }
    }

    private var mark: String {
        switch run.status {
        case .running: return "●"
        case .success: return "✓"
        case .failure: return "✕"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.13)) { expanded.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text(mark)
                        .font(ShosFont.mono(9.5))
                        .foregroundStyle(tint)
                    Text(run.name)
                        .font(ShosFont.monoSemibold(12))
                        .foregroundStyle(ShosPalette.text)
                    if !run.input.isEmpty {
                        Text(shortInput)
                            .font(ShosFont.mono(11.5))
                            .foregroundStyle(ShosPalette.textFaint)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(ShosPalette.textFaint)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                Divider().overlay(ShosPalette.line)
                if !run.diff.isEmpty {
                    VStack(alignment: .leading, spacing: 1) {
                        ForEach(run.diff) { line in
                            Text(signed(line))
                                .font(ShosFont.mono(11))
                                .foregroundStyle(diffColor(line))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                }
                if !run.output.isEmpty {
                    Divider().overlay(ShosPalette.line)
                    ScrollView {
                        Text(run.output)
                            .font(ShosFont.mono(11))
                            .foregroundStyle(ShosPalette.textDim)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(maxHeight: 200)
                    .padding(11)
                }
            }
        }
        .background(ShosPalette.surface.opacity(0.85),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .stroke(ShosPalette.line, lineWidth: 1))
    }

    private var shortInput: String {
        let flat = run.input.replacingOccurrences(of: "\n", with: " ")
        return flat.count > 42 ? String(flat.prefix(42)) + "…" : flat
    }

    private func signed(_ line: DiffLine) -> String {
        switch line.kind {
        case .add: return "+ " + line.text
        case .remove: return "− " + line.text
        case .context: return "  " + line.text
        }
    }

    private func diffColor(_ line: DiffLine) -> Color {
        switch line.kind {
        case .add: return ShosPalette.green
        case .remove: return ShosPalette.red
        case .context: return ShosPalette.textFaint
        }
    }
}

// MARK: - Sheets

struct SessionsSheet: View {
    @EnvironmentObject private var store: ShosStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                ShosBackground()
                List {
                    if !store.favoriteSessions.isEmpty {
                        Section("Избранное") {
                            ForEach(store.favoriteSessions) { session in
                                row(session)
                            }
                        }
                    }
                    Section("Все диалоги") {
                        if store.sessions.isEmpty {
                            Text("Пока нет диалогов")
                                .font(ShosFont.regular(14))
                                .foregroundStyle(ShosPalette.textDim)
                        }
                        ForEach(store.sessions) { session in
                            row(session)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .listRowBackground(ShosPalette.surface)
            }
            .navigationTitle("Диалоги")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Новый диалог") {
                        store.newSession()
                        dismiss()
                    }
                    .font(ShosFont.medium(14))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                        .font(ShosFont.medium(14))
                }
            }
        }
    }

    private func row(_ session: Session) -> some View {
        Button {
            store.open(session)
            dismiss()
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(session.title)
                        .font(ShosFont.medium(15))
                        .foregroundStyle(ShosPalette.text)
                        .lineLimit(1)
                    Text("\(session.messages.count) сообщений · \(session.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(ShosFont.regular(11.5))
                        .foregroundStyle(ShosPalette.textDim)
                }
                Spacer()
                Button {
                    store.toggleFavorite(session)
                } label: {
                    Image(systemName: session.favorite ? "star.fill" : "star")
                        .font(.system(size: 14))
                        .foregroundStyle(session.favorite ? ShosPalette.yellow : ShosPalette.textFaint)
                }
                .buttonStyle(.plain)
            }
        }
        .listRowBackground(ShosPalette.surface)
    }
}

struct ModelPickerSheet: View {
    @EnvironmentObject private var store: ShosStore
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    var body: some View {
        NavigationStack {
            ZStack {
                ShosBackground()
                List {
                    Section("Текущая модель") {
                        HStack {
                            Text(store.model)
                                .font(ShosFont.mono(12.5))
                                .foregroundStyle(ShosPalette.text)
                                .lineLimit(2)
                            Spacer()
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(ShosPalette.green)
                        }
                    }

                    Section("Уровень размышлений") {
                        ForEach(ThinkingLevel.allCases) { level in
                            Button {
                                store.thinking = level
                                store.saveSettings()
                            } label: {
                                HStack {
                                    Text(level.title)
                                        .font(ShosFont.regular(15))
                                        .foregroundStyle(ShosPalette.text)
                                    Spacer()
                                    if store.thinking == level {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(ShosPalette.green)
                                    }
                                }
                            }
                        }
                    }

                    Section("Модели") {
                        TextField("Поиск моделей", text: $search)
                            .font(ShosFont.regular(14))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Обновить список") {
                            Task { await store.refreshModels() }
                        }
                        .font(ShosFont.medium(14))

                        ForEach(grouped) { group in
                            if !group.models.isEmpty {
                                DisclosureGroup {
                                    ForEach(group.models) { entry in
                                        Button {
                                            store.model = entry.id
                                            store.saveSettings()
                                            dismiss()
                                        } label: {
                                            Text(entry.id)
                                                .font(ShosFont.mono(11.5))
                                                .foregroundStyle(store.model == entry.id ? ShosPalette.green : ShosPalette.text)
                                                .lineLimit(1)
                                        }
                                    }
                                } label: {
                                    Text(group.title)
                                        .font(ShosFont.medium(14))
                                        .foregroundStyle(ShosPalette.text)
                                }
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Модель")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                        .font(ShosFont.medium(14))
                }
            }
        }
    }

    private var grouped: [ModelGroup] {
        let filtered = search.isEmpty
            ? store.models
            : store.models.filter { $0.id.lowercased().contains(search.lowercased()) }
        var buckets: [String: [ModelEntry]] = [:]
        for entry in filtered {
            buckets[entry.family, default: []].append(entry)
        }
        var out: [ModelGroup] = []
        for family in ModelGroups.order {
            if let list = buckets.removeValue(forKey: family) {
                out.append(ModelGroup(title: family, models: list))
            }
        }
        for (family, list) in buckets {
            out.append(ModelGroup(title: family, models: list))
        }
        return out
    }
}
