// szkolny-ios/Sources/SzkolnyApp/Features/Friends/FriendsView.swift

import SwiftUI
import SzkolnyCore

public struct FriendsView: View {
    @Environment(AppState.self) private var appState

    @State private var friends: [FriendRecord] = []
    @State private var showShareMySheet = false
    @State private var showImportCodeSheet = false
    @State private var showManualAddSheet = false

    public init() {}

    public var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let todayWeekday = SchoolDate.today().weekdayIndex

            List {
                Section {
                    Button {
                        showShareMySheet = true
                    } label: {
                        HStack(spacing: 12) {
                            IconBadgeView(systemImage: "qrcode", color: .purple, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Udostępnij swój plan znajomym")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text("Wygeneruj kod QR lub tekstowy (bez danych logowania)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)

                    Button {
                        showImportCodeSheet = true
                    } label: {
                        HStack(spacing: 12) {
                            IconBadgeView(systemImage: "square.and.arrow.down", color: .blue, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Dodaj znajomego z kodu")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text("Wklej kod SZKOLNY1:... od kolegi lub koleżanki")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }

                if friends.isEmpty {
                    Section {
                        EmptyStateView(
                            systemImage: "person.2.wave.2",
                            title: "Brak zapisanych znajomych",
                            subtitle: "Wymieńcie się kodem planu, aby widzieć aktualną lekcję znajomych i wspólne okienka."
                        )
                        .padding(.vertical, 24)
                    }
                } else {
                    Section("Znajomi (\(friends.count))") {
                        ForEach(friends) { friend in
                            NavigationLink {
                                FriendDetailView(friendId: friend.id, initialFriend: friend)
                            } label: {
                                friendRow(friend, weekday: todayWeekday, now: context.date)
                            }
                        }
                        .onDelete(perform: deleteFriends)
                    }
                }
            }
            .listStyle(.insetGrouped)
        }
        .background(AppTheme.pageBackground)
        .navigationTitle("Znajomi")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showImportCodeSheet = true
                    } label: {
                        Label("Wklej kod planu znajomego", systemImage: "doc.on.clipboard")
                    }

                    Button {
                        showManualAddSheet = true
                    } label: {
                        Label("Dodaj znajomego ręcznie", systemImage: "person.badge.plus")
                    }

                    Button {
                        showShareMySheet = true
                    } label: {
                        Label("Udostępnij mój plan", systemImage: "qrcode")
                    }
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Dodaj lub udostępnij")
            }
        }
        .sheet(isPresented: $showShareMySheet) {
            ShareMyTimetableSheet()
        }
        .sheet(isPresented: $showImportCodeSheet) {
            ImportFriendCodeSheet()
        }
        .sheet(isPresented: $showManualAddSheet) {
            FriendEditorSheet()
        }
        .onAppear {
            reloadFriends()
        }
        .onChange(of: appState.dataVersion) { _, _ in
            reloadFriends()
        }
        .onChange(of: appState.activeProfile?.id) { _, _ in
            reloadFriends()
        }
    }

    private func friendRow(_ friend: FriendRecord, weekday: Int, now: Date) -> some View {
        let slots = friend.timetable
        let status = FriendTimetableHelper.liveStatus(
            for: slots,
            weekday: weekday,
            bellSyncOffsetSeconds: appState.settings.bellSyncOffsetSeconds,
            now: now
        )

        return HStack(spacing: 12) {
            ProfileAvatarView(name: friend.name, size: 42)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(friend.displayName)
                        .font(.headline)
                        .lineLimit(1)

                    if let cls = friend.className, !cls.isEmpty {
                        Text(cls)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.14), in: Capsule())
                            .foregroundStyle(Color.accentColor)
                    }
                }

                statusLine(status)
            }
        }
        .padding(.vertical, 3)
    }

    @ViewBuilder
    private func statusLine(_ status: FriendLiveStatus) -> some View {
        switch status {
        case .inLesson(let slot, let remaining, _):
            HStack(spacing: 5) {
                Circle().fill(Color.green).frame(width: 7, height: 7)
                Text("Teraz: \(slot.subject) • \(TimetableManager.formatCountdown(remaining))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        case .onBreak(let nextSlot, let remaining):
            HStack(spacing: 5) {
                Circle().fill(Color.orange).frame(width: 7, height: 7)
                Text("Przerwa • za \(TimetableManager.formatCountdown(remaining)) \(nextSlot.subject)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        case .afterLessons:
            Label("Po lekcjach", systemImage: "checkmark.circle")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .noSchedule:
            Label("Brak wgranego planu na dziś", systemImage: "calendar")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    private func reloadFriends() {
        guard let profileId = appState.activeProfile?.id else {
            friends = []
            return
        }
        friends = (try? appState.userContentRepo.friends(profileId: profileId)) ?? []
    }

    private func deleteFriends(at offsets: IndexSet) {
        for idx in offsets {
            try? appState.userContentRepo.deleteFriend(id: friends[idx].id)
        }
        reloadFriends()
        appState.notifyDataChanged()
    }
}
