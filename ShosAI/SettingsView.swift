import SwiftUI
import UIKit
import UniformTypeIdentifiers

// Settings sections follow EnumC1123w3 from the 3.6.0 APK:
// Settings, Model provider, Conversation length, AI rules, Voice,
// Screen control, Skills, APK builder — plus Environment and Plugins.

struct SettingsView: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        NavigationStack {
            ZStack {
                ShosBackground()
                List {
                    Section {
                        NavigationLink { ModelProviderSettings() } label: {
                            row("Model provider", "server.rack", store.model)
                        }
                        NavigationLink { ContextSettings() } label: {
                            row("Conversation length", "text.alignleft", "\(store.contextLength)")
                        }
                        NavigationLink { RulesSettings() } label: {
                            row("AI rules", "checklist", store.rules.isEmpty ? "Not set" : "\(store.rules.count) chars")
                        }
                        NavigationLink { VoiceSettings() } label: {
                            row("Voice", "mic.fill", store.voiceEnabled ? "On" : "Off")
                        }
                        NavigationLink { ScreenControlSettings() } label: {
                            row("Screen control", "hand.tap", "Not available")
                        }
                        NavigationLink { SkillsSettings() } label: {
                            row("Skills", "puzzlepiece.extension", "\(store.skills.count)")
                        }
                        NavigationLink { BuildSettings() } label: {
                            row("APK builder", "hammer", "Build service")
                        }
                        NavigationLink { EnvironmentSettings() } label: {
                            row("Environment", "shippingbox", "Sandbox")
                        }
                        NavigationLink { PluginsSettings() } label: {
                            row("Plugins", "puzzlepiece", "\(store.plugins.count)")
                        }
                    }

                    Section {
                        NavigationLink { PromptSettings() } label: {
                            row("Prompt", "text.alignleft", "\(store.prompt.count) chars")
                        }
                        NavigationLink { AppearanceSettings() } label: {
                            row("Appearance", "paintbrush", store.themeMode.label)
                        }
                    }

                    Section("About") {
                        HStack {
                            Text("Version")
                            Spacer()
                            Text("3.6.0 · iOS")
                                .foregroundStyle(ShosPalette.textDim)
                        }
                        Link(destination: URL(string: "https://t.me/voodynn")!) {
                            Label("Developer · voodynn", systemImage: "paperplane.fill")
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Settings")
        }
    }

    private func row(_ title: String, _ icon: String, _ detail: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(store.accentColor)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15))
                    .foregroundStyle(ShosPalette.text)
                if !detail.isEmpty {
                    Text(detail)
                        .font(.system(size: 11))
                        .foregroundStyle(ShosPalette.textDim)
                        .lineLimit(1)
                }
            }
        }
    }
}

struct ModelGroup: Identifiable {
    let id = UUID()
    let title: String
    let models: [ModelEntry]
}

struct ModelProviderSettings: View {
    @EnvironmentObject private var store: ShosStore
    @State private var search = ""

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("API") {
                    Picker("Provider", selection: $store.provider) {
                        ForEach(ApiProvider.allCases) { p in
                            Text(p.label).tag(p)
                        }
                    }
                    .onChange(of: store.provider) { _, _ in
                        store.saveSettings()
                        Task { await store.refreshModels() }
                    }
                    TextField("Endpoint", text: $store.endpoint)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit { store.saveSettings() }
                    SecureField("API key", text: $store.apiKey)
                        .onSubmit { store.saveSettings() }
                    TextField("Model", text: $store.model)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit { store.saveSettings() }
                }

                Section("Thinking") {
                    Picker("Level", selection: $store.thinking) {
                        ForEach(ThinkingLevel.allCases) { level in
                            Text(level.label).tag(level)
                        }
                    }
                    .onChange(of: store.thinking) { _, _ in store.saveSettings() }
                    Text("This model or server does not support the selected Thinking level. Choose another level or turn Thinking off.")
                        .font(.system(size: 11))
                        .foregroundStyle(ShosPalette.textDim)
                }

                Section("Models") {
                    TextField("Search models", text: $search)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Refresh model list") {
                        Task { await store.refreshModels() }
                    }
                    ForEach(grouped) { group in
                        if !group.models.isEmpty {
                            DisclosureGroup(group.title) {
                                ForEach(group.models) { entry in
                                    Button {
                                        store.model = entry.id
                                        store.saveSettings()
                                    } label: {
                                        HStack {
                                            Text(entry.id)
                                                .font(.system(size: 12, design: .monospaced))
                                                .foregroundStyle(store.model == entry.id ? store.accentColor : ShosPalette.text)
                                                .lineLimit(1)
                                            Spacer()
                                            if store.model == entry.id {
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 11, weight: .bold))
                                                    .foregroundStyle(store.accentColor)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Model provider")
        .navigationBarTitleDisplayMode(.inline)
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

struct ContextSettings: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("Conversation length") {
                    Stepper(value: $store.contextLength, in: 4096...2000000, step: 4096) {
                        Text("\(store.contextLength) tokens")
                    }
                    .onChange(of: store.contextLength) { _, _ in store.saveSettings() }
                    Text("Older messages beyond this length are dropped from the request.")
                        .font(.system(size: 11))
                        .foregroundStyle(ShosPalette.textDim)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Conversation length")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct RulesSettings: View {
    @EnvironmentObject private var store: ShosStore
    @State private var importing = false

    var body: some View {
        ZStack {
            ShosBackground()
            VStack(spacing: 12) {
                TextEditor(text: $store.rules)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(ShosPalette.text)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .glassSurface(cornerRadius: 14)
                    .padding(.horizontal, 16)
                    .onChange(of: store.rules) { _, newValue in
                        if newValue.count > 1_000_000 {
                            store.rules = String(newValue.prefix(1_000_000))
                        }
                        store.saveSettings()
                    }
                HStack {
                    Text("\(store.rules.count) / 1 000 000")
                        .font(.system(size: 11))
                        .foregroundStyle(ShosPalette.textDim)
                    Spacer()
                    Button("Import file") { importing = true }
                        .font(.system(size: 13))
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
            }
        }
        .navigationTitle("AI rules")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data, .plainText]) { result in
            if case .success(let url) = result {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                if let text = try? String(contentsOf: url, encoding: .utf8) {
                    store.rules = String(text.prefix(1_000_000))
                    store.saveSettings()
                }
            }
        }
    }
}

struct VoiceSettings: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("Voice") {
                    Toggle("Speak answers", isOn: $store.voiceEnabled)
                        .onChange(of: store.voiceEnabled) { _, _ in store.saveSettings() }
                    Picker("Language", selection: $store.voiceLanguage) {
                        Text("Russian").tag("ru")
                        Text("English").tag("en")
                        Text("Bulgarian").tag("bg")
                        Text("Ukrainian").tag("uk")
                        Text("Kazakh").tag("kk")
                        Text("Turkish").tag("tr")
                    }
                    .onChange(of: store.voiceLanguage) { _, _ in store.saveSettings() }
                    VStack(alignment: .leading) {
                        Text("Speed")
                            .font(.system(size: 12))
                            .foregroundStyle(ShosPalette.textDim)
                        Slider(value: $store.voiceSpeed, in: 0.1...0.9)
                            .onChange(of: store.voiceSpeed) { _, _ in store.saveSettings() }
                    }
                }
                Section("Conversation") {
                    Toggle("Voice conversation", isOn: $store.voiceListen)
                        .onChange(of: store.voiceListen) { _, _ in store.saveSettings() }
                    Toggle("Small reactions", isOn: $store.voiceReactions)
                        .onChange(of: store.voiceReactions) { _, _ in store.saveSettings() }
                    Text("The Android build ships an on-device ONNX voice pack. This iOS build speaks with the system ru-RU voice instead.")
                        .font(.system(size: 11))
                        .foregroundStyle(ShosPalette.textDim)
                }
                Section {
                    Button("Stop speaking") { store.voice.stop() }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Voice")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ScreenControlSettings: View {
    var body: some View {
        ZStack {
            ShosBackground()
            VStack(spacing: 14) {
                Image(systemName: "hand.tap")
                    .font(.system(size: 32))
                    .foregroundStyle(ShosPalette.textDim)
                Text("Screen control")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(ShosPalette.text)
                Text("On Android ShosAI reads and taps the screen through an AccessibilityService. iOS does not grant that access to third-party apps, so this section exists for parity and stays off.")
                    .font(.system(size: 13))
                    .foregroundStyle(ShosPalette.textDim)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
            }
        }
        .navigationTitle("Screen control")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SkillsSettings: View {
    @EnvironmentObject private var store: ShosStore
    @State private var name = ""
    @State private var instructions = ""

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("Installed") {
                    if store.skills.isEmpty {
                        Text("No skills installed.")
                            .foregroundStyle(ShosPalette.textDim)
                    }
                    ForEach(store.skills) { skill in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(skill.name)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(ShosPalette.text)
                                Spacer()
                                Button("Remove") { store.removeSkill(skill) }
                                    .font(.system(size: 12))
                                    .foregroundStyle(ShosPalette.red)
                            }
                            Text(skill.instructions.prefix(120))
                                .font(.system(size: 11))
                                .foregroundStyle(ShosPalette.textDim)
                                .lineLimit(2)
                        }
                    }
                }
                Section("Install a skill") {
                    TextField("Name", text: $name)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextEditor(text: $instructions)
                        .frame(minHeight: 90)
                        .font(.system(size: 12, design: .monospaced))
                    Button("Install") {
                        store.addSkill(name: name, instructions: instructions)
                        name = ""
                        instructions = ""
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Skills")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct BuildSettings: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("APK builder") {
                    TextField("Build service URL", text: $store.buildServerURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Save") { store.saveSettings() }
                }
                Section("Build tools and versions") {
                    HStack {
                        Text("Java")
                        Spacer()
                        Text("-").foregroundStyle(ShosPalette.textDim)
                    }
                    HStack {
                        Text("Gradle")
                        Spacer()
                        Text("-").foregroundStyle(ShosPalette.textDim)
                    }
                    HStack {
                        Text("Android SDK")
                        Spacer()
                        Text("-").foregroundStyle(ShosPalette.textDim)
                    }
                }
                Section {
                    Text("On Android ShosAI downloads Java, Gradle and the Android SDK into its own prefix and builds APKs on the phone. iOS cannot run that toolchain, so the builder section stays as a reference. Work that builds an app belongs on the build service URL set above.")
                        .font(.system(size: 11))
                        .foregroundStyle(ShosPalette.textDim)
                }
                Section("Sandbox") {
                    HStack {
                        Text("Project folder")
                        Spacer()
                        Text(store.projectFolder)
                            .foregroundStyle(ShosPalette.textDim)
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("APK builder")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct EnvironmentSettings: View {
    @EnvironmentObject private var store: ShosStore
    @State private var output: String = ""

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("Packages") {
                    Button("Run toolbox check") {
                        Task {
                            let r = await ToolRunner.run(name: "Bash", arguments: "{\"command\":\"ls\"}", store: store)
                            output = r.output
                        }
                    }
                    if !output.isEmpty {
                        Text(output)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(ShosPalette.textDim)
                    }
                }
                Section("Terminal") {
                    if store.terminal.isEmpty {
                        Text("No commands yet.")
                            .foregroundStyle(ShosPalette.textDim)
                    }
                    ForEach(store.terminal.suffix(20)) { entry in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.command)
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(entry.ok ? ShosPalette.green : ShosPalette.red)
                            Text(entry.text.prefix(200))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(ShosPalette.textDim)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Environment")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PluginsSettings: View {
    @EnvironmentObject private var store: ShosStore
    @State private var name = ""
    @State private var address = ""
    @State private var accessKey = ""

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("Connected") {
                    if store.plugins.isEmpty {
                        Text("Plugins need a secure https:// address.")
                            .font(.system(size: 11))
                            .foregroundStyle(ShosPalette.textDim)
                    }
                    ForEach(store.plugins) { plugin in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(plugin.name)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(ShosPalette.text)
                                Spacer()
                                Text(plugin.status)
                                    .font(.system(size: 11))
                                    .foregroundStyle(plugin.status == "Available" ? ShosPalette.green : ShosPalette.textDim)
                            }
                            Text(plugin.url)
                                .font(.system(size: 11))
                                .foregroundStyle(ShosPalette.textDim)
                                .lineLimit(1)
                            HStack {
                                Toggle("Enabled", isOn: Binding(
                                    get: { plugin.enabled },
                                    set: { _ in store.togglePlugin(plugin) }
                                ))
                                .font(.system(size: 12))
                                Spacer()
                                Button("Check") { Task { await store.checkPlugin(plugin) } }
                                    .font(.system(size: 12))
                                Button("Delete") { store.deletePlugin(plugin) }
                                    .font(.system(size: 12))
                                    .foregroundStyle(ShosPalette.red)
                            }
                        }
                    }
                }
                Section("Add a server") {
                    TextField("Name", text: $name)
                    TextField("https://…/mcp", text: $address)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Access key (optional)", text: $accessKey)
                    Button("Connect") {
                        store.addPlugin(name: name, url: address)
                        if let last = store.plugins.first, !accessKey.isEmpty {
                            var p = last
                            p.accessKey = accessKey
                            store.plugins[0] = p
                        }
                        name = ""; address = ""; accessKey = ""
                    }
                }
                Section {
                    Text("ShosAI connects to plugins that have an online address. Tools appear to the agent as plugin_<id>_<tool>.")
                        .font(.system(size: 11))
                        .foregroundStyle(ShosPalette.textDim)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Plugins")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PromptSettings: View {
    @EnvironmentObject private var store: ShosStore

    var body: some View {
        ZStack {
            ShosBackground()
            VStack(spacing: 10) {
                TextEditor(text: $store.prompt)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(ShosPalette.text)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .glassSurface(cornerRadius: 14)
                    .padding(.horizontal, 16)
                    .onChange(of: store.prompt) { _, _ in store.saveSettings() }
                HStack {
                    Text("\(store.prompt.count) chars")
                        .font(.system(size: 11))
                        .foregroundStyle(ShosPalette.textDim)
                    Spacer()
                    Button("Reset") {
                        store.prompt = ShosPrompt.defaultPrompt
                        store.saveSettings()
                    }
                    .font(.system(size: 13))
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
            }
        }
        .navigationTitle("Prompt")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AppearanceSettings: View {
    @EnvironmentObject private var store: ShosStore

    private let presets = ["#5CA0FF", "#34D399", "#FFB000", "#FF8A3D", "#FF6B6B", "#A78BFA"]

    var body: some View {
        ZStack {
            ShosBackground()
            Form {
                Section("Theme") {
                    Picker("Mode", selection: $store.themeMode) {
                        ForEach(ThemeMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .onChange(of: store.themeMode) { _, _ in store.saveSettings() }
                }
                Section("Accent color") {
                    HStack(spacing: 14) {
                        ForEach(presets, id: \.self) { hex in
                            Button {
                                store.accentHex = hex
                                store.saveSettings()
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(shosColor(fromHex: hex))
                                        .frame(width: 28, height: 28)
                                    if store.accentHex.uppercased() == hex.uppercased() {
                                        Circle()
                                            .stroke(Color.primary, lineWidth: 2)
                                            .frame(width: 36, height: 36)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }
}
