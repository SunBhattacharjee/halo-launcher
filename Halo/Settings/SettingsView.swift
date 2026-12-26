import Combine
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    let environment: AppEnvironment

    var body: some View {
        TabView {
            GeneralSettingsView(preferences: environment.preferences, hotkeyStatus: environment.hotkeyStatus, usage: environment.usage, snippets: environment.snippetStore)
                .tabItem { Label("General", systemImage: "gearshape") }
            AppearanceSettingsView(preferences: environment.preferences, weatherService: environment.weatherService)
                .tabItem { Label("Appearance", systemImage: "sparkles") }
            WebSearchSettingsView(preferences: environment.preferences, isBuiltInKeyword: environment.isBuiltInKeyword)
                .tabItem { Label("Web Search", systemImage: "globe") }
            SearchSettingsView(preferences: environment.preferences)
                .tabItem { Label("Search", systemImage: "magnifyingglass") }
            KeywordSettingsView(preferences: environment.preferences)
                .tabItem { Label("Keywords", systemImage: "character.cursor.ibeam") }
            ClipboardSettingsView(preferences: environment.preferences, store: environment.clipboardStore)
                .tabItem { Label("Clipboard", systemImage: "doc.on.clipboard") }
            if FeatureFlags.isEnabled(.snippets) {
                SnippetsSettingsView(store: environment.snippetStore, preferences: environment.preferences)
                    .tabItem { Label("Snippets", systemImage: "text.quote") }
            }
            PermissionsSettingsView()
                .tabItem { Label("Permissions", systemImage: "lock.shield") }
        }
        .frame(width: 680, height: 480)
        .onAppear { SettingsWindowPresenter.shared.prepareToShow() }
    }
}

struct GeneralSettingsView: View {
    @ObservedObject var preferences: Preferences
    @ObservedObject var hotkeyStatus: HotkeyStatus
    let usage: UsageStore
    let snippets: SnippetStore
    @State private var launchAtLogin = LaunchAtLogin.isEnabled

    var body: some View {
        Form {
            Section {
                HotkeyPicker(title: "Open Halo", selection: $preferences.launcherHotkey, presets: Hotkey.launcherPresets, error: hotkeyStatus.error(for: .launcher))
                HotkeyPicker(title: "Clipboard History", selection: $preferences.clipboardHotkey, presets: Hotkey.clipboardPresets, error: hotkeyStatus.error(for: .clipboard))
                if FeatureFlags.isEnabled(.contextSearch) {
                    HotkeyPicker(title: "Context Search", selection: $preferences.contextHotkey, presets: Hotkey.contextPresets, error: hotkeyStatus.error(for: .context))
                }
            } header: {
                Text("Hotkeys")
            } footer: {
                Text("To use ⌘Space, first turn off the Spotlight shortcut in System Settings › Keyboard › Keyboard Shortcuts.")
                    .foregroundStyle(.secondary)
            }
            Section("Startup") {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in LaunchAtLogin.set(enabled) }
            }
            TimeZoneSettingsSection(preferences: preferences)
            BackupSettingsSection(preferences: preferences, usage: usage, snippets: snippets)
        }
        .formStyle(.grouped)
    }
}

struct HotkeyPicker: View {
    let title: String
    @Binding var selection: Hotkey
    let presets: [Hotkey]
    var error: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Picker(title, selection: $selection) {
                ForEach(options) { hotkey in
                    Text(hotkey.displayString).tag(hotkey)
                }
            }
            if let error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    private var options: [Hotkey] {
        presets.contains(selection) ? presets : [selection] + presets
    }
}

struct BackupSettingsSection: View {
    let preferences: Preferences
    let usage: UsageStore
    let snippets: SnippetStore
    @State private var includeUsage = true
    @State private var status: String?
    @State private var isError = false

    var body: some View {
        Section {
            Toggle("Include learned rankings", isOn: $includeUsage)
            HStack {
                Button("Export Settings…", action: exportSettings)
                Button("Import Settings…", action: importSettings)
            }
            if let status {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(isError ? Color.red : Color.secondary)
            }
        } header: {
            Text("Backup")
        } footer: {
            Text("Moves hotkeys, web searches, snippets and clipboard preferences between Macs. The file includes the text of your snippets. Clipboard history is never included.")
                .foregroundStyle(.secondary)
        }
    }

    private func exportSettings() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Halo Settings.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        run("Exported to \(url.lastPathComponent).") {
            try SettingsBackupService.export(preferences: preferences, usage: usage, snippets: snippets, includeUsage: includeUsage, to: url)
        }
    }

    private func importSettings() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        run("Imported settings from \(url.lastPathComponent).") {
            try SettingsBackupService.restore(from: url, preferences: preferences, usage: usage, snippets: snippets)
        }
    }

    private func run(_ success: String, _ work: () throws -> Void) {
        do {
            try work()
            status = success
            isError = false
        } catch {
            status = error.localizedDescription
            isError = true
        }
    }
}

struct WebSearchSettingsView: View {
    @ObservedObject var preferences: Preferences
    let isBuiltInKeyword: (String) -> Bool

    var body: some View {
        Form {
            Section {
                ForEach($preferences.webSearchEngines) { $engine in
                    WebSearchEngineRow(engine: $engine, isBuiltIn: isBuiltInKeyword(engine.keyword)) { remove(engine.id) }
                }
            } header: {
                Text("Type a keyword, a space, then your search. Use {query} in the URL.")
            }
            Section {
                HStack {
                    Button("Add Search", action: add)
                    Spacer()
                    Button("Restore Defaults") { preferences.webSearchEngines = WebSearchEngine.defaults }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func add() {
        preferences.webSearchEngines.append(
            WebSearchEngine(name: "New Search", keyword: "", urlTemplate: "https://example.com/search?q={query}")
        )
    }

    private func remove(_ id: UUID) {
        preferences.webSearchEngines.removeAll { $0.id == id }
    }
}

struct WebSearchEngineRow: View {
    @Binding var engine: WebSearchEngine
    let isBuiltIn: Bool
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Toggle("Enabled", isOn: $engine.isEnabled)
                    .labelsHidden()
                TextField("Name", text: $engine.name, prompt: Text("Name"))
                    .labelsHidden()
                TextField("Keyword", text: $engine.keyword, prompt: Text("Keyword"))
                    .labelsHidden()
                    .frame(width: 80)
                Toggle("Fallback", isOn: $engine.isFallback)
                    .toggleStyle(.checkbox)
                Button(action: onDelete) {
                    Image(systemName: "minus.circle")
                }
                .buttonStyle(.borderless)
            }
            TextField("URL", text: $engine.urlTemplate, prompt: Text("https://example.com/search?q={query}"))
                .labelsHidden()
                .font(.system(.caption, design: .monospaced))
            if isBuiltIn {
                Text("“\(engine.keyword)” is a built-in Halo keyword, so this search won't trigger. Pick another keyword.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 2)
    }
}

struct SearchSettingsView: View {
    @ObservedObject var preferences: Preferences

    var body: some View {
        Form {
            Section {
                Toggle("Search files with \(fileKeywords)", isOn: $preferences.fileSearchEnabled)
            } footer: {
                Text("Type \(preferences.keywords(for: .files).first ?? "f"), a space, then part of a file name. Halo uses your Mac's Spotlight index and doesn't store an index of its own. Change the keywords in the Keywords tab.")
                    .foregroundStyle(.secondary)
            }
            Section("Folders") {
                ForEach(preferences.fileSearchFolders, id: \.self) { path in
                    HStack {
                        Image(nsImage: IconCache.shared.icon(forPath: path))
                            .resizable()
                            .frame(width: 16, height: 16)
                        Text((path as NSString).abbreviatingWithTildeInPath)
                        Spacer()
                        Button {
                            preferences.fileSearchFolders.removeAll { $0 == path }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                    }
                }
                HStack {
                    Button("Add Folder…", action: addFolder)
                    Spacer()
                    Button("Restore Defaults") {
                        preferences.fileSearchFolders = Preferences.defaultFileSearchFolders
                    }
                }
            }
            .disabled(!preferences.fileSearchEnabled)
            if FeatureFlags.isEnabled(.currency) {
                CurrencySettingsSection(preferences: preferences)
            }
        }
        .formStyle(.grouped)
    }

    private var fileKeywords: String {
        preferences.keywords(for: .files).map { "“\($0)”" }.joined(separator: " or ")
    }

    private func addFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        let added = panel.urls.map(\.path).filter { !preferences.fileSearchFolders.contains($0) }
        preferences.fileSearchFolders.append(contentsOf: added)
    }
}

struct KeywordSettingsView: View {
    @ObservedObject var preferences: Preferences

    var body: some View {
        Form {
            Section {
                ForEach(KeywordFeature.allCases.filter(\.isAvailable)) { feature in
                    KeywordRow(feature: feature, preferences: preferences)
                }
            } footer: {
                Text("Type a keyword, a space, then your search. Separate several keywords with commas. Changes apply when you press Return or leave the field.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct KeywordRow: View {
    let feature: KeywordFeature
    @ObservedObject var preferences: Preferences
    @State private var text = ""
    @State private var error: String?
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(feature.displayName)
                    .frame(width: 140, alignment: .leading)
                TextField("Keywords", text: $text, prompt: Text(feature.defaultRouted.joined(separator: ", ")))
                    .labelsHidden()
                    .focused($isFocused)
                    .onSubmit(commit)
                Button("Reset", action: reset)
                    .disabled(preferences.keywordOverrides[feature.rawValue] == nil)
            }
            if let error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .onAppear(perform: load)
        .onChange(of: isFocused) { _, focused in
            if !focused { commit() }
        }
        .onChange(of: preferences.keywordOverrides) { _, _ in
            if !isFocused { load() }
        }
    }

    private func load() {
        text = preferences.keywords(for: feature).joined(separator: ", ")
        error = nil
    }

    private func commit() {
        let keywords = KeywordSettings.parse(text)
        let taken = Dictionary(uniqueKeysWithValues: KeywordFeature.allCases
            .filter { $0 != feature && $0.isAvailable }
            .map { ($0, preferences.keywords(for: $0)) })
        let webSearches = Dictionary(
            preferences.webSearchEngines
                .filter { $0.isEnabled && !$0.keyword.isEmpty }
                .map { ($0.keyword.lowercased(), $0.name) },
            uniquingKeysWith: { first, _ in first }
        )
        if let message = KeywordSettings.validate(keywords, for: feature, taken: taken, webSearches: webSearches) {
            error = message
            return
        }
        preferences.setKeywords(keywords, for: feature)
        load()
    }

    private func reset() {
        preferences.resetKeywords(for: feature)
        load()
    }
}

struct ClipboardSettingsView: View {
    @ObservedObject var preferences: Preferences
    let store: ClipboardStore
    @State private var newIgnoredApp = ""

    var body: some View {
        Form {
            Section {
                Toggle("Save clipboard history", isOn: $preferences.clipboardEnabled)
                Picker("Keep", selection: $preferences.clipboardHistoryLimit) {
                    ForEach([50, 100, 200, 500, 1000], id: \.self) { count in
                        Text("\(count) items").tag(count)
                    }
                }
            }
            Section("Ignored apps (bundle identifiers)") {
                ForEach(preferences.ignoredClipboardApps, id: \.self) { bundleID in
                    HStack {
                        Text(bundleID)
                        Spacer()
                        Button {
                            preferences.ignoredClipboardApps.removeAll { $0 == bundleID }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                    }
                }
                HStack {
                    TextField("Bundle ID", text: $newIgnoredApp, prompt: Text("com.example.app"))
                        .labelsHidden()
                    Button("Add", action: addIgnoredApp)
                        .disabled(newIgnoredApp.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            Section {
                Button("Clear History", role: .destructive) { store.clear() }
            }
        }
        .formStyle(.grouped)
    }

    private func addIgnoredApp() {
        let value = newIgnoredApp.trimmingCharacters(in: .whitespaces)
        guard !value.isEmpty, !preferences.ignoredClipboardApps.contains(value) else { return }
        preferences.ignoredClipboardApps.append(value)
        newIgnoredApp = ""
    }
}

struct PermissionsSettingsView: View {
    @State private var accessibilityGranted = Permissions.isAccessibilityTrusted
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                PermissionRow(
                    title: "Accessibility",
                    detail: "Needed to paste from clipboard history and snippets, control media keys and read selected text.",
                    granted: accessibilityGranted
                ) {
                    Permissions.openAccessibilitySettings()
                }
                PermissionRow(
                    title: "Automation",
                    detail: "macOS asks the first time you run a command that controls System Events or Finder (Shut Down, Dark Mode, Empty Trash).",
                    granted: nil,
                    action: Permissions.openAutomationSettings
                )
            }
        }
        .formStyle(.grouped)
        .onReceive(timer) { _ in
            accessibilityGranted = Permissions.isAccessibilityTrusted
        }
    }
}

struct PermissionRow: View {
    let title: String
    let detail: String
    let granted: Bool?
    let action: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if granted == true {
                Label("Granted", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Button("Open Settings", action: action)
            }
        }
    }
}
