// szkolny-ios/Sources/SzkolnyApp/Features/Settings/LogsView.swift

import SwiftUI
import SzkolnyCore
#if canImport(UIKit)
import UIKit
#endif

public struct LogsView: View {
    private enum LogFilter: String, CaseIterable, Identifiable {
        case all = "Wszystkie"
        case problems = "Błędy"
        case network = "HTTP"

        var id: String { rawValue }
    }

    @Environment(AppState.self) private var appState
    @State private var entries: [DiagnosticLogEntry] = []
    @State private var filter: LogFilter = .all
    @State private var copiedBanner: Bool = false

    private static let rowTimeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "HH:mm:ss.SSS"
        return df
    }()

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Picker("Filtr", selection: $filter) {
                    ForEach(LogFilter.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .pickerStyle(.segmented)

                HStack(spacing: 8) {
                    Image(systemName: "lock.shield")
                        .foregroundStyle(.secondary)
                    Text("Tokeny, hasła, sesje i e-maile są automatycznie ukrywane.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }

                HStack(spacing: 10) {
                    Button {
                        copyLogs()
                    } label: {
                        Label(
                            copiedBanner ? "Skopiowano!" : "Kopiuj logi",
                            systemImage: copiedBanner ? "checkmark.circle.fill" : "doc.on.doc"
                        )
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(copiedBanner ? .green : .teal)

                    ShareLink(
                        item: exportText(),
                        subject: Text("Logi diagnostyczne Szkolny.eu iOS"),
                        message: Text("Zanonimizowane logi HTTP i synchronizacji z aplikacji Szkolny.eu")
                    ) {
                        Label("Udostępnij", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding()
            .background(Color(.secondarySystemGroupedBackground))

            Divider()

            if filteredEntries.isEmpty {
                ContentUnavailableView(
                    "Brak wpisów w logach",
                    systemImage: "doc.text.magnifyingglass",
                    description: Text("Uruchom synchronizację lub logowanie, aby zobaczyć szczegółowe komunikaty HTTP i diagnostykę.")
                )
            } else {
                List(filteredEntries.reversed()) { entry in
                    logRow(entry)
                        .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Logi diagnostyczne")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    reloadLogs()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .accessibilityLabel("Odśwież logi")

                Button(role: .destructive) {
                    DiagnosticLogStore.shared.clear()
                    reloadLogs()
                } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel("Wyczyść logi")
            }
        }
        .onAppear {
            reloadLogs()
        }
    }

    private var filteredEntries: [DiagnosticLogEntry] {
        switch filter {
        case .all:
            return entries
        case .problems:
            return entries.filter { $0.level == .error || $0.level == .warning }
        case .network:
            return entries.filter { $0.level == .network || $0.level == .warning || $0.level == .error }
        }
    }

    @ViewBuilder
    private func logRow(_ entry: DiagnosticLogEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(entry.level.rawValue)
                    .font(.caption2.monospaced().weight(.bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(levelColor(entry.level).opacity(0.16), in: Capsule())
                    .foregroundStyle(levelColor(entry.level))

                Text("[\(entry.tag)]")
                    .font(.caption.monospaced().weight(.semibold))
                    .foregroundStyle(.primary)

                Spacer()

                Text(Self.rowTimeFormatter.string(from: entry.timestamp))
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }

            Text(entry.message)
                .font(.caption.monospaced())
                .foregroundStyle(.primary)
                .textSelection(.enabled)
        }
        .padding(.vertical, 2)
    }

    private func levelColor(_ level: DiagnosticLogLevel) -> Color {
        switch level {
        case .error: return .red
        case .warning: return .orange
        case .network: return .blue
        case .info: return .teal
        }
    }

    private func reloadLogs() {
        entries = DiagnosticLogStore.shared.entries()
    }

    private func diagnosticHeader() -> String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        let osVersion = ProcessInfo.processInfo.operatingSystemVersionString
        let loginMode: String
        if let profile = appState.activeProfile,
           let store = try? appState.profileRepo.loginStore(id: profile.loginStoreId) {
            loginMode = "\(store.mode.displayName) (\(store.mode.rawValue))"
        } else {
            loginMode = "none"
        }
        return """
        App: Szkolny.eu iOS v\(version) (\(build))
        iOS: \(osVersion)
        ActiveProfileId: \(appState.activeProfile?.id.description ?? "none")
        LoginMode: \(loginMode)
        """
    }

    private func exportText() -> String {
        let levelFilter: Set<DiagnosticLogLevel>?
        switch filter {
        case .all:
            levelFilter = nil
        case .problems:
            levelFilter = [.warning, .error]
        case .network:
            levelFilter = [.network, .warning, .error]
        }
        return DiagnosticLogStore.shared.exportText(
            header: diagnosticHeader(),
            levelFilter: levelFilter
        )
    }

    private func copyLogs() {
        #if canImport(UIKit)
        UIPasteboard.general.string = exportText()
        #endif
        copiedBanner = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            copiedBanner = false
        }
    }
}
