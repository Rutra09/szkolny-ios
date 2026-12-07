// szkolny-ios/Sources/SzkolnyApp/Features/Settings/ProfileManagerView.swift

import SwiftUI
import SzkolnyCore

public struct ProfileManagerView: View {
    @Environment(AppState.self) private var appState

    @State private var profileToDelete: ProfileRecord?

    public init() {}

    public var body: some View {
        List {
            if appState.profiles.isEmpty {
                Section {
                    EmptyStateView(
                        systemImage: "person.crop.circle.badge.questionmark",
                        title: "Brak profili",
                        subtitle: "Dodaj swoje pierwsze konto Librus Synergia."
                    )
                }
            } else {
                Section("Zapisane profile") {
                    ForEach(appState.profiles) { profile in
                        profileRow(profile)
                    }
                }
            }

            Section {
                Button {
                    appState.showLoginSheet = true
                } label: {
                    Label("Dodaj profil Librus", systemImage: "plus.circle.fill")
                }
            }
        }
        .navigationTitle("Profile")
        .confirmationDialog(
            "Usunąć profil?",
            isPresented: Binding(
                get: { profileToDelete != nil },
                set: { if !$0 { profileToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let target = profileToDelete {
                Button("Usuń profil „\(target.name)”", role: .destructive) {
                    deleteProfile(target)
                }
            }
            Button("Anuluj", role: .cancel) {
                profileToDelete = nil
            }
        } message: {
            Text("Wszystkie lokalne dane tego profilu (oceny, plan, wiadomości, notatki) zostaną usunięte z urządzenia.")
        }
        .onAppear {
            appState.reloadProfiles()
        }
    }

    private func profileRow(_ profile: ProfileRecord) -> some View {
        let isActive = appState.activeProfile?.id == profile.id
        let accent = AppTheme.accentColor(for: appState.settings.colorTheme)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button {
                    appState.selectProfile(profile)
                } label: {
                    HStack(spacing: 12) {
                        ProfileAvatarView(name: profile.studentNameLong, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(profile.name)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                if profile.archived {
                                    Text("Archiwum")
                                        .font(.caption2)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.secondary.opacity(0.18), in: Capsule())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Text(subtitleText(for: profile))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer()
                        if isActive {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(accent)
                        }
                    }
                }
                .buttonStyle(.plain)

                Button(role: .destructive) {
                    profileToDelete = profile
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Usuń profil \(profile.name)")
            }

            Toggle("Synchronizacja automatyczna", isOn: Binding(
                get: { profile.syncEnabled },
                set: { newValue in
                    var updated = profile
                    updated.syncEnabled = newValue
                    saveUpdatedProfile(updated)
                }
            ))
            .font(.subheadline)

            Toggle("Archiwalny", isOn: Binding(
                get: { profile.archived },
                set: { newValue in
                    var updated = profile
                    updated.archived = newValue
                    saveUpdatedProfile(updated)
                }
            ))
            .font(.subheadline)
        }
        .padding(.vertical, 4)
    }

    private func subtitleText(for profile: ProfileRecord) -> String {
        var parts: [String] = []
        if let sub = profile.subname, !sub.isEmpty {
            parts.append(sub)
        } else if let cls = profile.studentClassName, !cls.isEmpty {
            parts.append("Klasa \(cls)")
        }
        if profile.isParent {
            parts.append("Konto rodzica: \(profile.accountOwnerName)")
        }
        return parts.isEmpty ? profile.studentNameLong : parts.joined(separator: " • ")
    }

    private func saveUpdatedProfile(_ updated: ProfileRecord) {
        try? appState.profileRepo.save(profile: updated)
        appState.reloadProfiles()
        if appState.activeProfile?.id == updated.id {
            appState.selectProfile(updated)
        }
    }

    private func deleteProfile(_ profile: ProfileRecord) {
        let loginStoreId = profile.loginStoreId
        try? appState.profileRepo.deleteProfile(id: profile.id)
        appState.secrets.removeAllWithPrefix("profile_\(profile.id)_")
        appState.secrets.removeAllWithPrefix("profile-\(profile.id)-")
        appState.reloadProfiles()

        let remainingSameStore = appState.profiles.contains { $0.loginStoreId == loginStoreId }
        if !remainingSameStore {
            appState.secrets.removeAllWithPrefix("login_\(loginStoreId)_")
            appState.secrets.removeAllWithPrefix("loginStore_\(loginStoreId)_")
            appState.secrets.removeAllWithPrefix("login-\(loginStoreId)-")
        }
        profileToDelete = nil
    }
}
