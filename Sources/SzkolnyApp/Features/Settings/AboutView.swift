// szkolny-ios/Sources/SzkolnyApp/Features/Settings/AboutView.swift

import SwiftUI
import SzkolnyCore

public struct AboutView: View {
    @Environment(AppState.self) private var appState

    public init() {}

    public var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    Image(systemName: "graduationcap.circle.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(AppTheme.accentColor(for: appState.settings.colorTheme))

                    Text("Szkolny.eu")
                        .font(.title2)
                        .fontWeight(.bold)

                    Text("Wersja \(appVersion) (\(buildNumber))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text("Nieoficjalny klient dziennika elektronicznego Librus Synergia dla systemu iOS.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }

            Section("Licencja i pochodzenie") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("GNU General Public License v3.0 (GPL-3.0)")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Text("Aplikacja inspirowana i oparta na otwartoźródłowym projekcie szkolny-eu/szkolny-android.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)

                if let url = URL(string: "https://github.com/szkolny-eu/szkolny-android") {
                    Link(destination: url) {
                        Label("szkolny-eu/szkolny-android (GitHub)", systemImage: "link")
                    }
                }
            }

            Section("Stos technologiczny") {
                techRow(title: "Interfejs użytkownika", value: "Swift 5.9, SwiftUI (iOS 17+)")
                techRow(title: "Wykresy", value: "Swift Charts")
                techRow(title: "Baza danych", value: "GRDB.swift (SQLite)")
                techRow(title: "Parser HTML", value: "SwiftSoup")
                techRow(title: "Bezpieczeństwo", value: "Keychain Services")
                techRow(title: "Synchronizacja w tle", value: "BackgroundTasks & UserNotifications")
            }
        }
        .navigationTitle("O aplikacji")
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    private func techRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
            Spacer()
            Text(value)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}
