// szkolny-ios/Sources/SzkolnyApp/Features/Behaviour/BehaviourView.swift

import SwiftUI
import SzkolnyCore

public struct BehaviourView: View {
    @Environment(AppState.self) private var appState

    private enum NoticeFilter: Int, CaseIterable, Identifiable {
        case all = -1
        case positive = 1
        case negative = 2
        case neutral = 0

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .all: return "Wszystkie"
            case .positive: return "Pozytywne"
            case .negative: return "Negatywne"
            case .neutral: return "Neutralne"
            }
        }
    }

    @State private var selectedFilter: NoticeFilter = .all
    @State private var notices: [NoticeFull] = []
    @State private var selectedNotice: NoticeFull?

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            Picker("Filtr uwag", selection: $selectedFilter) {
                ForEach(NoticeFilter.allCases) { filter in
                    Text(filter.title).tag(filter)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)

            Group {
                if filteredNotices.isEmpty && notices.isEmpty {
                    EmptyStateView(
                        systemImage: "star.bubble",
                        title: "Brak uwag",
                        subtitle: "Nie masz jeszcze żadnych uwag o zachowaniu."
                    )
                } else {
                    List {
                        Section {
                            pointsSummaryCard
                                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                        }

                        if filteredNotices.isEmpty {
                            Section {
                                Text("Brak uwag w wybranej kategorii.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.vertical, 24)
                            }
                        } else {
                            Section("Lista uwag") {
                                ForEach(filteredNotices) { item in
                                    Button {
                                        selectedNotice = item
                                    } label: {
                                        noticeRow(item)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
        }
        .navigationTitle("Uwagi i zachowanie")
        .toolbar {
            if notices.contains(where: { !$0.seen }) {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task {
                            await appState.markSectionAsRead([.notice])
                            reloadNotices()
                        }
                    } label: {
                        Image(systemName: "checkmark.circle.fill")
                    }
                    .accessibilityLabel("Oznacz uwagi jako przeczytane")
                }
            }
        }
        .sheet(item: $selectedNotice) { notice in
            NoticeDetailSheet(notice: notice)
        }
        .refreshable {
            await appState.syncActiveProfile(features: [.behaviour])
            reloadNotices()
        }
        .onAppear {
            reloadNotices()
        }
        .onChange(of: appState.dataVersion) { _, _ in
            reloadNotices()
        }
        .onChange(of: appState.activeProfile?.id) { _, _ in
            reloadNotices()
        }
    }

    private var pointsSummaryCard: some View {
        let positiveCount = notices.filter { $0.notice.type == NoticeRecord.typePositive }.count
        let negativeCount = notices.filter { $0.notice.type == NoticeRecord.typeNegative }.count
        let neutralCount = notices.filter { $0.notice.type == NoticeRecord.typeNeutral }.count

        let startSem1 = appState.activeProfile?.getStudentInt("startPointsSemester1") ?? 0
        let startSem2 = appState.activeProfile?.getStudentInt("startPointsSemester2") ?? 0
        let sem1NoticesPts = notices.filter { $0.notice.semester == 1 }.compactMap(\.notice.points).reduce(0, +)
        let sem2NoticesPts = notices.filter { $0.notice.semester == 2 }.compactMap(\.notice.points).reduce(0, +)
        let currentSem = appState.activeProfile?.currentSemester ?? 1
        let hasPointsData = notices.contains(where: { $0.notice.points != nil }) || startSem1 > 0 || startSem2 > 0

        let activeStart = currentSem == 2 ? startSem2 : startSem1
        let activeSum = currentSem == 2 ? sem2NoticesPts : sem1NoticesPts
        let currentTotal = Float(activeStart) + activeSum

        return CardSectionView(title: "Podsumowanie zachowania", systemImage: "chart.bar.doc.horizontal") {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    statTile(title: "Pozytywne", value: "\(positiveCount)", color: .green)
                    statTile(title: "Negatywne", value: "\(negativeCount)", color: .red)
                    statTile(title: "Neutralne", value: "\(neutralCount)", color: .secondary)
                }

                if hasPointsData {
                    Divider()
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Punkty (okres \(currentSem))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(formatPoints(currentTotal))
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundStyle(AppTheme.accentColor(for: appState.settings.colorTheme))
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 2) {
                            if startSem1 > 0 || sem1NoticesPts != 0 {
                                Text("Okres 1: \(formatPoints(Float(startSem1) + sem1NoticesPts)) (start: \(startSem1))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            if startSem2 > 0 || sem2NoticesPts != 0 {
                                Text("Okres 2: \(formatPoints(Float(startSem2) + sem2NoticesPts)) (start: \(startSem2))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private func statTile(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3)
                .fontWeight(.bold)
                .foregroundStyle(color)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
    }

    private func noticeRow(_ item: NoticeFull) -> some View {
        HStack(alignment: .top, spacing: 10) {
            if !item.seen {
                UnreadDotView()
                    .padding(.top, 6)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    noticeTypeBadge(type: item.notice.type)

                    if let category = item.notice.category, !category.isEmpty {
                        Text(category)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    if let points = item.notice.points {
                        Text(formatSignedPoints(points))
                            .font(.caption)
                            .fontWeight(.bold)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(pointsColor(points).opacity(0.15), in: Capsule())
                            .foregroundStyle(pointsColor(points))
                    }
                }

                Text(item.notice.text)
                    .font(.body)
                    .lineLimit(3)
                    .foregroundStyle(.primary)

                HStack {
                    Text(item.teacherName)
                    Spacer()
                    Text(SchoolDate.formatShortDatePL(item.notice.addedDate))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func noticeTypeBadge(type: Int) -> some View {
        let info: (title: String, color: Color) = {
            switch type {
            case NoticeRecord.typePositive: return ("Pozytywna", .green)
            case NoticeRecord.typeNegative: return ("Negatywna", .red)
            default: return ("Neutralna", .gray)
            }
        }()
        return Text(info.title)
            .font(.caption2)
            .fontWeight(.semibold)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(info.color.opacity(0.16), in: Capsule())
            .foregroundStyle(info.color)
    }

    private func pointsColor(_ points: Float) -> Color {
        if points > 0 { return .green }
        if points < 0 { return .red }
        return .secondary
    }

    private func formatPoints(_ value: Float) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(value)) pkt" : String(format: "%.1f pkt", value)
    }

    private func formatSignedPoints(_ value: Float) -> String {
        let prefix = value > 0 ? "+" : ""
        return value.truncatingRemainder(dividingBy: 1) == 0
            ? "\(prefix)\(Int(value)) pkt"
            : String(format: "\(prefix)%.1f pkt", value)
    }

    private var filteredNotices: [NoticeFull] {
        guard selectedFilter != .all else { return notices }
        return notices.filter { $0.notice.type == selectedFilter.rawValue }
    }

    private func reloadNotices() {
        guard let profileId = appState.activeProfile?.id else {
            notices = []
            return
        }
        notices = (try? appState.behaviourRepo.notices(profileId: profileId)) ?? []
    }
}
