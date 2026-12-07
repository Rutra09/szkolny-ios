// szkolny-ios/Sources/SzkolnyApp/Features/Behaviour/NoticeDetailSheet.swift

import SwiftUI
import SzkolnyCore

public struct NoticeDetailSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    public let notice: NoticeFull

    public init(notice: NoticeFull) {
        self.notice = notice
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 10) {
                        typeBadge
                        if let points = notice.notice.points {
                            let prefix = points > 0 ? "+" : ""
                            let formatted = points.truncatingRemainder(dividingBy: 1) == 0
                                ? "\(prefix)\(Int(points)) pkt"
                                : String(format: "\(prefix)%.1f pkt", points)
                            Text(formatted)
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background((points >= 0 ? Color.green : Color.red).opacity(0.15), in: Capsule())
                                .foregroundStyle(points >= 0 ? .green : .red)
                        }
                        Spacer()
                    }

                    if let category = notice.notice.category, !category.isEmpty {
                        CardSectionView(title: "Kategoria", systemImage: "tag") {
                            Text(category)
                                .font(.body)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    CardSectionView(title: "Treść uwagi", systemImage: "text.bubble") {
                        Text(notice.notice.text)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    CardSectionView(title: "Szczegóły", systemImage: "info.circle") {
                        VStack(alignment: .leading, spacing: 8) {
                            detailRow(label: "Nauczyciel", value: notice.teacherName)
                            detailRow(label: "Data wystawienia", value: SchoolDate.formatTimestampPL(notice.notice.addedDate))
                            detailRow(label: "Okres", value: "Okres \(notice.notice.semester)")
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Szczegóły uwagi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zamknij") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                if !notice.seen {
                    try? appState.behaviourRepo.markNoticeSeen(
                        profileId: notice.notice.profileId,
                        noticeId: notice.notice.id
                    )
                    appState.refreshBadges()
                    appState.notifyDataChanged()
                }
            }
        }
    }

    private var typeBadge: some View {
        let info: (title: String, color: Color, icon: String) = {
            switch notice.notice.type {
            case NoticeRecord.typePositive:
                return ("Uwaga pozytywna", .green, "hand.thumbsup.fill")
            case NoticeRecord.typeNegative:
                return ("Uwaga negatywna", .red, "hand.thumbsdown.fill")
            default:
                return ("Uwaga neutralna", .gray, "info.circle.fill")
            }
        }()

        return Label(info.title, systemImage: info.icon)
            .font(.subheadline)
            .fontWeight(.semibold)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(info.color.opacity(0.16), in: Capsule())
            .foregroundStyle(info.color)
    }

    private func detailRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
        }
    }
}
