import Combine
import SwiftUI

struct SnippetsSettingsView: View {
    @ObservedObject var store: SnippetStore
    @ObservedObject var preferences: Preferences
    @State private var accessibilityGranted = Permissions.isAccessibilityTrusted
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            expansionSection
            Section {
                if store.snippets.isEmpty {
                    Text("No snippets yet. Add one for text you type often, such as your address.")
                        .foregroundStyle(.secondary)
                }
                ForEach(store.snippets) { snippet in
                    SnippetRow(
                        snippet: binding(for: snippet),
                        issue: SnippetShortcut.issue(for: snippet, among: store.snippets, expandsWhileTyping: preferences.snippetExpansionEnabled)
                    ) { store.remove(id: snippet.id) }
                }
            } header: {
                Text("You can also open Halo, type a snippet's shortcut or “\(searchKeyword)” and its name, then press Return to paste it.")
            }
            Section {
                Button("Add Snippet", action: add)
            }
        }
        .formStyle(.grouped)
        .onReceive(timer) { _ in
            accessibilityGranted = Permissions.isAccessibilityTrusted
        }
    }

    private var expansionSection: some View {
        Section {
            Toggle("Fill in shortcuts as I type, in any app", isOn: $preferences.snippetExpansionEnabled)
            if preferences.snippetExpansionEnabled && !accessibilityGranted {
                HStack {
                    Text("Halo needs Accessibility permission for this.")
                        .foregroundStyle(.orange)
                    Spacer()
                    Button("Open Settings", action: Permissions.openAccessibilitySettings)
                }
            }
        } footer: {
            Text("Halo watches for your shortcuts and never saves what you type. It skips password fields that macOS or the app marks as secure.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var searchKeyword: String {
        preferences.keywords(for: .snippets).first ?? "snip"
    }

    private func binding(for snippet: Snippet) -> Binding<Snippet> {
        Binding(
            get: { store.snippets.first { $0.id == snippet.id } ?? snippet },
            set: { store.update($0) }
        )
    }

    private func add() {
        store.upsert(Snippet(name: "", keyword: "", content: ""))
    }
}

struct SnippetRow: View {
    @Binding var snippet: Snippet
    let issue: String?
    let onDelete: () -> Void
    @State private var isConfirmingDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                TextField("Name", text: $snippet.name, prompt: Text("Name, such as Home address"))
                    .labelsHidden()
                TextField("Shortcut", text: $snippet.keyword, prompt: Text("!ad"))
                    .labelsHidden()
                    .font(.system(.body, design: .monospaced))
                    .frame(width: 110)
                Button(action: requestDelete) {
                    Image(systemName: "minus.circle")
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Delete snippet")
            }
            TextEditor(text: $snippet.content)
                .font(.body)
                .scrollContentBackground(.hidden)
                .scrollIndicators(.never)
                .padding(4)
                .frame(height: 64)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
                .accessibilityLabel("Snippet text")
            if let issue {
                Text(issue)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 2)
        .confirmationDialog("Delete “\(snippet.displayName)”?", isPresented: $isConfirmingDelete) {
            Button("Delete", role: .destructive, action: onDelete)
        }
    }

    private func requestDelete() {
        if snippet.isUsable {
            isConfirmingDelete = true
        } else {
            onDelete()
        }
    }
}
