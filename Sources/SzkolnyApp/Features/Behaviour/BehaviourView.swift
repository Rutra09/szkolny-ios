// szkolny-ios/Sources/SzkolnyApp/Features/Behaviour/BehaviourView.swift

import SwiftUI
import SzkolnyCore

public struct BehaviourView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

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
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        VStack(spacing: 0) {
            SzkolnyM3TabBar(
                tabs: NoticeFilter.allCases,
                selection: $selectedFilter,
                title: \.title
            )

            if filteredNotices.isEmpty && notices.isEmpty {
                ScrollView {
                    EmptyStateView(
                        systemImage: "face.smiling",
                        title: "Brak uwag",
                        subtitle: "Nie masz jeszcze żadnych uwag o zachowaniu."
                    )
                    .padding(.top, 48)
                }
                .refreshable {
                    await appState.syncActiveProfile(features: [.behaviour])
                    reloadNotices()
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        pointsSummaryCard(palette: palette)

                        if filteredNotices.isEmpty {
                            Text("Brak uwag w wybranej kategorii.")
                                .font(.subheadline)
                                .foregroundStyle(palette.onSurfaceVariant)
                                .padding(.vertical, 24)
                        } else {
                            ForEach(filteredNotices) { item in
                                Button {
                                    selectedNotice = item
                                } label: {
                                    szkolnyNoticeCard(item, palette: palette)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(12)
                }
                .refreshable {
                    await appState.syncActiveProfile(features: [.behaviour])
                    reloadNotices()
                }
            }
        }
        .background(palette.background)
        .navigationTitle("Uwagi")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if notices.contains(where: { !$0.seen }) {
                    Button {
                        Task {
                            await appState.markSectionAsRead([.notice])
                            reloadNotices()
                        }
                    } label: {
                        Image(systemName: "eye")
                    }
                    .accessibilityLabel("Oznacz uwagi jako przeczytane")
                }

                Button {
                    Task {
                        await appState.syncActiveProfile(features: [.behaviour])
                        reloadNotices()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(appState.isSyncing)
                .accessibilityLabel("Synchronizuj uwagi")
            }
        }
        .sheet(item: $selectedNotice) { notice in
            NoticeDetailSheet(notice: notice)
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

    private func pointsSummaryCard(palette: SzkolnyPalette) -> some View {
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

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                statBox(title: "Pozytywne", value: "\(positiveCount)", valueColor: Color(argbHex: 0xFF2E7D32), palette: palette)
                statBox(title: "Negatywne", value: "\(negativeCount)", valueColor: palette.error, palette: palette)
                statBox(title: "Neutralne", value: "\(neutralCount)", valueColor: palette.onSecondaryContainer, palette: palette)
            }

            if hasPointsData {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Punkty (Semestr \(currentSem))")
                            .font(.caption)
                            .foregroundStyle(palette.onSurfaceVariant)
                        Text(formatPoints(currentTotal))
                            .font(.title3.weight(.semibold).monospacedDigit())
                            .foregroundStyle(palette.primary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        if startSem1 > 0 || sem1NoticesPts != 0 {
                            Text("Sem. 1: \(formatPoints(Float(startSem1) + sem1NoticesPts))")
                                .font(.caption)
                                .foregroundStyle(palette.onSurfaceVariant)
                        }
                        if startSem2 > 0 || sem2NoticesPts != 0 {
                            Text("Sem. 2: \(formatPoints(Float(startSem2) + sem2NoticesPts))")
                                .font(.caption)
                                .foregroundStyle(palette.onSurfaceVariant)
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
        }
    }

    private func statBox(title: String, value: String, valueColor: Color, palette: SzkolnyPalette) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(palette.onSecondaryContainer)
            Text(value)
                .font(.title3.weight(.semibold).monospacedDigit())
                .foregroundStyle(valueColor)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.secondaryContainer, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    /// Exact SwiftUI port of `szkolny-android/res/layout/row_notices_item.xml`.
    private func szkolnyNoticeCard(_ item: NoticeFull, palette: SzkolnyPalette) -> some View {
        let typeMeta: (icon: String, color: Color) = {
            switch item.notice.type {
            case NoticeRecord.typePositive:
                return ("hand.thumbsup.fill", Color(argbHex: 0xFF2E7D32))
            case NoticeRecord.typeNegative:
                return ("hand.thumbsdown.fill", palette.error)
            default:
                return ("info.circle.fill", palette.primary)
            }
        }()

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: typeMeta.icon)
                    .font(.body)
                    .foregroundStyle(typeMeta.color)

                if let category = item.notice.category, !category.isEmpty {
                    Text(category)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(palette.onSurfaceVariant)
                        .lineLimit(1)
                }

                Spacer()

                if let points = item.notice.points {
                    Text(formatSignedPoints(points))
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(points > 0 ? Color(argbHex: 0xFF2E7D32) : (points < 0 ? palette.error : palette.onSurfaceVariant))
                }

                if !item.seen {
                    UnreadDotView(size: 10)
                }
            }

            Text(item.notice.text)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.primary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                Text(SchoolDate.formatShortDatePL(item.notice.addedDate))
                if !item.teacherName.isEmpty {
                    Text("• \(item.teacherName)")
                }
            }
            .font(.caption)
            .foregroundStyle(palette.onSurfaceVariant)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            palette.surfaceContainerHigh,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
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
