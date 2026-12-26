import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Файлы песочницы. Папку выбирает пользователь; инструменты агента
/// работают именно в ней.
struct SandboxView: View {
    @EnvironmentObject private var store: ShosStore
    @State private var entries: [SandboxEntry] = []
    @State private var currentPath: String = ""
    @State private var picking = false
    @State private var refreshTick = 0

    var body: some View {
        NavigationStack {
            ZStack {
                ShosBackground()
                if store.sandboxBookmark == nil {
                    emptyPrompt
                } else {
                    fileList
                }
            }
            .navigationTitle(store.sandboxName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        picking = true
                    } label: {
                        Image(systemName: "folder.badge.plus")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(ShosPalette.text)
                    }
                }
            }
            .fileImporter(isPresented: $picking,
                          allowedContentTypes: [.folder],
                          allowsMultipleSelection: false) { result in
                if case .success(let urls) = result, let url = urls.first {
                    store.setSandboxFolder(url)
                    currentPath = ""
                    refresh()
                }
            }
            .onAppear { refresh() }
            .onChange(of: refreshTick) { _, _ in refresh() }
        }
    }

    private var emptyPrompt: some View {
        VStack(spacing: 16) {
            Image(systemName: "folder")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(ShosPalette.textFaint)
            Text("Папка не выбрана")
                .font(ShosFont.semibold(18))
                .foregroundStyle(ShosPalette.text)
            Text("Выбери папку в Файлах — агент будет читать и менять файлы только в ней.")
                .font(ShosFont.regular(13.5))
                .foregroundStyle(ShosPalette.textDim)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Button {
                picking = true
            } label: {
                Text("Выбрать папку")
                    .font(ShosFont.medium(15))
                    .foregroundStyle(ShosPalette.canvas)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(ShosPalette.text, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
        }
    }

    private var fileList: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if !currentPath.isEmpty {
                    Button {
                        currentPath = (currentPath as NSString).deletingLastPathComponent
                        refresh()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(ShosPalette.text)
                    }
                }
                Text(currentPath.isEmpty ? "/" : "/" + currentPath)
                    .font(ShosFont.mono(11.5))
                    .foregroundStyle(ShosPalette.textDim)
                    .lineLimit(1)
                Spacer()
                Button {
                    refresh()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(ShosPalette.textDim)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(ShosPalette.surface.opacity(0.6))

            if entries.isEmpty {
                Spacer()
                Text("Папка пуста")
                    .font(ShosFont.regular(14))
                    .foregroundStyle(ShosPalette.textDim)
                Spacer()
            } else {
                List {
                    ForEach(entries) { entry in
                        Button {
                            if entry.isDirectory {
                                currentPath = entry.path
                                refresh()
                            } else {
                                store.attachFile(entry.url)
                            }
                        } label: {
                            HStack(spacing: 11) {
                                Image(systemName: entry.icon)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(entry.isDirectory ? ShosPalette.blue : ShosPalette.textDim)
                                    .frame(width: 22)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.name)
                                        .font(ShosFont.regular(14.5))
                                        .foregroundStyle(ShosPalette.text)
                                        .lineLimit(1)
                                    Text(entry.detail)
                                        .font(ShosFont.mono(10.5))
                                        .foregroundStyle(ShosPalette.textFaint)
                                }
                                Spacer()
                                if entry.isDirectory {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(ShosPalette.textFaint)
                                }
                            }
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparatorTint(ShosPalette.line)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
    }

    private func refresh() {
        let root = store.pickedSandboxURL() ?? ToolRunner.defaultSandbox
        let base = currentPath.isEmpty ? root : root.appendingPathComponent(currentPath)
        let items = (try? FileManager.default.contentsOfDirectory(
            at: base,
            includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey],
            options: [.skipsHiddenFiles])) ?? []
        entries = items.map { url in
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey])
            let isDir = values?.isDirectory ?? false
            return SandboxEntry(url: url,
                                name: url.lastPathComponent,
                                isDirectory: isDir,
                                size: values?.fileSize ?? 0,
                                path: currentPath.isEmpty
                                    ? url.lastPathComponent
                                    : currentPath + "/" + url.lastPathComponent)
        }
        .sorted { ($0.isDirectory ? 0 : 1, $0.name.lowercased()) < ($1.isDirectory ? 0 : 1, $1.name.lowercased()) }
    }
}

struct SandboxEntry: Identifiable {
    let id = UUID()
    let url: URL
    let name: String
    let isDirectory: Bool
    let size: Int
    let path: String

    var detail: String {
        if isDirectory { return "папка" }
        let kb = Double(size) / 1024.0
        return kb < 1024 ? String(format: "%.0f КБ", kb) : String(format: "%.1f МБ", kb / 1024.0)
    }

    var icon: String {
        if isDirectory { return "folder.fill" }
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "swift", "swiftui": return "swift"
        case "md", "txt": return "doc.text"
        case "json", "yaml", "yml", "toml": return "curlybraces"
        case "png", "jpg", "jpeg", "heic", "webp": return "photo"
        case "zip", "tar", "gz": return "shippingbox"
        default: return "doc"
        }
    }
}
