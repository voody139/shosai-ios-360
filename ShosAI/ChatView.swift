import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct AgentView: View {
    @EnvironmentObject private var store: ShosStore
    @State private var showSessions = false
    @State private var importing = false

    var body: some View {
        NavigationStack {
            ZStack {
                ShosBackground()
                VStack(spacing: 0) {
                    topBar
                    if store.messages.isEmpty {
                        EmptyAgentView()
                    } else {
                        transcript
                    }
                    composer
                }
            }
            .sheet(isPresented: $showSessions) { SessionsDrawer() }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.data, .plainText]) { result in
                if case .success(let url) = result { store.importText(from: url) }
            }
            .alert("ShosAI", isPresented: Binding(get: { store.errorMessage != nil },
                                                 set: { if !$0 { store.errorMessage = nil } })) {
                Button("OK") { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button { showSessions = true } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(ShosPalette.text)
                    .frame(width: 34, height: 34)
                    .background(ShosPalette.surface, in: Circle())
            }
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(store.isProcessing ? ShosPalette.yellow : ShosPalette.green)
                        .frame(width: 7, height: 7)
                    Text("ShosAI")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(ShosPalette.text)
                }
                Text(store.sessionTitle)
                    .font(.system(size: 11))
                    .foregroundStyle(ShosPalette.textDim)
                    .lineLimit(1)
            }
            Spacer()
            if store.isProcessing {
                Text("✓ \(store.elapsedSeconds) s")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(ShosPalette.textDim)
            }
            Button { store.newSession() } label: {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(ShosPalette.text)
                    .frame(width: 34, height: 34)
                    .background(ShosPalette.surface, in: Circle())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(store.messages) { message in
                        MessageBlock(message: message).id(message.id)
                    }
                    if store.isProcessing {
                        HStack(spacing: 8) {
                            ProgressView().tint(ShosPalette.textDim)
                            Text("Working")
                                .font(.system(size: 13))
                                .foregroundStyle(ShosPalette.textDim)
                        }
                        .padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
            .onChange(of: store.messages.count) { _, _ in
                if let last = store.messages.last {
                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
        }
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Button { importing = true } label: {
                Image(systemName: "paperclip")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(ShosPalette.textDim)
                    .frame(width: 36, height: 36)
                    .background(ShosPalette.surface, in: Circle())
            }
            TextField("Ask ShosAI", text: $store.draft, axis: .vertical)
                .lineLimit(1...5)
                .font(.system(size: 15))
                .foregroundStyle(ShosPalette.text)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .glassSurface(cornerRadius: 18)
            if store.isProcessing {
                Button { store.cancel() } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 36, height: 36)
                        .background(ShosPalette.red, in: Circle())
                }
            } else {
                Button { store.send() } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(canSend ? Color.black : ShosPalette.textDim)
                        .frame(width: 36, height: 36)
                        .background(canSend ? store.accentColor : ShosPalette.surface, in: Circle())
                }
                .disabled(!canSend)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(ShosPalette.canvas.opacity(0.94))
    }

    private var canSend: Bool {
        !store.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !store.isProcessing
    }
}

struct EmptyAgentView: View {
    @EnvironmentObject private var store: ShosStore

    private let hints = [
        "Открой проект и опиши, что нужно сделать",
        "Прочитай README.md и объясни коротко",
        "Собери список файлов и покажи дерево",
        "Проверь, что лежит в песочнице"
    ]

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            ZStack {
                Circle()
                    .fill(store.accentColor.opacity(0.16))
                    .frame(width: 84, height: 84)
                Image(systemName: "sparkles")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(store.accentColor)
            }
            VStack(spacing: 6) {
                Text("ShosAI")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(ShosPalette.text)
                Text("Type a message to begin")
                    .font(.system(size: 14))
                    .foregroundStyle(ShosPalette.textDim)
            }
            VStack(spacing: 10) {
                ForEach(hints, id: \.self) { hint in
                    Button {
                        store.draft = hint
                        store.send()
                    } label: {
                        HStack {
                            Text(hint)
                                .font(.system(size: 14))
                                .foregroundStyle(ShosPalette.text)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(ShosPalette.textDim)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity)
                        .glassSurface(cornerRadius: 14)
                    }
                }
            }
            .padding(.horizontal, 20)
            Spacer()
            Spacer()
        }
    }
}

struct MessageBlock: View {
    let message: ChatMsg

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if message.role == .user {
                Spacer(minLength: 40)
                VStack(alignment: .trailing, spacing: 4) {
                    Text(message.text)
                        .font(.system(size: 15))
                        .foregroundStyle(ShosPalette.text)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(ShosPalette.surfaceHi, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    stamp
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    header
                    if !message.thinking.isEmpty { thinkingBlock }
                    if !message.text.isEmpty {
                        Text(message.text)
                            .font(.system(size: 15))
                            .foregroundStyle(ShosPalette.text)
                            .textSelection(.enabled)
                    }
                    ForEach(message.tools) { tool in
                        ToolBlock(run: tool)
                    }
                }
                Spacer(minLength: 20)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(ShosPalette.accent)
            Text("ShosAI")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ShosPalette.text)
            Text(message.time.formatted(date: .omitted, time: .shortened))
                .font(.system(size: 11))
                .foregroundStyle(ShosPalette.textDim)
        }
    }

    private var stamp: some View {
        Text(message.time.formatted(date: .omitted, time: .shortened))
            .font(.system(size: 11))
            .foregroundStyle(ShosPalette.textDim)
    }

    private var thinkingBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Thinking")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(ShosPalette.textDim)
            Text(message.thinking)
                .font(.system(size: 12))
                .foregroundStyle(ShosPalette.textDim)
                .textSelection(.enabled)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ShosPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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

    private var statusWord: String {
        switch run.status {
        case .running: return "Working"
        case .success: return "Done"
        case .failure: return "Failed"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.14)) { expanded.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text(mark)
                        .font(.system(size: 10))
                        .foregroundStyle(tint)
                    Text(run.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(ShosPalette.text)
                    Text(run.input)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(ShosPalette.textDim)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(statusWord)
                        .font(.system(size: 11))
                        .foregroundStyle(tint)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
            }
            .buttonStyle(.plain)

            if expanded {
                Divider().overlay(ShosPalette.line)
                if !run.diff.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(run.diff) { line in
                            Text((line.kind == .add ? "+" : line.kind == .remove ? "−" : " ") + line.text)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(line.kind == .add ? ShosPalette.green
                                                 : line.kind == .remove ? ShosPalette.red
                                                 : ShosPalette.textDim)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(10)
                    Divider().overlay(ShosPalette.line)
                }
                if !run.output.isEmpty {
                    ScrollView {
                        Text(run.output)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(ShosPalette.textDim)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 220)
                    .padding(10)
                }
            }
        }
        .background(ShosPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(ShosPalette.line, lineWidth: 1)
        )
    }
}

struct SessionsDrawer: View {
    @EnvironmentObject private var store: ShosStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                ShosBackground()
                List {
                    if !store.favoriteSessions.isEmpty {
                        Section("Favorites") {
                            ForEach(store.favoriteSessions) { session in
                                row(session)
                            }
                        }
                    }
                    Section("All sessions") {
                        if store.sessions.isEmpty {
                            Text("No sessions yet.")
                                .foregroundStyle(ShosPalette.textDim)
                        }
                        ForEach(store.sessions) { session in
                            row(session)
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                store.delete(store.sessions[index])
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Sessions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("New session") {
                        store.newSession()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func row(_ session: Session) -> some View {
        Button {
            store.open(session)
            dismiss()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(session.title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(ShosPalette.text)
                        .lineLimit(1)
                    Text("\(session.messages.count) messages · \(session.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.system(size: 11))
                        .foregroundStyle(ShosPalette.textDim)
                }
                Spacer()
                Button {
                    store.toggleFavorite(session)
                } label: {
                    Image(systemName: session.favorite ? "star.fill" : "star")
                        .foregroundStyle(session.favorite ? ShosPalette.yellow : ShosPalette.textDim)
                }
                .buttonStyle(.plain)
            }
        }
        .listRowBackground(ShosPalette.surface)
    }
}

struct SessionsView: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        NavigationStack {
            ZStack {
                ShosBackground()
                List {
                    if !store.favoriteSessions.isEmpty {
                        Section("Favorites") {
                            ForEach(store.favoriteSessions) { session in
                                row(session)
                            }
                        }
                    }
                    Section("All sessions") {
                        if store.sessions.isEmpty {
                            Text("No sessions yet. Start a chat.")
                                .foregroundStyle(ShosPalette.textDim)
                        }
                        ForEach(store.sessions) { session in
                            row(session)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Sessions")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New session") { store.newSession() }
                }
            }
        }
    }

    private func row(_ session: Session) -> some View {
        Button {
            store.open(session)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(session.title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(ShosPalette.text)
                    .lineLimit(1)
                Text("\(session.messages.count) messages · \(session.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.system(size: 11))
                    .foregroundStyle(ShosPalette.textDim)
            }
        }
        .listRowBackground(ShosPalette.surface)
    }
}
