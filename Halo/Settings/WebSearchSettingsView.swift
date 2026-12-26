import SwiftUI

struct WebSearchSettingsView: View {
    @ObservedObject var preferences: Preferences
    @ObservedObject var siteIcons: SiteIconStore
    let isBuiltInKeyword: (String) -> Bool
    @State private var draft: WebSearchDraft?
    @State private var isConfirmingRestore = false

    var body: some View {
        Form {
            Section {
                HStack {
                    Text("Type a keyword, a space, then your search.")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Add Search…") { draft = WebSearchDraft() }
                }
            }
            Section {
                ForEach($preferences.webSearchEngines) { $engine in
                    WebSearchEngineRow(
                        engine: $engine,
                        iconURL: siteIcons.iconURL(for: engine),
                        warning: warning(for: engine),
                        onEdit: { draft = WebSearchDraft(editing: engine) },
                        onDelete: { remove(engine.id) }
                    )
                }
            }
            Section {
                HStack {
                    Spacer()
                    Button("Restore Defaults…") { isConfirmingRestore = true }
                }
            }
        }
        .formStyle(.grouped)
        .sheet(item: $draft) { draft in
            WebSearchEditorSheet(
                draft: draft,
                engines: enabledEngines,
                isBuiltInKeyword: isBuiltInKeyword,
                onSave: save
            )
        }
        .confirmationDialog("Restore the default web searches?", isPresented: $isConfirmingRestore) {
            Button("Restore Defaults", role: .destructive) { preferences.webSearchEngines = WebSearchEngine.defaults }
        } message: {
            Text("Searches you added or changed will be removed.")
        }
    }

    private var enabledEngines: [WebSearchEngine] {
        preferences.webSearchEngines.filter(\.isEnabled)
    }

    private func warning(for engine: WebSearchEngine) -> String? {
        guard engine.isEnabled else { return nil }
        return WebSearchDraft(editing: engine).keywordIssue(
            others: enabledEngines,
            isBuiltIn: isBuiltInKeyword
        )
    }

    private func save(_ engine: WebSearchEngine) {
        if let index = preferences.webSearchEngines.firstIndex(where: { $0.id == engine.id }) {
            preferences.webSearchEngines[index] = engine
        } else {
            preferences.webSearchEngines.append(engine)
        }
    }

    private func remove(_ id: UUID) {
        preferences.webSearchEngines.removeAll { $0.id == id }
    }
}

struct WebSearchEngineRow: View {
    @Binding var engine: WebSearchEngine
    let iconURL: URL?
    let warning: String?
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Toggle("Enable \(engine.name)", isOn: $engine.isEnabled)
                    .toggleStyle(.checkbox)
                    .labelsHidden()
                icon
                Text(engine.name)
                    .lineLimit(1)
                if engine.isFallback {
                    Text("Fallback")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(engine.keyword)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.secondary)
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                }
                .buttonStyle(.borderless)
                .help("Edit \(engine.name)")
                .accessibilityLabel("Edit \(engine.name)")
                Button(action: onDelete) {
                    Image(systemName: "minus.circle")
                }
                .buttonStyle(.borderless)
                .help("Remove \(engine.name)")
                .accessibilityLabel("Remove \(engine.name)")
            }
            if let warning {
                Text(warning)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    @ViewBuilder private var icon: some View {
        if let iconURL {
            Image(nsImage: IconCache.shared.thumbnail(for: iconURL))
                .resizable()
                .frame(width: 16, height: 16)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        } else {
            Image(systemName: "globe")
                .foregroundStyle(.secondary)
                .frame(width: 16, height: 16)
        }
    }
}

struct WebSearchEditorSheet: View {
    @State var draft: WebSearchDraft
    let engines: [WebSearchEngine]
    let isBuiltInKeyword: (String) -> Bool
    let onSave: (WebSearchEngine) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    TextField("Address", text: $draft.address, prompt: Text("https://example.com/search?q=anything"))
                    TextField("Keyword", text: $draft.keyword, prompt: Text("y"))
                    TextField("Name", text: $draft.name, prompt: Text(namePrompt))
                    Toggle("Also show as a fallback for any search", isOn: $draft.isFallback)
                } header: {
                    Text(draft.isNew ? "Add Search" : "Edit Search")
                } footer: {
                    footer
                }
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(draft.isNew ? "Add" : "Save", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(engine == nil)
            }
            .padding([.horizontal, .bottom], 20)
        }
        .frame(width: 480, height: 320)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let issue = draft.addressIssue {
                Text(issue)
                    .foregroundStyle(draft.address.isEmpty ? Color.secondary : Color.red)
            } else if let template = draft.template, template != draft.address {
                Text("Halo will search \(template)")
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
            }
            if let keywordIssue, draft.template != nil || !draft.keyword.isEmpty {
                Text(keywordIssue)
                    .foregroundStyle(draft.keyword.isEmpty ? Color.secondary : Color.red)
            }
            if let nameIssue = draft.nameIssue {
                Text(nameIssue)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var namePrompt: String {
        draft.suggestedName.isEmpty ? "Name" : draft.suggestedName
    }

    private var keywordIssue: String? {
        draft.keywordIssue(others: engines, isBuiltIn: isBuiltInKeyword)
    }

    private var engine: WebSearchEngine? {
        draft.makeEngine(others: engines, isBuiltIn: isBuiltInKeyword)
    }

    private func save() {
        guard let engine else { return }
        onSave(engine)
        dismiss()
    }
}
