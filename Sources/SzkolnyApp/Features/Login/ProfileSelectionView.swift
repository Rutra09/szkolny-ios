// szkolny-ios/Sources/SzkolnyApp/Features/Login/ProfileSelectionView.swift

import SwiftUI
import SzkolnyCore

public struct ProfileSelectionView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    public let loginStore: LoginStoreRecord
    public let profiles: [ProfileRecord]
    public let isModal: Bool
    public let onFinished: () -> Void

    @State private var selectedIds: Set<Int>
    @State private var errorMessage: String?
    @State private var isSaving = false

    public init(
        loginStore: LoginStoreRecord,
        profiles: [ProfileRecord],
        isModal: Bool = false,
        onFinished: @escaping () -> Void = {}
    ) {
        self.loginStore = loginStore
        self.profiles = profiles
        self.isModal = isModal
        self.onFinished = onFinished
        self._selectedIds = State(initialValue: Set(profiles.map(\.id)))
    }

    public var body: some View {
        List {
            Section {
                ForEach(profiles) { profile in
                    Button {
                        toggleSelection(for: profile.id)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: selectedIds.contains(profile.id) ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(selectedIds.contains(profile.id) ? Color.accentColor : Color.secondary)

                            ProfileAvatarView(name: profile.studentNameLong, size: 40)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(profile.studentNameLong)
                                    .font(.headline)
                                    .foregroundStyle(.primary)

                                HStack(spacing: 6) {
                                    if let cls = profile.studentClassName, !cls.isEmpty {
                                        Text("Klasa \(cls)")
                                    } else if let sub = profile.subname, !sub.isEmpty {
                                        Text(sub)
                                    }
                                    Text("•")
                                    Text(profile.isParent ? "Rodzic" : "Uczeń")
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("Znalezione profile (\(profiles.count))")
            } footer: {
                Text("Wybierz profile uczniów, które mają zostać dodane do aplikacji Szkolny.eu.")
            }

            if let errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .font(.subheadline)
                }
            }
        }
        .navigationTitle("Wybierz profile")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                Button {
                    saveSelectedProfiles()
                } label: {
                    HStack {
                        if isSaving {
                            ProgressView()
                                .tint(.white)
                        }
                        Text(selectedIds.count == 1 ? "Dodaj profil i zsynchronizuj" : "Dodaj profile (\(selectedIds.count)) i zsynchronizuj")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedIds.isEmpty || isSaving)
            }
            .padding()
            .background(.ultraThinMaterial)
        }
    }

    private func toggleSelection(for id: Int) {
        if selectedIds.contains(id) {
            selectedIds.remove(id)
        } else {
            selectedIds.insert(id)
        }
    }

    private func saveSelectedProfiles() {
        let chosen = profiles.filter { selectedIds.contains($0.id) }
        guard !chosen.isEmpty else { return }

        isSaving = true
        errorMessage = nil

        do {
            try appState.profileRepo.save(loginStore: loginStore, profiles: chosen)
            appState.reloadProfiles()
            if let first = chosen.first {
                appState.selectProfile(first)
            }
            onFinished()
            if isModal {
                appState.showLoginSheet = false
                dismiss()
            }
            Task {
                await appState.syncActiveProfile()
            }
        } catch {
            errorMessage = "Nie udało się zapisać profili: \(error.localizedDescription)"
            isSaving = false
        }
    }
}
