// szkolny-ios/Sources/SzkolnyApp/Features/Attendance/AttendanceView.swift

import SwiftUI
import Charts
import SzkolnyCore

public struct AttendanceView: View {
    @Environment(AppState.self) private var appState

    private enum SemesterFilter: Int, CaseIterable, Identifiable {
        case first = 1
        case second = 2
        case fullYear = 0

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .first: return "Okres 1"
            case .second: return "Okres 2"
            case .fullYear: return "Cały rok"
            }
        }

        var semesterParam: Int? {
            self == .fullYear ? nil : rawValue
        }
    }

    private enum DisplayTab: Int, CaseIterable, Identifiable {
        case chart = 0
        case subjects = 1
        case list = 2

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .chart: return "Wykres"
            case .subjects: return "Przedmioty"
            case .list: return "Lista"
            }
        }
    }

    @State private var selectedSemester: SemesterFilter = .fullYear
    @State private var selectedTab: DisplayTab = .chart
    @State private var records: [AttendanceFull] = []
    @State private var selectedAttendance: AttendanceFull?
    @State private var hasInitializedSemester = false

    public init() {}

    public var body: some View {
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

        ScrollView {
            VStack(spacing: 16) {
                Picker("Okres", selection: $selectedSemester) {
                    ForEach(SemesterFilter.allCases) { sem in
                        Text(sem.title).tag(sem)
                    }
                }
                .pickerStyle(.segmented)

                overallHeaderCard(stats: stats)

                Picker("Widok", selection: $selectedTab) {
                    ForEach(DisplayTab.allCases) { tab in
                        Text(tab.title).tag(tab)
                    }
                }
                .pickerStyle(.segmented)

                if filteredRecords.isEmpty {
                    EmptyStateView(
                        systemImage: "checkmark.circle",
                        title: "Brak wpisów frekwencji",
                        subtitle: "W wybranym okresie nie zarejestrowano żadnych wpisów frekwencji."
                    )
                    .padding(.top, 24)
                } else {
                    switch selectedTab {
                    case .chart:
                        chartSection(buckets: stats.buckets)
                    case .subjects:
                        subjectsSection(summaries: subjectSummaries)
                    case .list:
                        chronologicalListSection(items: filteredRecords)
                    }
                }
            }
            .padding(16)
        }
        .background(AppTheme.pageBackground)
        .navigationTitle("Frekwencja")
        .toolbar {
            if records.contains(where: { !$0.seen }) {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task {
                            await appState.markSectionAsRead([.attendance])
                            loadData()
                        }
                    } label: {
                        Image(systemName: "checkmark.circle.fill")
                    }
                    .accessibilityLabel("Oznacz frekwencję jako przeczytaną")
                }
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

    private func overallHeaderCard(stats: (percentage: Double, totalCounted: Int, buckets: [AttendanceStatBucket])) -> some View {
        let pct = stats.percentage
        let ringColor: Color = pct < 50.0
            ? .red
            : (pct < 75.0 ? .orange : AppTheme.accentColor(for: appState.settings.colorTheme))

        return HStack(spacing: 20) {
            ZStack {
                Circle()
                    .stroke(ringColor.opacity(0.18), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: min(max(pct / 100.0, 0), 1))
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.4), value: pct)
                VStack(spacing: 2) {
                    Text(String(format: "%.1f%%", pct))
                        .font(.title3.bold().monospacedDigit())
                    Text("Frekwencja")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 96, height: 96)

            VStack(alignment: .leading, spacing: 6) {
                Text("Podsumowanie")
                    .font(.headline)
                Text("Liczba zajęć wliczanych: \(stats.totalCounted)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if pct < 50.0 && stats.totalCounted > 0 {
                    Label("Uwaga: poniżej progu 50%", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.red)
                }

                HStack(spacing: 10) {
                    ForEach(stats.buckets.prefix(3)) { bucket in
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Color(argbHex: bucket.colorHex))
                                .frame(width: 8, height: 8)
                            Text("\(bucket.shortLabel): \(bucket.count)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Spacer()
        }
        .padding(16)
        .higCard()
    }

    private func chartSection(buckets: [AttendanceStatBucket]) -> some View {
        VStack(spacing: 16) {
            if !buckets.isEmpty {
                CardSectionView(title: "Rozkład obecności", systemImage: "chart.pie.fill") {
                    Chart(buckets) { bucket in
                        SectorMark(
                            angle: .value("Liczba", bucket.count),
                            innerRadius: .ratio(0.55),
                            angularInset: 2
                        )
                        .foregroundStyle(Color(argbHex: bucket.colorHex))
                        .cornerRadius(4)
                    }
                    .frame(height: 200)
                }

                CardSectionView(title: "Liczba wpisów według typu", systemImage: "chart.bar.fill") {
                    Chart(buckets) { bucket in
                        BarMark(
                            x: .value("Typ", bucket.shortLabel),
                            y: .value("Liczba", bucket.count)
                        )
                        .foregroundStyle(Color(argbHex: bucket.colorHex))
                        .cornerRadius(6)
                        .annotation(position: .top) {
                            Text("\(bucket.count)")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(height: 180)
                }

                CardSectionView(title: "Legenda", systemImage: "list.bullet") {
                    VStack(spacing: 10) {
                        ForEach(buckets) { bucket in
                            HStack {
                                Circle()
                                    .fill(Color(argbHex: bucket.colorHex))
                                    .frame(width: 10, height: 10)
                                Text(bucket.title)
                                    .font(.subheadline)
                                Spacer()
                                Text("\(bucket.count) (\(String(format: "%.1f%%", bucket.percentage)))")
                                    .font(.subheadline.monospacedDigit().weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private func subjectsSection(summaries: [SubjectAttendanceSummary]) -> some View {
        LazyVStack(spacing: 10) {
            ForEach(summaries) { summary in
                let isLow = summary.isBelowFiftyPercent
                let accent = isLow ? Color.red : AppTheme.accentColor(for: appState.settings.colorTheme)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(summary.subjectName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isLow ? .red : .primary)
                        Spacer()
                        if isLow {
                            Label("Poniżej 50%", systemImage: "exclamationmark.triangle.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.red)
                        }
                        Text(String(format: "%.1f%%", summary.percentage))
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(accent)
                    }

                    ProgressView(value: min(max(summary.percentage / 100.0, 0), 1))
                        .tint(accent)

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
                    .foregroundStyle(.secondary)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(isLow ? Color.red.opacity(0.45) : Color.clear, lineWidth: 1.5)
                        )
                )
            }
        }
    }

    private func chronologicalListSection(items: [AttendanceFull]) -> some View {
        let grouped = Dictionary(grouping: items, by: { $0.attendance.date })
        let sortedDates = grouped.keys.sorted(by: >)

        return LazyVStack(spacing: 14) {
            ForEach(sortedDates, id: \.self) { dateVal in
                let date = SchoolDate(value: dateVal)
                let dayItems = (grouped[dateVal] ?? []).sorted {
                    ($0.attendance.lessonNumber ?? 0) < ($1.attendance.lessonNumber ?? 0)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("\(date.weekdayNamePL), \(date.formattedPL)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)

                    VStack(spacing: 0) {
                        ForEach(Array(dayItems.enumerated()), id: \.element.id) { index, item in
                            let colorHex = appState.attendanceManager.displayColorHex(
                                for: item.attendance,
                                useRegisterColors: appState.settings.useRegisterAttendanceColors
                            )
                            Button {
                                selectedAttendance = item
                            } label: {
                                HStack(spacing: 12) {
                                    Text(item.attendance.typeSymbol.isEmpty ? item.attendance.typeShort : item.attendance.typeSymbol)
                                        .font(.caption.bold())
                                        .frame(width: 34, height: 34)
                                        .background(Color(argbHex: colorHex).opacity(0.2), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                        .foregroundStyle(Color(argbHex: colorHex))

                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(item.subjectName)
                                                .font(.subheadline.weight(.medium))
                                                .foregroundStyle(.primary)
                                            if !item.seen {
                                                UnreadDotView()
                                            }
                                        }
                                        HStack(spacing: 6) {
                                            Text(item.attendance.typeName)
                                            if let num = item.attendance.lessonNumber {
                                                Text("• lekcja \(num)")
                                            }
                                            if let t = item.attendance.schoolTime?.formattedHM {
                                                Text("• \(t)")
                                            }
                                        }
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                            }
                            .buttonStyle(.plain)

                            if index < dayItems.count - 1 {
                                Divider().padding(.leading, 60)
                            }
                        }
                    }
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
    }

    private func loadData() {
        guard let profile = appState.activeProfile else {
            records = []
            return
        }
        records = (try? appState.attendanceRepo.attendances(profileId: profile.id)) ?? []
    }
}
