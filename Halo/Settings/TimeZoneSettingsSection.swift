import SwiftUI

struct TimeZoneSettingsSection: View {
    @ObservedObject var preferences: Preferences

    private static let identifiers = TimeZone.knownTimeZoneIdentifiers.sorted()

    private var identifiers: [String] {
        let selected = preferences.baseTimeZoneID
        guard !selected.isEmpty, !Self.identifiers.contains(selected) else { return Self.identifiers }
        return [selected] + Self.identifiers
    }

    var body: some View {
        Section {
            Picker("Base time zone", selection: $preferences.baseTimeZoneID) {
                Text("System (\(TimeZone.current.identifier))").tag("")
                Divider()
                ForEach(identifiers, id: \.self) { identifier in
                    Text(Self.label(for: identifier)).tag(identifier)
                }
            }
        } header: {
            Text("Time Zones")
        } footer: {
            Text("Typing a time with a zone, like “5pm utc”, converts it to your base time zone. Add “to est” to convert somewhere else.")
                .foregroundStyle(.secondary)
        }
    }

    private static func label(for identifier: String) -> String {
        guard let zone = TimeZone(identifier: identifier) else { return identifier }
        let name = identifier.replacingOccurrences(of: "_", with: " ")
        return "\(name) (\(TimeZoneResolver.offsetLabel(zone.secondsFromGMT())))"
    }
}
