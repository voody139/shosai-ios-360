import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: ShosStore
    @State private var pickingFolder = false

    var body: some View {
        NavigationStack {
            ZStack {
                ShosBackground()
                List {
                    Section("Подключение") {
                        NavigationLink { ProviderSettings() } label: {
                            row("Провайдер и ключ", "server.rack", store.model)
                        }
                        NavigationLink { ContextSettings() } label: {
                            row("Длина диалога", "text.alignleft", "\(store.contextLength) токенов")
                        }
                    }

                    Section("Песочница") {
                        Button {
                            pickingFolder = true
                        } label: {
                            row("Папка для работы", "folder",
                                store.sandboxPath.isEmpty ? "не выбрана" : store.sandboxPath)
                        }
                        .buttonStyle(.plain)
                        if store.sandboxBookmark != nil {
                            Button {
                                store.clearSandboxFolder()
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "folder.badge.minus")
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(ShosPalette.red)
                                        .frame(width: 24)
                                    Text("Сбросить папку")
                                        .font(ShosFont.regular(15))
                                        .foregroundStyle(ShosPalette.red)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Section("Агент") {
                        NavigationLink { RulesSettings() } label: {
                            row("Правила", "checklist",
                                store.rules.isEmpty ? "не заданы" : "\(store.rules.count) симв.")
                        }
                        NavigationLink { PromptSettings() } label: {
                            row("Системный промпт", "text.alignleft", "\(store.prompt.count) симв.")
                        }
                        NavigationLink { SkillsSettings() } label: {
                            row("Навыки", "puzzlepiece.extension", "\(store.skills.count)")
                        }
                        NavigationLink { PluginsSettings() } label: {
                            row("Плагины", "puzzlepiece", "\(store.plugins.count)")
                        }
                    }

                    Section("Голос") {
                        NavigationLink { VoiceSettings() } label: {
                            row("Озвучивание", "mic.fill", store.voiceEnabled ? "включено" : "выключено")
                        }
                    }

                    Section("Оформление") {
                        NavigationLink { AppearanceSettings() } label: {
                            row("Тема и фон", "paintbrush", store.backdrop.title)
                        }
                    }

                    Section("О приложении") {
                        HStack {
                            Text("Версия")
                                .font(ShosFont.regular(15))
                                .foregroundStyle(ShosPalette.text)
                            Spacer()
                            Text("3.6.0")
                                .font(ShosFont.mono(13))
                                .foregroundStyle(ShosPalette.textDim)
                        }
                        Link(destination: URL(string: "https://t.me/voodynn")!) {
                            row("Разработчик", "paperplane.fill", "t.me/voodynn")
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .listRowBackground(ShosPalette.surface)
            }
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.inline)
            .fileImporter(isPresented: $pickingFolder,
                          allowedContentTypes: [.folder],
                          allowsMultipleSelection: false) { result in
                if case .success(let urls) = result, let url = urls.first {
                    store.setSandboxFolder(url)
                }
            }
        }
    }

    private func row(_ title: String, _ icon: String, _ detail: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(ShosPalette.text)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(ShosFont.regular(15))
                    .foregroundStyle(ShosPalette.text)
                if !detail.isEmpty {
                    Text(detail)
                        .font(ShosFont.regular(11.5))
                        .foregroundStyle(ShosPalette.textDim)
                        .lineLimit(1)
                }
            }
        }
    }
}

// MARK: - Provider

struct ProviderSettings: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("API") {
                    TextField("Адрес", text: $store.endpoint)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit { store.saveSettings() }
                    SecureField("Ключ", text: $store.apiKey)
                        .onSubmit { store.saveSettings() }
                    TextField("Модель", text: $store.model)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit { store.saveSettings() }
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
                        .buttonStyle(.plain)
                    }
                }
                Section {
                    Button("Сохранить") { store.saveSettings() }
                        .font(ShosFont.medium(15))
                }
            }
            .scrollContentBackground(.hidden)
            .tint(ShosPalette.text)
        }
        .navigationTitle("Провайдер")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ContextSettings: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("Длина диалога") {
                    Stepper(value: $store.contextLength, in: 4096...2_000_000, step: 4096) {
                        Text("\(store.contextLength) токенов")
                            .font(ShosFont.regular(15))
                            .foregroundStyle(ShosPalette.text)
                    }
                    .onChange(of: store.contextLength) { _, _ in store.saveSettings() }
                }
                Section {
                    Text("Старые сообщения сверх этой длины не отправляются модели.")
                        .font(ShosFont.regular(12))
                        .foregroundStyle(ShosPalette.textDim)
                }
            }
            .scrollContentBackground(.hidden)
            .tint(ShosPalette.text)
        }
        .navigationTitle("Длина диалога")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Rules and prompt

struct RulesSettings: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        ZStack {
            ShosBackground()
            VStack(spacing: 0) {
                editor($store.rules, limit: 1_000_000)
            }
        }
        .navigationTitle("Правила")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func editor(_ text: Binding<String>, limit: Int) -> some View {
        TextEditor(text: text)
            .font(ShosFont.mono(13))
            .foregroundStyle(ShosPalette.text)
            .scrollContentBackground(.hidden)
            .tint(ShosPalette.text)
            .padding(12)
            .background(ShosPalette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(16)
            .onChange(of: text.wrappedValue) { _, newValue in
                if newValue.count > limit {
                    text.wrappedValue = String(newValue.prefix(limit))
                }
                store.saveSettings()
            }
    }
}

struct PromptSettings: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        ZStack {
            ShosBackground()
            VStack(spacing: 12) {
                TextEditor(text: $store.prompt)
                    .font(ShosFont.mono(13))
                    .foregroundStyle(ShosPalette.text)
                    .scrollContentBackground(.hidden)
                    .tint(ShosPalette.text)
                    .padding(12)
                    .background(ShosPalette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .padding(.horizontal, 16)
                    .onChange(of: store.prompt) { _, _ in store.saveSettings() }
                HStack {
                    Text("\(store.prompt.count) символов")
                        .font(ShosFont.mono(11))
                        .foregroundStyle(ShosPalette.textDim)
                    Spacer()
                    Button("Сбросить") {
                        store.prompt = ShosPrompt.defaultPrompt
                        store.saveSettings()
                    }
                    .font(ShosFont.medium(13))
                    .foregroundStyle(ShosPalette.text)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
            }
        }
        .navigationTitle("Системный промпт")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Voice

struct VoiceSettings: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("Озвучивание") {
                    Toggle("Читать ответы", isOn: $store.voiceEnabled)
                        .font(ShosFont.regular(15))
                        .onChange(of: store.voiceEnabled) { _, _ in store.saveSettings() }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Скорость")
                            .font(ShosFont.regular(12))
                            .foregroundStyle(ShosPalette.textDim)
                        Slider(value: $store.voiceSpeed, in: 0.1...0.9)
                            .tint(ShosPalette.text)
                            .onChange(of: store.voiceSpeed) { _, _ in store.saveSettings() }
                    }
                }
                Section {
                    Button("Остановить речь") { store.voice.stop() }
                        .font(ShosFont.medium(15))
                        .foregroundStyle(ShosPalette.text)
                }
            }
            .scrollContentBackground(.hidden)
            .tint(ShosPalette.text)
        }
        .navigationTitle("Голос")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Skills

struct SkillsSettings: View {
    @EnvironmentObject private var store: ShosStore
    @State private var name = ""
    @State private var instructions = ""

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("Установленные") {
                    if store.skills.isEmpty {
                        Text("Навыков нет")
                            .font(ShosFont.regular(13))
                            .foregroundStyle(ShosPalette.textDim)
                    }
                    ForEach(store.skills) { skill in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(skill.name)
                                    .font(ShosFont.medium(14))
                                    .foregroundStyle(ShosPalette.text)
                                Spacer()
                                Button("Удалить") { store.removeSkill(skill) }
                                    .font(ShosFont.regular(12))
                                    .foregroundStyle(ShosPalette.red)
                            }
                            Text(skill.instructions.prefix(120))
                                .font(ShosFont.regular(11.5))
                                .foregroundStyle(ShosPalette.textDim)
                                .lineLimit(2)
                        }
                    }
                }
                Section("Добавить навык") {
                    TextField("Название", text: $name)
                        .font(ShosFont.regular(14))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextEditor(text: $instructions)
                        .font(ShosFont.mono(12))
                        .frame(minHeight: 90)
                    Button("Установить") {
                        store.addSkill(name: name, instructions: instructions)
                        name = ""
                        instructions = ""
                    }
                    .font(ShosFont.medium(14))
                }
            }
            .scrollContentBackground(.hidden)
            .tint(ShosPalette.text)
        }
        .navigationTitle("Навыки")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Plugins

struct PluginsSettings: View {
    @EnvironmentObject private var store: ShosStore
    @State private var name = ""
    @State private var address = ""
    @State private var accessKey = ""

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("Подключённые") {
                    if store.plugins.isEmpty {
                        Text("Подключай MCP-серверы по https://")
                            .font(ShosFont.regular(12))
                            .foregroundStyle(ShosPalette.textDim)
                    }
                    ForEach(store.plugins) { plugin in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(plugin.name)
                                    .font(ShosFont.medium(14))
                                    .foregroundStyle(ShosPalette.text)
                                Spacer()
                                Text(plugin.status)
                                    .font(ShosFont.regular(11))
                                    .foregroundStyle(plugin.status == "Available" ? ShosPalette.green : ShosPalette.textDim)
                            }
                            Text(plugin.url)
                                .font(ShosFont.mono(10.5))
                                .foregroundStyle(ShosPalette.textDim)
                                .lineLimit(1)
                            HStack(spacing: 14) {
                                Toggle("Включён", isOn: Binding(
                                    get: { plugin.enabled },
                                    set: { _ in store.togglePlugin(plugin) }
                                ))
                                .font(ShosFont.regular(12))
                                Spacer()
                                Button("Проверить") { Task { await store.checkPlugin(plugin) } }
                                    .font(ShosFont.regular(12))
                                Button("Удалить") { store.deletePlugin(plugin) }
                                    .font(ShosFont.regular(12))
                                    .foregroundStyle(ShosPalette.red)
                            }
                        }
                    }
                }
                Section("Добавить сервер") {
                    TextField("Название", text: $name)
                        .textInputAutocapitalization(.never)
                    TextField("https://…/mcp", text: $address)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Ключ доступа", text: $accessKey)
                    Button("Подключить") {
                        store.addPlugin(name: name, url: address)
                        if !accessKey.isEmpty, !store.plugins.isEmpty {
                            store.plugins[0].accessKey = accessKey
                            store.saveSettings()
                        }
                        name = ""; address = ""; accessKey = ""
                    }
                    .font(ShosFont.medium(14))
                }
                Section {
                    Text("Инструменты сервера появляются у агента как plugin_<id>_<tool>.")
                        .font(ShosFont.regular(11.5))
                        .foregroundStyle(ShosPalette.textDim)
                }
            }
            .scrollContentBackground(.hidden)
            .tint(ShosPalette.text)
        }
        .navigationTitle("Плагины")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Appearance

struct AppearanceSettings: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("Тема") {
                    Picker("Режим", selection: $store.themeMode) {
                        ForEach(ThemeMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .onChange(of: store.themeMode) { _, _ in store.saveSettings() }
                }
                Section("Фон чата") {
                    ForEach(ShosBackdrop.allCases) { backdrop in
                        Button {
                            store.backdrop = backdrop
                            store.saveSettings()
                        } label: {
                            HStack(spacing: 12) {
                                backdropSwatch(backdrop)
                                Text(backdrop.title)
                                    .font(ShosFont.regular(15))
                                    .foregroundStyle(ShosPalette.text)
                                Spacer()
                                if store.backdrop == backdrop {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(ShosPalette.green)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .tint(ShosPalette.text)
        }
        .navigationTitle("Оформление")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func backdropSwatch(_ backdrop: ShosBackdrop) -> some View {
        if let name = backdrop.asset, let image = UIImage(named: name) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 42, height: 42)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(ShosPalette.canvas)
                .frame(width: 42, height: 42)
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(ShosPalette.line, lineWidth: 1))
        }
    }
}
