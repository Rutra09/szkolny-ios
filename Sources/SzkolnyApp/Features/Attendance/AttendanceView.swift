// szkolny-ios/Sources/SzkolnyApp/Features/Attendance/AttendanceView.swift

import SwiftUI
import Charts
import SzkolnyCore

public struct AttendanceView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    private enum SemesterFilter: Int, CaseIterable, Identifiable {
        case first = 1
        case second = 2
        case fullYear = 0

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .first: return "Semestr 1"
            case .second: return "Semestr 2"
            case .fullYear: return "Cały rok"
            }
        }

        var semesterParam: Int? {
            self == .fullYear ? nil : rawValue
        }
    }

    private enum DisplayTab: Int, CaseIterable, Identifiable {
        case summary = 0
        case subjects = 1
        case list = 2

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .summary: return "Podsumowanie"
            case .subjects: return "Przedmioty"
            case .list: return "Lista"
            }
        }
    }

    @State private var selectedSemester: SemesterFilter = .fullYear
    @State private var selectedTab: DisplayTab = .summary
    @State private var records: [AttendanceFull] = []
    @State private var selectedAttendance: AttendanceFull?
    @State private var hasInitializedSemester = false

    public init() {}

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        let stats = appState.attendanceManager.overallStats(
            records: records,
            semester: selectedSemester.semesterParam
        )
        let subjectSummaries = appState.attendanceManager.subjectSummaries(
            records: records,
            semester: selectedSemester.semesterParam
        )
        let filteredRecords = records.filter { item in
            selectedSemester.semesterParam == nil || item.attendance.semester == selectedSemester.semesterParam
        }

        VStack(spacing: 0) {
            SzkolnyM3TabBar(
                tabs: DisplayTab.allCases,
                selection: $selectedTab,
                title: \.title
            )

            ScrollView {
                VStack(spacing: 14) {
                    // Exact `MaterialButtonToggleGroup` from `attendance_summary_fragment.xml`
                    SzkolnySegmentedToggle(
                        options: SemesterFilter.allCases,
                        selection: $selectedSemester,
                        title: \.title
                    )
                    .padding(.horizontal, 12)
                    .padding(.top, 10)

                    if filteredRecords.isEmpty {
                        EmptyStateView(
                            systemImage: "calendar.badge.minus",
                            title: "Brak wpisów frekwencji",
                            subtitle: "W wybranym okresie nie zarejestrowano żadnych wpisów frekwencji."
                        )
                        .padding(.top, 32)
                    } else {
                        // Signature Szkolny.eu Attendance Header (AttendanceBar + Circle + symbol chips)
                        szkolnyStatsHeader(stats: stats, palette: palette)
                            .padding(.horizontal, 12)

                        Divider()
                            .overlay(palette.outlineVariant.opacity(0.6))

                        switch selectedTab {
                        case .summary:
                            summarySection(buckets: stats.buckets, palette: palette)
                        case .subjects:
                            subjectsSection(summaries: subjectSummaries, palette: palette)
                        case .list:
                            chronologicalListSection(items: filteredRecords, palette: palette)
                        }
                    }
                }
                .padding(.bottom, 24)
            }
        }
        .background(palette.background)
        .navigationTitle("Frekwencja")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if records.contains(where: { !$0.seen }) {
                    Button {
                        Task {
                            await appState.markSectionAsRead([.attendance])
                            loadData()
                        }
                    } label: {
                        Image(systemName: "eye")
                    }
                    .accessibilityLabel("Oznacz frekwencję jako przeczytaną")
                }

                Button {
                    Task { await appState.syncActiveProfile(features: [.attendance]) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(appState.isSyncing)
                .accessibilityLabel("Synchronizuj frekwencję")
            }
        }
        .refreshable {
            await appState.syncActiveProfile(features: [.attendance])
        }
        .sheet(item: $selectedAttendance) { item in
            AttendanceDetailSheet(attendance: item)
        }
        .onAppear {
            if !hasInitializedSemester, let current = appState.activeProfile?.currentSemester {
                selectedSemester = current == 2 ? .second : .first
                hasInitializedSemester = true
            }
            loadData()
        }
        .onChange(of: appState.dataVersion) { _, _ in
            loadData()
        }
        .onChange(of: appState.activeProfile?.id) { _, _ in
            loadData()
        }
    }

    // MARK: - Szkolny.eu Stats Header (`attendance_summary_fragment.xml`)

    private func szkolnyStatsHeader(
        stats: (percentage: Double, totalCounted: Int, buckets: [AttendanceStatBucket]),
        palette: SzkolnyPalette
    ) -> some View {
        let pct = stats.percentage
        let ringColor: Color = pct < 50.0 ? palette.error : palette.primary

        return HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(String(format: "Obecność w tym okresie: %.1f%%", pct).replacingOccurrences(of: ".", with: ","))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.primary)

                SzkolnyAttendanceBar(buckets: stats.buckets, height: 20)

                // Wrapping compact symbol legend (`previewContainer`)
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 82), spacing: 6, alignment: .leading)],
                    alignment: .leading,
                    spacing: 6
                ) {
                    ForEach(stats.buckets) { bucket in
                        HStack(spacing: 4) {
                            SzkolnyAttendanceBadge(
                                symbol: bucket.shortLabel,
                                colorHex: bucket.colorHex,
                                compact: true
                            )
                            Text(String(format: "%.1f%%", bucket.percentage).replacingOccurrences(of: ".", with: ","))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(palette.onSurfaceVariant)
                        }
                    }
                }
            }

            CircularGaugeView(
                progress: pct / 100.0,
                ringColor: ringColor,
                lineWidth: 9,
                size: 76,
                primaryText: String(format: "%.0f%%", pct),
                secondaryText: ""
            )
        }
    }

    // MARK: - Summary Charts & Breakdown

    private func summarySection(buckets: [AttendanceStatBucket], palette: SzkolnyPalette) -> some View {
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Podział według rodzaju")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.primary)

                Chart(buckets) { bucket in
                    BarMark(
                        x: .value("Typ", bucket.shortLabel),
                        y: .value("Liczba", bucket.count)
                    )
                    .foregroundStyle(Color(argbHex: bucket.colorHex))
                    .cornerRadius(4)
                    .annotation(position: .top) {
                        Text("\(bucket.count)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(palette.onSurfaceVariant)
                    }
                }
                .frame(height: 170)
            }
            .padding(16)
            .szkolnyCard(cornerRadius: 20, useHighestContainer: false)

            VStack(spacing: 0) {
                ForEach(Array(buckets.enumerated()), id: \.element.id) { index, bucket in
                    HStack(spacing: 12) {
                        SzkolnyAttendanceBadge(
                            symbol: bucket.shortLabel,
                            colorHex: bucket.colorHex,
                            compact: false
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(bucket.title)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(palette.onSurface)
                            Text("Liczba lekcji: \(bucket.count)")
                                .font(.caption)
                                .foregroundStyle(palette.onSurfaceVariant)
                        }
                        Spacer()
                        Text(String(format: "%.1f%%", bucket.percentage).replacingOccurrences(of: ".", with: ","))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(palette.primary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)

                    if index < buckets.count - 1 {
                        Divider()
                            .overlay(palette.outlineVariant.opacity(0.5))
                            .padding(.leading, 60)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
    }

    // MARK: - Subjects List

    private func subjectsSection(summaries: [SubjectAttendanceSummary], palette: SzkolnyPalette) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(summaries) { summary in
                let isLow = summary.isBelowFiftyPercent
                let barTint = isLow ? palette.error : palette.primary

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(summary.subjectName)
                            .font(.body.weight(.medium))
                            .foregroundStyle(isLow ? palette.error : palette.onSurface)
                        Spacer()
                        Text(String(format: "%.1f%%", summary.percentage).replacingOccurrences(of: ".", with: ","))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(barTint)
                    }

                    ProgressView(value: min(max(summary.percentage / 100.0, 0), 1))
                        .tint(barTint)

                    HStack(spacing: 12) {
                        Text("ob: \(summary.presentCount)")
                        Text("nb: \(summary.absentCount)")
                        Text("sp: \(summary.belatedCount)")
                        Text("u: \(summary.excusedCount)")
                        if summary.releasedCount > 0 {
                            Text("zw: \(summary.releasedCount)")
                        }
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(palette.onSurfaceVariant)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Divider()
                    .overlay(palette.outlineVariant.opacity(0.5))
            }
        }
    }

    // MARK: - Chronological List (`attendance_item_attendance.xml`)

    private func chronologicalListSection(items: [AttendanceFull], palette: SzkolnyPalette) -> some View {
        let grouped = Dictionary(grouping: items, by: { $0.attendance.date })
        let sortedDates = grouped.keys.sorted(by: >)

        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(sortedDates, id: \.self) { dateVal in
                let date = SchoolDate(value: dateVal)
                let dayItems = (grouped[dateVal] ?? []).sorted {
                    ($0.attendance.lessonNumber ?? 0) < ($1.attendance.lessonNumber ?? 0)
                }

                Text("\(date.weekdayNamePL), \(date.formattedPL)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.primary)
                    .padding(.horizontal, 14)
                    .padding(.top, 12)
                    .padding(.bottom, 4)

                ForEach(dayItems) { item in
                    let colorHex = appState.attendanceManager.displayColorHex(
                        for: item.attendance,
                        useRegisterColors: appState.settings.useRegisterAttendanceColors
                    )
                    Button {
                        selectedAttendance = item
                    } label: {
                        HStack(alignment: .center, spacing: 12) {
                            SzkolnyAttendanceBadge(
                                symbol: item.attendance.typeSymbol.isEmpty ? item.attendance.typeShort : item.attendance.typeSymbol,
                                colorHex: colorHex,
                                compact: false
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(item.attendance.typeName)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(palette.primary)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    if !item.seen {
                                        UnreadDotView(size: 10)
                                    }
                                }

                                Text(item.subjectName)
                                    .font(.subheadline)
                                    .foregroundStyle(palette.onSurface)
                                    .lineLimit(1)

                                Text(attendanceDateTimeLine(item))
                                    .font(.caption)
                                    .foregroundStyle(palette.onSurfaceVariant)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Divider()
                        .overlay(palette.outlineVariant.opacity(0.45))
                        .padding(.leading, 60)
                }
            }
        }
    }

    private func attendanceDateTimeLine(_ item: AttendanceFull) -> String {
        var parts = [item.attendance.schoolDate.formattedPL]
        if let t = item.attendance.schoolTime?.formattedHM {
            parts.append(t)
        }
        if let num = item.attendance.lessonNumber {
            parts.append("lekcja \(num)")
        }
        return parts.joined(separator: " • ")
    }

    private func loadData() {
        guard let profile = appState.activeProfile else {
            records = []
            return
        }
        records = (try? appState.attendanceRepo.attendances(profileId: profile.id)) ?? []
    }
}
