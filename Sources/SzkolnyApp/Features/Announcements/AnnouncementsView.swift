// szkolny-ios/Sources/SzkolnyApp/Features/Announcements/AnnouncementsView.swift

import SwiftUI
import SzkolnyCore

public struct AnnouncementsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    @State private var announcements: [AnnouncementFull] = []
    @State private var selectedAnnouncement: AnnouncementFull?
    @State private var isMarkingAllRead: Bool = false

    public init() {}

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        Group {
            if announcements.isEmpty {
                ScrollView {
                    EmptyStateView(
                        systemImage: "megaphone",
                        title: "Brak ogłoszeń",
                        subtitle: "Ogłoszenia szkolne pojawią się tutaj po synchronizacji."
                    )
                    .padding(.top, 48)
                }
                .refreshable {
                    await appState.syncActiveProfile(features: [.announcements])
                    reloadAnnouncements()
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(announcements) { item in
                            Button {
                                selectedAnnouncement = item
                            } label: {
                                szkolnyAnnouncementRow(item, palette: palette)
                            }
                            .buttonStyle(.plain)

                            Divider()
                                .overlay(palette.outlineVariant.opacity(0.45))
                                .padding(.leading, 68)
                        }
                    }
                    .padding(.bottom, 24)
                }
                .refreshable {
                    await appState.syncActiveProfile(features: [.announcements])
                    reloadAnnouncements()
                }
            }
        }
        .background(palette.background)
        .navigationTitle("Ogłoszenia")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if announcements.contains(where: { !$0.seen }) {
                    Button {
                        Task {
                            isMarkingAllRead = true
                            await appState.markAllAnnouncementsRead()
                            isMarkingAllRead = false
                            reloadAnnouncements()
                        }
                    } label: {
                        if isMarkingAllRead {
                            ProgressView()
                        } else {
                            Image(systemName: "eye")
                        }
                    }
                    .accessibilityLabel("Oznacz wszystkie jako przeczytane")
                }

                Button {
                    Task {
                        await appState.syncActiveProfile(features: [.announcements])
                        reloadAnnouncements()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(appState.isSyncing)
                .accessibilityLabel("Synchronizuj ogłoszenia")
            }
        }
        .sheet(item: $selectedAnnouncement) { item in
            AnnouncementDetailSheet(announcement: item)
        }
        .onAppear {
            reloadAnnouncements()
        }
        .onChange(of: appState.dataVersion) { _, _ in
            reloadAnnouncements()
        }
        .onChange(of: appState.activeProfile?.id) { _, _ in
            reloadAnnouncements()
        }
    }

    /// Exact SwiftUI port of `szkolny-android/res/layout/row_announcements_item.xml`.
    private func szkolnyAnnouncementRow(_ item: AnnouncementFull, palette: SzkolnyPalette) -> some View {
        let isUnread = !item.seen

        return HStack(alignment: .top, spacing: 14) {
            ProfileAvatarView(name: item.teacherName.isEmpty ? "Szkoła" : item.teacherName, size: 40)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(item.teacherName.isEmpty ? "Ogłoszenie szkolne" : item.teacherName)
                        .font(.body.weight(isUnread ? .bold : .regular))
                        .foregroundStyle(palette.onSurface)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if isUnread {
                        UnreadDotView(size: 9)
                    }

                    Text(dateRangeText(for: item.announcement))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(isUnread ? palette.primary : palette.onSurfaceVariant)
                }

                Text(item.announcement.subject.isEmpty ? "Ogłoszenie" : item.announcement.subject)
                    .font(.subheadline.weight(isUnread ? .semibold : .regular))
                    .foregroundStyle(palette.onSurface)
                    .lineLimit(1)

                if let text = item.announcement.text, !text.isEmpty {
                    let preview = TextUtilities.htmlToPlainText(text)
                    if !preview.isEmpty {
                        Text(preview)
                            .font(.caption)
                            .foregroundStyle(palette.onSurfaceVariant)
                            .lineLimit(2)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    private func dateRangeText(for record: AnnouncementRecord) -> String {
        switch (record.startSchoolDate, record.endSchoolDate) {
        case let (start?, end?):
            if start == end {
                return start.shortFormattedPL
            }
            return "\(start.shortFormattedPL) – \(end.shortFormattedPL)"
        case let (start?, nil):
            return "Od \(start.shortFormattedPL)"
        case let (nil, end?):
            return "Do \(end.shortFormattedPL)"
        case (nil, nil):
            return SchoolDate.formatShortDatePL(record.addedDate)
        }
    }

    private func reloadAnnouncements() {
        guard let profileId = appState.activeProfile?.id else {
            announcements = []
            return
        }
        announcements = (try? appState.behaviourRepo.announcements(profileId: profileId)) ?? []
    }
}
