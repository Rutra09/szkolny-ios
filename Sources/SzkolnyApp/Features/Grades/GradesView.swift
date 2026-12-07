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

    private enum GradeFilterMode: Int, CaseIterable, Identifiable {
        case all = 0
        case newAndChanged = 1

        var id: Int { rawValue }
    }

    @State private var selectedSemester: SemesterScope = .first
    @State private var filterMode: GradeFilterMode = .all
    @State private var allGrades: [GradeFull] = []
    @State private var subjects: [SubjectRecord] = []
    @State private var expandedSubjects: Set<Int64> = []
    @State private var selectedGrade: GradeFull?
    @State private var hasInitialized = false
    @State private var markSeenTrigger = 0

    public init() {}

    public var body: some View {
        let config = appState.settings.gradesConfig
        let built = appState.gradesManager.buildSummaries(
            grades: allGrades,
            subjects: subjects,
            config: config
        )
        let summaries = filteredSummaries(from: built.subjects)
        let overallGPA = computeOverallGPA(summaries: built.subjects, yearAverages: built.yearAverages)
        let unseenTotal = allGrades.filter { !$0.seen }.count
        let newOrChangedList = visibleNewOrChangedGrades(from: allGrades)
        let accent = AppTheme.accentColor(for: appState.settings.colorTheme)

        ScrollView {
            VStack(spacing: 16) {
                Picker("Okres", selection: $selectedSemester) {
                    ForEach(SemesterScope.allCases) { scope in
                        Text(scope.title).tag(scope)
                    }
                }
                .pickerStyle(.segmented)

                overallHeroCard(
                    gpa: overallGPA,
                    pointSum: built.yearAverages.pointSum,
                    pointPct: built.yearAverages.pointAvgPercent,
                    totalGrades: visibleGradesCount(in: built.subjects),
                    unseenCount: unseenTotal,
                    changedCount: newOrChangedList.count,
                    accent: accent
                )

                if !newOrChangedList.isEmpty {
                    newAndChangedStrip(items: newOrChangedList, config: config, unseenCount: unseenTotal, accent: accent)
                }

                filterBar(allCount: built.subjects.count, changedSubjectsCount: filteredSummaries(from: built.subjects, forceOnlyNewOrChanged: true).count, accent: accent)

                if summaries.isEmpty {
                    EmptyStateView(
                        systemImage: filterMode == .newAndChanged ? "sparkles" : "graduationcap",
                        title: filterMode == .newAndChanged ? "Brak nowych lub zmienionych ocen" : "Brak ocen",
                        subtitle: filterMode == .newAndChanged
                            ? "W wybranym okresie nie ma nieprzeczytanych ani poprawionych ocen."
                            : "Nie znaleziono jeszcze żadnych ocen dla wybranego profilu."
                    )
                    .padding(.top, 24)
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(summaries) { summary in
                            SubjectGradesCard(
                                summary: summary,
                                scope: selectedSemester.rawValue,
                                onlyNewOrChanged: filterMode == .newAndChanged,
                                config: config,
                                gradesManager: appState.gradesManager,
                                accentColor: accent,
                                isExpanded: expandedSubjects.contains(summary.id) || filterMode == .newAndChanged,
                                onToggleExpand: {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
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
        .background(AppTheme.pageBackground)
        .navigationTitle("Oceny")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        if expandedSubjects.count >= summaries.count {
                            expandedSubjects.removeAll()
                        } else {
                            expandedSubjects = Set(built.subjects.map(\.id))
                        }
                    }
                } label: {
                    Image(systemName: expandedSubjects.count >= summaries.count ? "rectangle.compress.vertical" : "rectangle.expand.vertical")
                }
                .accessibilityLabel("Rozwiń lub zwiń wszystkie przedmioty")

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
                        Image(systemName: "checkmark.circle.fill")
                    }
                    .accessibilityLabel("Oznacz wszystkie oceny jako przeczytane")
                }
            }
        }
        .refreshable {
            await appState.syncActiveProfile(features: [.grades])
        }
        .sheet(item: $selectedGrade) { grade in
            GradeDetailSheet(grade: grade, allGrades: allGrades)
        }
        .sensoryFeedback(.success, trigger: markSeenTrigger)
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

    private func overallHeroCard(
        gpa: Float?,
        pointSum: Float,
        pointPct: Float?,
        totalGrades: Int,
        unseenCount: Int,
        changedCount: Int,
        accent: Color
    ) -> some View {
        let gaugeProgress: Double = {
            if let gpa { return Double(gpa) / 6.0 }
            if let pointPct { return Double(pointPct) / 100.0 }
            return 0
        }()
        let ringTint = gpa.map { AppTheme.gradeColor(forAverage: $0) } ?? accent
        let primaryText: String = {
            if let gpa { return String(format: "%.2f", gpa) }
            if let pointPct { return String(format: "%.0f%%", pointPct) }
            if pointSum > 0 { return String(format: "%.0f", pointSum) }
            return "—"
        }()

        return VStack(spacing: 14) {
            HStack(spacing: 16) {
                CircularGaugeView(
                    progress: gaugeProgress,
                    ringColor: ringTint,
                    lineWidth: 10,
                    size: 92,
                    primaryText: primaryText,
                    secondaryText: pointPct != nil && gpa == nil ? "punktów" : "średnia"
                )

                VStack(alignment: .leading, spacing: 6) {
                    Text("Średnia ogólna • \(selectedSemester.title)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        Text(appState.settings.averageMode == .weighted ? "Ważona" : "Arytmetyczna")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(ringTint.opacity(0.14), in: Capsule())
                            .foregroundStyle(ringTint)

                        if unseenCount > 0 {
                            Text("\(unseenCount) nowe")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(accent, in: Capsule())
                                .foregroundStyle(.white)
                        }
                    }

                    HStack(spacing: 12) {
                        Label("Ocen: \(totalGrades)", systemImage: "number")
                        if changedCount > 0 {
                            Label("Zmiany: \(changedCount)", systemImage: "arrow.triangle.2.circlepath")
                                .foregroundStyle(.purple)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            Divider()

            NavigationLink {
                GradesCalculatorView()
            } label: {
                HStack(spacing: 10) {
                    IconBadgeView(systemImage: "function", color: accent, size: 28)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Kalkulator średniej „Co jeśli?”")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Text("Symuluj nowe lub poprawione oceny")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .higCard()
    }

    private func newAndChangedStrip(
        items: [GradeFull],
        config: GradesConfig,
        unseenCount: Int,
        accent: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Nowe i zmienione oceny", systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Spacer()
                if unseenCount > 0 {
                    Button {
                        markAllSeen()
                    } label: {
                        Text("Odczytaj wszystkie")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(accent)
                    }
                    .buttonStyle(.plain)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(items.prefix(12)) { item in
                        Button {
                            selectedGrade = item
                        } label: {
                            HStack(spacing: 10) {
                                GradeBadgeView(
                                    name: item.grade.name,
                                    colorHex: appState.gradesManager.colorHex(for: item.grade, config: config),
                                    isUnseen: !item.seen,
                                    isImproved: item.grade.isImproved,
                                    isImprovement: item.grade.isImprovement,
                                    size: 36
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.subjectShortName.isEmpty ? item.subjectName : item.subjectShortName)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text(changeStatusLabel(item))
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(item.grade.isImproved || item.grade.isImprovement ? .purple : accent)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .higCard(cornerRadius: 14)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func filterBar(allCount: Int, changedSubjectsCount: Int, accent: Color) -> some View {
        HStack(spacing: 8) {
            filterPill(
                title: "Wszystkie (\(allCount))",
                isSelected: filterMode == .all,
                tint: accent
            ) {
                withAnimation(.easeInOut(duration: 0.15)) {
                    filterMode = .all
                }
            }

            filterPill(
                title: "Nowe i zmienione (\(changedSubjectsCount))",
                isSelected: filterMode == .newAndChanged,
                tint: .purple
            ) {
                withAnimation(.easeInOut(duration: 0.15)) {
                    filterMode = .newAndChanged
                }
            }

            Spacer()

            Text(appState.settings.gradesOrderMode == .subjectAscending ? "A–Z" : appState.settings.gradesOrderMode.displayName)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private func filterPill(title: String, isSelected: Bool, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    Capsule().fill(isSelected ? tint : AppTheme.cardBackground)
                )
                .overlay(
                    Capsule().stroke(isSelected ? Color.clear : AppTheme.subtleBorder, lineWidth: 0.75)
                )
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func changeStatusLabel(_ item: GradeFull) -> String {
        if item.grade.isImprovement { return "Poprawa" }
        if item.grade.isImproved { return "Poprawiona" }
        return !item.seen ? "Nowa ocena" : SchoolDate.formatShortDatePL(item.grade.addedDate)
    }

    private func visibleNewOrChangedGrades(from grades: [GradeFull]) -> [GradeFull] {
        grades
            .filter { item in
                let inSem = selectedSemester == .fullYear || item.grade.semester == selectedSemester.rawValue
                let isNotable = !item.seen || item.grade.isImproved || item.grade.isImprovement
                return inSem && isNotable
            }
            .sorted { $0.grade.addedDate > $1.grade.addedDate }
    }

    private func filteredSummaries(
        from summaries: [SubjectGradesSummary],
        forceOnlyNewOrChanged: Bool = false
    ) -> [SubjectGradesSummary] {
        let onlyChanged = forceOnlyNewOrChanged || (filterMode == .newAndChanged)
        guard onlyChanged else { return summaries }
        return summaries.filter { summary in
            let semGrades: [GradeFull] = {
                switch selectedSemester {
                case .first: return summary.semesters.first { $0.number == 1 }?.grades ?? []
                case .second: return summary.semesters.first { $0.number == 2 }?.grades ?? []
                case .fullYear: return summary.semesters.flatMap(\.grades)
                }
            }()
            return summary.hasUnseen || semGrades.contains { !$0.seen || $0.grade.isImproved || $0.grade.isImprovement }
        }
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
        markSeenTrigger += 1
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
    let onlyNewOrChanged: Bool
    let config: GradesConfig
    let gradesManager: GradesManager
    let accentColor: Color
    let isExpanded: Bool
    let onToggleExpand: () -> Void
    let onSelectGrade: (GradeFull) -> Void

    var body: some View {
        let sem1 = summary.semesters.first { $0.number == 1 }
        let sem2 = summary.semesters.first { $0.number == 2 }
        let baseGrades: [GradeFull] = {
            switch scope {
            case 1: return sem1?.grades ?? []
            case 2: return sem2?.grades ?? []
            default: return (sem2?.grades ?? []) + (sem1?.grades ?? [])
            }
        }()
        let displayedGrades = onlyNewOrChanged
            ? baseGrades.filter { !$0.seen || $0.grade.isImproved || $0.grade.isImprovement }
            : baseGrades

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

        let changedCount = baseGrades.filter { $0.grade.isImproved || $0.grade.isImprovement }.count

        VStack(alignment: .leading, spacing: 12) {
            Button(action: onToggleExpand) {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Color(argbHex: summary.subject.color).gradient)
                        .frame(width: 5, height: 34)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(summary.subject.longName)
                                .font(.headline)
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                            if summary.hasUnseen {
                                UnreadDotView()
                            }
                        }

                        HStack(spacing: 8) {
                            Text("Ocen: \(baseGrades.count)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if let arithmeticAvg, config.averageMode == .weighted {
                                Text("• arytm. \(String(format: "%.2f", arithmeticAvg))")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.tertiary)
                            }
                            if changedCount > 0 {
                                Text("• zm. \(changedCount)")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.purple)
                            }
                        }
                    }

                    Spacer()

                    if let primaryAvg {
                        let avgColor = AppTheme.gradeColor(forAverage: primaryAvg)
                        Text(String(format: "%.2f", primaryAvg))
                            .font(.subheadline.bold().monospacedDigit())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(avgColor.opacity(0.14), in: Capsule())
                            .foregroundStyle(avgColor)
                    } else if let pct = summary.averages.pointAvgPercent {
                        Text(String(format: "%.0f%%", pct))
                            .font(.subheadline.bold().monospacedDigit())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(accentColor.opacity(0.14), in: Capsule())
                            .foregroundStyle(accentColor)
                    }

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
                        .opacity(0.85)
                    }

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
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
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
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
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(accentColor.opacity(0.14), in: Capsule())
                                    .foregroundStyle(accentColor)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if displayedGrades.isEmpty {
                    Text(onlyNewOrChanged ? "Brak nowych ani zmienionych ocen" : "Brak ocen cząstkowych w wybranym okresie")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                } else {
                    let columns = [GridItem(.adaptive(minimum: 46), spacing: 10)]
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                        ForEach(displayedGrades) { item in
                            Button {
                                onSelectGrade(item)
                            } label: {
                                GradeBadgeView(
                                    name: item.grade.name,
                                    colorHex: gradesManager.colorHex(for: item.grade, config: config),
                                    isUnseen: !item.seen,
                                    isImproved: item.grade.isImproved,
                                    isImprovement: item.grade.isImprovement,
                                    weight: item.grade.weight > 0 ? item.grade.weight : nil,
                                    size: 42
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
        .padding(16)
        .higCard()
    }
}
