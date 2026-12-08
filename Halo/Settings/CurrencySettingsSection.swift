import SwiftUI

struct CurrencySettingsSection: View {
    @ObservedObject var preferences: Preferences

    var body: some View {
        Section {
            Picker("Base currency", selection: $preferences.baseCurrency) {
                Text("Automatic (\(CurrencyCatalog.resolveBase(preference: "")))").tag("")
                Divider()
                ForEach(options, id: \.self) { code in
                    Text(CurrencyCatalog.displayName(for: code)).tag(code)
                }
            }
        } header: {
            Text("Currency")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Type 12 usd to convert into your base currency, or 12 usd to eur for any other. Rates refresh at most every 12 hours and work offline from the last download.")
                Link("Rates by ExchangeRate-API", destination: URL(string: "https://www.exchangerate-api.com")!)
            }
            .foregroundStyle(.secondary)
        }
    }

    private var options: [String] {
        let common = CurrencyCatalog.common.sorted()
        let current = preferences.baseCurrency
        return current.isEmpty || common.contains(current) ? common : [current] + common
    }
}
