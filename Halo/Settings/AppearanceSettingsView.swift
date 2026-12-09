import SwiftUI

struct AppearanceSettingsView: View {
    @ObservedObject var preferences: Preferences
    let weatherService: WeatherService

    @State private var cityQuery = ""
    @State private var isLookingUp = false
    @State private var lookupError: String?

    var body: some View {
        Form {
            Section {
                Picker("Theme", selection: $preferences.panelTheme) {
                    ForEach(PanelTheme.allCases) { theme in
                        Text(theme.displayName).tag(theme)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Theme")
            } footer: {
                Text(preferences.panelTheme.summary + " Follows your Mac's light or dark mode.")
                    .foregroundStyle(.secondary)
            }

            Section {
                Picker("Placeholder", selection: $preferences.placeholderStyle) {
                    ForEach(PlaceholderStyle.allCases) { style in
                        Text(style.displayName).tag(style)
                    }
                }
                if preferences.placeholderStyle == .living {
                    ForEach(PlaceholderCategory.allCases) { category in
                        Toggle(category.displayName, isOn: categoryBinding(for: category))
                    }
                }
            } header: {
                Text("Search Bar")
            } footer: {
                Text("Shows a short rotating line (12 words max) when the bar is empty. Clears immediately as soon as you type.")
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack(spacing: 8) {
                    TextField("City or postal code", text: $cityQuery, prompt: Text("e.g. London or 10001"))
                        .labelsHidden()
                        .onSubmit(setLocation)
                    if isLookingUp {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Button("Set", action: setLocation)
                            .disabled(cityQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    if preferences.weatherLocation != nil {
                        Button("Clear", action: clearLocation)
                    }
                }
                if let location = preferences.weatherLocation {
                    Label(location.displayName, systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let lookupError {
                    Text(lookupError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                Picker("Units", selection: $preferences.weatherUnit) {
                    ForEach(TemperatureUnit.allCases) { unit in
                        Text(unit.symbol).tag(unit)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Morning Weather")
            } footer: {
                Text("Optional. Checked in the background at most once every 3 hours, mornings only (5 am–12 pm). No location permissions needed. Weather by Open-Meteo; postal lookup via OpenStreetMap.")
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle("Animate opening and closing", isOn: $preferences.panelAnimationsEnabled)
            } header: {
                Text("Motion")
            } footer: {
                Text("Subtle fade and lift on open; closes instantly when running a result. Respects macOS Reduce Motion.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            if cityQuery.isEmpty, let location = preferences.weatherLocation {
                cityQuery = location.query
            }
        }
    }

    private func categoryBinding(for category: PlaceholderCategory) -> Binding<Bool> {
        Binding(
            get: { preferences.placeholderCategories.contains(category) },
            set: { enabled in
                var current = Set(preferences.placeholderCategories)
                if enabled {
                    current.insert(category)
                } else {
                    current.remove(category)
                }
                preferences.placeholderCategories = PlaceholderCategory.allCases.filter { current.contains($0) }
            }
        )
    }

    private func setLocation() {
        let query = cityQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, !isLookingUp else { return }
        isLookingUp = true
        lookupError = nil
        weatherService.lookupLocation(query: query) { result in
            isLookingUp = false
            switch result {
            case .success(let location):
                preferences.weatherLocation = location
                cityQuery = location.query
                lookupError = nil
            case .failure(let error):
                lookupError = error.localizedDescription
            }
        }
    }

    private func clearLocation() {
        preferences.weatherLocation = nil
        cityQuery = ""
        lookupError = nil
    }
}
