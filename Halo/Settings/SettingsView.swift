import SwiftUI

struct SettingsView: View {
    let environment: AppEnvironment

    var body: some View {
        TabView {
            GeneralSettingsView(preferences: environment.preferences)
                .tabItem { Label("General", systemImage: "gearshape") }
            WebSearchSettingsView(preferences: environment.preferences)
                .tabItem { Label("Web Search", systemImage: "globe") }
            ClipboardSettingsView(preferences: environment.preferences, store: environment.clipboardStore)
                .tabItem { Label("Clipboard", systemImage: "doc.on.clipboard") }
            PermissionsSettingsView()
                .tabItem { Label("Permissions", systemImage: "lock.shield") }
        }
        .frame(width: 600, height: 460)
        .onAppear { NSApp.activate() }
    }
}

struct GeneralSettingsView: View {
    @ObservedObject var preferences: Preferences
    @State private var launchAtLogin = LaunchAtLogin.isEnabled

    var body: some View {
        Form {
            Section {
                HotkeyPicker(title: "Open Halo", selection: $preferences.launcherHotkey, presets: Hotkey.launcherPresets)
                HotkeyPicker(title: "Clipboard History", selection: $preferences.clipboardHotkey, presets: Hotkey.clipboardPresets)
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
        }
        .formStyle(.grouped)
    }
}

struct HotkeyPicker: View {
    let title: String
    @Binding var selection: Hotkey
    let presets: [Hotkey]

    var body: some View {
        Picker(title, selection: $selection) {
            ForEach(options) { hotkey in
                Text(hotkey.displayString).tag(hotkey)
            }
        }
    }

    private var options: [Hotkey] {
        presets.contains(selection) ? presets : [selection] + presets
    }
}

struct WebSearchSettingsView: View {
    @ObservedObject var preferences: Preferences

    var body: some View {
        Form {
            Section {
                ForEach($preferences.webSearchEngines) { $engine in
                    WebSearchEngineRow(engine: $engine) { remove(engine.id) }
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
        }
        .padding(.vertical, 2)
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
                    detail: "Needed to paste from clipboard history, control media keys and read selected text.",
                    granted: accessibilityGranted
                ) {
                    Permissions.requestAccessibility()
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
