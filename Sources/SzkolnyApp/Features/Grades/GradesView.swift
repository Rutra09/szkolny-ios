// szkolny-ios/Sources/SzkolnyApp/Features/Grades/GradesView.swift

import SwiftUI
import SzkolnyCore

public struct GradesView: View {
    @Environment(AppState.self) private var appState

    private enum SemesterScope: Int, CaseIterable, Identifiable {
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
    }

    @State private var selectedSemester: SemesterScope = .first
    @State private var allGrades: [GradeFull] = []
    @State private var subjects: [SubjectRecord] = []
    @State private var expandedSubjects: Set<Int64> = []
    @State private var selectedGrade: GradeFull?
    @State private var hasInitialized = false

    public init() {}

    public var body: some View {
        let config = appState.settings.gradesConfig
        let built = appState.gradesManager.buildSummaries(
            grades: allGrades,
            subjects: subjects,
            config: config
        )
        let summaries = built.subjects
        let overallGPA = computeOverallGPA(summaries: summaries, yearAverages: built.yearAverages)
        let unseenTotal = allGrades.filter { !$0.seen }.count

        ScrollView {
            VStack(spacing: 16) {
                Picker("Okres", selection: $selectedSemester) {
                    ForEach(SemesterScope.allCases) { scope in
                        Text(scope.title).tag(scope)
                    }
                }
                .pickerStyle(.segmented)

                overallHeaderCard(
                    gpa: overallGPA,
                    pointSum: built.yearAverages.pointSum,
                    pointPct: built.yearAverages.pointAvgPercent,
                    totalGrades: visibleGradesCount(in: summaries),
                    unseenCount: unseenTotal
                )

                NavigationLink {
                    GradesCalculatorView()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "function")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(AppTheme.accentColor(for: appState.settings.colorTheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Kalkulator średniej „Co jeśli?”")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("Symuluj wpływ nowych ocen na średnią przedmiotu i ogólną")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(14)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)

                if summaries.isEmpty {
                    EmptyStateView(
                        systemImage: "graduationcap",
                        title: "Brak ocen",
                        subtitle: "Nie znaleziono jeszcze żadnych ocen dla wybranego profilu."
                    )
                    .padding(.top, 24)
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(summaries) { summary in
                            SubjectGradesCard(
                                summary: summary,
                                scope: selectedSemester.rawValue,
                                config: config,
                                gradesManager: appState.gradesManager,
                                accentColor: AppTheme.accentColor(for: appState.settings.colorTheme),
                                isExpanded: expandedSubjects.contains(summary.id),
                                onToggleExpand: {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        if expandedSubjects.contains(summary.id) {
                                            expandedSubjects.remove(summary.id)
                                        } else {
                                            expandedSubjects.insert(summary.id)
                                        }
                                    }
                                },
                                onSelectGrade: { grade in
                                    selectedGrade = grade
                                }
                            )
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Oceny")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu {
                    Picker("Sortowanie", selection: Binding(
                        get: { appState.settings.gradesOrderMode },
                        set: { appState.settings.gradesOrderMode = $0 }
                    )) {
                        ForEach(GradesOrderMode.allCases, id: \.rawValue) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                }
                .accessibilityLabel("Sortuj przedmioty")

                if unseenTotal > 0 {
                    Button {
                        markAllSeen()
                    } label: {
                        Image(systemName: "checkmark.circle")
                    }
                    .accessibilityLabel("Oznacz wszystkie oceny jako przeczytane")
                }
            }
        }
        .refreshable {
            await appState.syncActiveProfile(features: [.grades])
        }
        .sheet(item: $selectedGrade) { grade in
            GradeDetailSheet(grade: grade)
        }
        .onAppear {
            if !hasInitialized {
                if let current = appState.activeProfile?.currentSemester {
                    selectedSemester = current == 2 ? .second : .first
                }
                hasInitialized = true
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

    private func overallHeaderCard(
        gpa: Float?,
        pointSum: Float,
        pointPct: Float?,
        totalGrades: Int,
        unseenCount: Int
    ) -> some View {
        let accent = AppTheme.accentColor(for: appState.settings.colorTheme)

        return HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Średnia ogólna (\(selectedSemester.title))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                if let gpa {
                    Text(String(format: "%.2f", gpa))
                        .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(accent)
                } else if let pointPct {
                    Text(String(format: "%.1f%%", pointPct))
                        .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(accent)
                } else if pointSum > 0 {
                    Text(String(format: "%.0f pkt", pointSum))
                        .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(accent)
                } else {
                    Text("—")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    Text("Ocen: \(totalGrades)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if unseenCount > 0 {
                        Label("\(unseenCount) nowych", systemImage: "circle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(accent)
                    }
                }
            }
            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(appState.settings.averageMode == .weighted ? "Średnia ważona" : "Średnia arytmetyczna")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(accent.opacity(0.14), in: Capsule())
                    .foregroundStyle(accent)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func computeOverallGPA(summaries: [SubjectGradesSummary], yearAverages: GradesAverages) -> Float? {
        if selectedSemester == .fullYear {
            return yearAverages.normalAvg
        }
        let semIndex = selectedSemester.rawValue
        var sum: Float = 0
        var count: Float = 0
        for s in summaries {
            let sem = s.semesters.first { $0.number == semIndex }
            let val = sem?.finalGrade?.grade.value ?? sem?.averages.normalAvg
            if let val, val > 0 {
                sum += val
                count += 1
            }
        }
        return count > 0 ? (sum / count) : nil
    }

    private func visibleGradesCount(in summaries: [SubjectGradesSummary]) -> Int {
        switch selectedSemester {
        case .first:
            return summaries.reduce(0) { $0 + ($1.semesters.first { $0.number == 1 }?.grades.count ?? 0) }
        case .second:
            return summaries.reduce(0) { $0 + ($1.semesters.first { $0.number == 2 }?.grades.count ?? 0) }
        case .fullYear:
            return summaries.reduce(0) { $0 + $1.semesters.reduce(0) { $0 + $1.grades.count } }
        }
    }

    private func markAllSeen() {
        guard let profile = appState.activeProfile else { return }
        try? appState.gradeRepo.markAllSeen(profileId: profile.id)
        appState.refreshBadges()
        appState.notifyDataChanged()
        loadData()
    }

    private func loadData() {
        guard let profile = appState.activeProfile else {
            allGrades = []
            subjects = []
            return
        }
        allGrades = (try? appState.gradeRepo.grades(profileId: profile.id)) ?? []
        subjects = (try? appState.gradeRepo.subjects(profileId: profile.id)) ?? []
        if expandedSubjects.isEmpty {
            expandedSubjects = Set(subjects.map(\.id))
        }
    }
}

private struct SubjectGradesCard: View {
    let summary: SubjectGradesSummary
    let scope: Int
    let config: GradesConfig
    let gradesManager: GradesManager
    let accentColor: Color
    let isExpanded: Bool
    let onToggleExpand: () -> Void
    let onSelectGrade: (GradeFull) -> Void

    var body: some View {
        let sem1 = summary.semesters.first { $0.number == 1 }
        let sem2 = summary.semesters.first { $0.number == 2 }
        let displayedGrades: [GradeFull] = {
            switch scope {
            case 1: return sem1?.grades ?? []
            case 2: return sem2?.grades ?? []
            default: return (sem2?.grades ?? []) + (sem1?.grades ?? [])
            }
        }()

        let primaryAvg: Float? = {
            switch scope {
            case 1: return sem1?.averages.normalAvg
            case 2: return sem2?.averages.normalAvg
            default: return summary.averages.normalAvg
            }
        }()

        let arithmeticAvg: Float? = {
            let avgs: GradesAverages? = {
                switch scope {
                case 1: return sem1?.averages
                case 2: return sem2?.averages
                default: return summary.averages
                }
            }()
            guard let avgs, avgs.normalCount > 0 else { return nil }
            return avgs.normalSum / avgs.normalCount
        }()

        let proposed: GradeFull? = {
            switch scope {
            case 1: return sem1?.proposedGrade
            case 2: return sem2?.proposedGrade
            default: return summary.yearProposed ?? sem2?.proposedGrade ?? sem1?.proposedGrade
            }
        }()

        let finalGrade: GradeFull? = {
            switch scope {
            case 1: return sem1?.finalGrade
            case 2: return sem2?.finalGrade
            default: return summary.yearFinal ?? sem2?.finalGrade ?? sem1?.finalGrade
            }
        }()

        VStack(alignment: .leading, spacing: 10) {
            Button(action: onToggleExpand) {
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(argbHex: summary.subject.color))
                        .frame(width: 4, height: 28)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(summary.subject.longName)
                                .font(.headline)
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                            if summary.hasUnseen {
                                UnreadDotView()
                            }
                        }
                        if let primaryAvg {
                            HStack(spacing: 8) {
                                Text("Średnia: \(String(format: "%.2f", primaryAvg))")
                                    .font(.caption.monospacedDigit().weight(.medium))
                                    .foregroundStyle(.secondary)
                                if let arithmeticAvg, config.averageMode == .weighted {
                                    Text("• arytm. \(String(format: "%.2f", arithmeticAvg))")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        } else if let pct = summary.averages.pointAvgPercent {
                            Text("Punkty: \(String(format: "%.1f%%", pct))")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    if let finalGrade {
                        GradeBadgeView(
                            name: finalGrade.grade.name,
                            colorHex: gradesManager.colorHex(for: finalGrade.grade, config: config),
                            isUnseen: !finalGrade.seen,
                            isImproved: finalGrade.grade.isImproved,
                            size: 32
                        )
                    } else if let proposed {
                        GradeBadgeView(
                            name: proposed.grade.name,
                            colorHex: gradesManager.colorHex(for: proposed.grade, config: config),
                            isUnseen: !proposed.seen,
                            isImproved: proposed.grade.isImproved,
                            size: 30
                        )
                        .opacity(0.8)
                    }

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .buttonStyle(.plain)

            if isExpanded {
                if proposed != nil || finalGrade != nil {
                    HStack(spacing: 8) {
                        if let proposed {
                            Button {
                                onSelectGrade(proposed)
                            } label: {
                                Label("Proponowana: \(proposed.grade.name)", systemImage: "sparkles")
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.orange.opacity(0.14), in: Capsule())
                                    .foregroundStyle(.orange)
                            }
                            .buttonStyle(.plain)
                        }
                        if let finalGrade {
                            Button {
                                onSelectGrade(finalGrade)
                            } label: {
                                Label("Końcowa: \(finalGrade.grade.name)", systemImage: "checkmark.seal.fill")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(accentColor.opacity(0.14), in: Capsule())
                                    .foregroundStyle(accentColor)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if displayedGrades.isEmpty {
                    Text("Brak ocen cząstkowych w wybranym okresie")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                } else {
                    let columns = [GridItem(.adaptive(minimum: 42), spacing: 8)]
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                        ForEach(displayedGrades) { item in
                            Button {
                                onSelectGrade(item)
                            } label: {
                                GradeBadgeView(
                                    name: item.grade.name,
                                    colorHex: gradesManager.colorHex(for: item.grade, config: config),
                                    isUnseen: !item.seen,
                                    isImproved: item.grade.isImproved,
                                    size: 40
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
