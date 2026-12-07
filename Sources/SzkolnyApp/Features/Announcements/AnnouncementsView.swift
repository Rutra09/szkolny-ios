// szkolny-ios/Sources/SzkolnyApp/Features/Announcements/AnnouncementsView.swift

import SwiftUI
import SzkolnyCore

public struct AnnouncementsView: View {
    @Environment(AppState.self) private var appState

    @State private var announcements: [AnnouncementFull] = []
    @State private var selectedAnnouncement: AnnouncementFull?
    @State private var isMarkingAllRead: Bool = false

    public init() {}

    public var body: some View {
        Group {
            if announcements.isEmpty {
                EmptyStateView(
                    systemImage: "megaphone",
                    title: "Brak ogłoszeń",
                    subtitle: "Ogłoszenia szkolne pojawią się tutaj po synchronizacji."
                )
            } else {
                List(announcements) { item in
                    Button {
                        selectedAnnouncement = item
                    } label: {
                        announcementRow(item)
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Ogłoszenia")
        .toolbar {
            if announcements.contains(where: { !$0.seen }) {
                ToolbarItem(placement: .topBarTrailing) {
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
                            Label("Oznacz wszystkie jako przeczytane", systemImage: "checkmark.circle")
                        }
                    }
                }
            }
        }
        .sheet(item: $selectedAnnouncement) { item in
            AnnouncementDetailSheet(announcement: item)
        }
        .refreshable {
            await appState.syncActiveProfile(features: [.announcements])
            reloadAnnouncements()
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

    private func announcementRow(_ item: AnnouncementFull) -> some View {
        let isUnread = !item.seen

        return HStack(alignment: .top, spacing: 10) {
            if isUnread {
                UnreadDotView()
                    .padding(.top, 6)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(item.announcement.subject.isEmpty ? "Ogłoszenie" : item.announcement.subject)
                    .font(.headline)
                    .fontWeight(isUnread ? .bold : .semibold)
                    .foregroundStyle(.primary)

                if let text = item.announcement.text, !text.isEmpty {
                    let preview = TextUtilities.htmlToPlainText(text)
                    if !preview.isEmpty {
                        Text(preview)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                    }
                }

                HStack {
                    Label(item.teacherName, systemImage: "person")
                    Spacer()
                    Label(dateRangeText(for: item.announcement), systemImage: "calendar")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }

    private func dateRangeText(for record: AnnouncementRecord) -> String {
        switch (record.startSchoolDate, record.endSchoolDate) {
        case let (start?, end?):
            if start == end {
                return start.formattedPL
            }
            return "\(start.formattedPL) – \(end.formattedPL)"
        case let (start?, nil):
            return "Od \(start.formattedPL)"
        case let (nil, end?):
            return "Do \(end.formattedPL)"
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
