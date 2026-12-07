// szkolny-ios/Sources/SzkolnyApp/Features/Announcements/AnnouncementDetailSheet.swift

import SwiftUI
import SzkolnyCore

public struct AnnouncementDetailSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    public let announcement: AnnouncementFull

    public init(announcement: AnnouncementFull) {
        self.announcement = announcement
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(announcement.announcement.subject.isEmpty ? "Ogłoszenie" : announcement.announcement.subject)
                            .font(.title3)
                            .fontWeight(.bold)

                        HStack(spacing: 12) {
                            Label(announcement.teacherName, systemImage: "person.fill")
                            Spacer()
                            Label(dateRangeText, systemImage: "calendar")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

                    CardSectionView(title: "Treść ogłoszenia", systemImage: "megaphone") {
                        if let text = announcement.announcement.text, !text.isEmpty {
                            HTMLTextView(html: text)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            Text("Brak dodatkowej treści ogłoszenia.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Ogłoszenie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zamknij") {
                        dismiss()
                    }
                }
            }
            .task {
                if !announcement.seen {
                    await appState.markAnnouncementRead(announcement)
                }
            }
        }
    }

    private var dateRangeText: String {
        let rec = announcement.announcement
        switch (rec.startSchoolDate, rec.endSchoolDate) {
        case let (start?, end?):
            return start == end ? start.formattedPL : "\(start.formattedPL) – \(end.formattedPL)"
        case let (start?, nil):
            return "Od \(start.formattedPL)"
        case let (nil, end?):
            return "Do \(end.formattedPL)"
        case (nil, nil):
            return SchoolDate.formatShortDatePL(rec.addedDate)
        }
    }
}
