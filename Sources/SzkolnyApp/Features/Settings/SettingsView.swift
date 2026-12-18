// szkolny-ios/Sources/SzkolnyApp/Features/Settings/SettingsView.swift

import SwiftUI
import SzkolnyCore

public struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    @State private var isMarkingRead: Bool = false
    @State private var isSyncingAll: Bool = false

    public init() {}

    public var body: some View {
        @Bindable var settings = appState.settings
        let palette = AppTheme.palette(for: settings.colorTheme, colorScheme: colorScheme)

        Form {
            Section("Profile") {
                NavigationLink {
                    ProfileManagerView()
                } label: {
                    HStack {
                        Label("Zarządzaj profilami", systemImage: "person.crop.circle")
                        Spacer()
                        if let active = appState.activeProfile {
                            Text(active.name)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }

                Button {
                    Task {
                        isMarkingRead = true
                        await appState.markEverythingAsRead()
                        isMarkingRead = false
                    }
                } label: {
                    HStack {
                        Label("Oznacz wszystko jako przeczytane", systemImage: "eye")
                        Spacer()
                        let unseenTotal = appState.unseenCounts.values.reduce(0, +)
                        if isMarkingRead {
                            ProgressView()
                        } else if unseenTotal > 0 {
                            Text("\(unseenTotal)")
                                .font(.caption2.bold().monospacedDigit())
                                .foregroundStyle(palette.onError)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(palette.error, in: Capsule())
                        }
                    }
                }
                .disabled(isMarkingRead || appState.activeProfile == nil)

                Button {
                    Task {
                        isSyncingAll = true
                        await appState.syncAllProfiles()
                        isSyncingAll = false
                    }
                } label: {
                    HStack {
                        Label("Synchronizuj wszystko", systemImage: "arrow.triangle.2.circlepath")
                        Spacer()
                        if isSyncingAll {
                            ProgressView()
                        }
                    }
                }
                .disabled(isSyncingAll || appState.profiles.isEmpty)
            }

            Section("Wygląd i motywy Szkolny.eu") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(AppColorTheme.allCases, id: \.self) { theme in
                            let themePal = AppTheme.palette(for: theme, colorScheme: colorScheme)
                            let isSelected = settings.colorTheme == theme
                            Button {
                                settings.colorTheme = theme
                            } label: {
                                VStack(spacing: 6) {
                                    ZStack {
                                        Circle()
                                            .fill(themePal.primaryContainer)
                                            .frame(width: 40, height: 40)
                                            .overlay(
                                                Circle()
                                                    .stroke(isSelected ? themePal.primary : Color.clear, lineWidth: 3)
                                                    .padding(-3)
                                            )
                                        if isSelected {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(themePal.onPrimaryContainer)
                                        }
                                    }
                                    Text(shortThemeName(theme))
                                        .font(.caption2.weight(isSelected ? .semibold : .regular))
                                        .foregroundStyle(isSelected ? palette.primary : palette.onSurfaceVariant)
                                }
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Picker("Tryb wyglądu", selection: appearanceBinding(settings: settings)) {
                    Text("Systemowy").tag(0)
                    Text("Jasny").tag(1)
                    Text("Ciemny").tag(2)
                }
            }

            Section("Oceny") {
                Picker("Rodzaj średniej", selection: $settings.averageMode) {
                    Text("Ważona").tag(AverageMode.weighted)
                    Text("Arytmetyczna").tag(AverageMode.arithmetic)
                }

                Picker("Średnia roczna", selection: $settings.yearAverageMode) {
                    ForEach(YearAverageMode.allCases, id: \.self) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }

                Picker("Sortowanie przedmiotów", selection: $settings.gradesOrderMode) {
                    ForEach(GradesOrderMode.allCases, id: \.self) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }

                Picker("Kolory ocen", selection: $settings.gradeColorMode) {
                    ForEach(GradeColorMode.allCases, id: \.self) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }

                Stepper(value: $settings.plusValue, in: 0.0...1.0, step: 0.05) {
                    HStack {
                        Text("Wartość plusa (+)")
                        Spacer()
                        Text(String(format: "+%.2f", settings.plusValue))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }

                Stepper(value: $settings.minusValue, in: 0.0...1.0, step: 0.05) {
                    HStack {
                        Text("Wartość minusa (-)")
                        Spacer()
                        Text(String(format: "-%.2f", settings.minusValue))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }

                Toggle("Ukryj poprawione oceny", isOn: $settings.hideImprovedGrades)
            }

            Section("Plan lekcji") {
                NavigationLink {
                    BellSyncView()
                } label: {
                    HStack {
                        Label("Synchronizacja dzwonków", systemImage: "bell.and.waves.left.and.right")
                        Spacer()
                        Text("\(settings.bellSyncOffsetSeconds >= 0 ? "+" : "")\(settings.bellSyncOffsetSeconds) s")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            }

            Section("Frekwencja") {
                Toggle("Używaj kolorów z dziennika", isOn: $settings.useRegisterAttendanceColors)
            }

            Section("Synchronizacja i powiadomienia") {
                Toggle("Powiadomienia", isOn: $settings.notificationsEnabled)

                Picker("Interwał synchronizacji", selection: $settings.syncIntervalMinutes) {
                    Text("Co 15 minut").tag(15)
                    Text("Co 30 minut").tag(30)
                    Text("Co godzinę").tag(60)
                    Text("Co 2 godziny").tag(120)
                    Text("Co 4 godziny").tag(240)
                }
            }

            Section("O aplikacji") {
                NavigationLink {
                    LogsView()
                } label: {
                    Label("Logi diagnostyczne", systemImage: "doc.text.magnifyingglass")
                }

                NavigationLink {
                    AboutView()
                } label: {
                    Label("Informacje o aplikacji", systemImage: "info.circle")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background)
        .navigationTitle("Ustawienia")
    }

    private func shortThemeName(_ theme: AppColorTheme) -> String {
        switch theme {
        case .blue: return "Niebieski"
        case .teal: return "Morski"
        case .green: return "Zielony"
        case .purple: return "Fioletowy"
        case .red: return "Czerwony"
        case .orange: return "Pomarańcz."
        }
    }

    private func appearanceBinding(settings: SettingsStore) -> Binding<Int> {
        Binding<Int>(
            get: {
                switch settings.useDarkAppearance {
                case .none: return 0
                case .some(false): return 1
                case .some(true): return 2
                }
            },
            set: { newValue in
                switch newValue {
                case 1: settings.useDarkAppearance = false
                case 2: settings.useDarkAppearance = true
                default: settings.useDarkAppearance = nil
                }
            }
        )
    }
}
