// szkolny-ios/Sources/SzkolnyApp/Features/Grades/GradesView.swift

import SwiftUI
import SzkolnyCore

public struct GradesView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    private enum GradeFilterMode: Int, CaseIterable, Identifiable {
        case all = 0
        case newAndChanged = 1

        var id: Int { rawValue }
    }

    @State private var filterMode: GradeFilterMode = .all
    @State private var allGrades: [GradeFull] = []
    @State private var subjects: [SubjectRecord] = []
    @State private var expandedSubjects: Set<Int64> = []
    @State private var collapsedSemesters: Set<String> = []
    @State private var selectedGrade: GradeFull?
    @State private var markSeenTrigger = 0

    public init() {}

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        let config = appState.settings.gradesConfig
        let built = appState.gradesManager.buildSummaries(
            grades: allGrades,
            subjects: subjects,
            config: config
        )
        let summaries = filteredSummaries(from: built.subjects)
        let unseenTotal = allGrades.filter { !$0.seen }.count
        let changedSubjectsCount = filteredSummaries(from: built.subjects, forceOnlyNewOrChanged: true).count

        ScrollView {
            LazyVStack(spacing: 0) {
                if unseenTotal > 0 || changedSubjectsCount > 0 {
                    filterChipsStrip(
                        allCount: built.subjects.count,
                        changedCount: changedSubjectsCount,
                        palette: palette
                    )
                }

                if summaries.isEmpty {
                    EmptyStateView(
                        systemImage: filterMode == .newAndChanged ? "sparkles" : "5.square",
                        title: filterMode == .newAndChanged ? "Brak nowych lub zmienionych ocen" : "Brak ocen",
                        subtitle: filterMode == .newAndChanged
                            ? "Nie ma obecnie nieprzeczytanych ani poprawionych ocen."
                            : "Nie znaleziono jeszcze żadnych ocen dla tego profilu."
                    )
                    .padding(.top, 48)
                } else {
                    ForEach(summaries) { summary in
                        let isSubjectExpanded = expandedSubjects.contains(summary.id) || filterMode == .newAndChanged
                        SzkolnyGradesSubjectRow(
                            summary: summary,
                            onlyNewOrChanged: filterMode == .newAndChanged,
                            config: config,
                            gradesManager: appState.gradesManager,
                            palette: palette,
                            isExpanded: isSubjectExpanded,
                            isSemesterExpanded: { semNum in
                                !collapsedSemesters.contains("\(summary.id)-\(semNum)")
                            },
                            onToggleSubject: {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    if expandedSubjects.contains(summary.id) {
                                        expandedSubjects.remove(summary.id)
                                    } else {
                                        expandedSubjects.insert(summary.id)
                                    }
                                }
                            },
                            onToggleSemester: { semNum in
                                let key = "\(summary.id)-\(semNum)"
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    if collapsedSemesters.contains(key) {
                                        collapsedSemesters.remove(key)
                                    } else {
                                        collapsedSemesters.insert(key)
                                    }
                                }
                            },
                            onSelectGrade: { grade in
                                selectedGrade = grade
                            }
                        )

                        Divider()
                            .overlay(palette.outlineVariant.opacity(0.5))
                    }

                    // Bottom Statistics Section (`grades_item_stats.xml`)
                    SzkolnyGradesStatsSection(
                        summaries: built.subjects,
                        yearAverages: built.yearAverages,
                        palette: palette
                    )
                }
            }
            .padding(.bottom, 24)
        }
        .background(palette.background)
        .navigationTitle("Oceny")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                NavigationLink {
                    GradesCalculatorView()
                } label: {
                    Image(systemName: "function")
                }
                .accessibilityLabel("Kalkulator średniej")

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        if expandedSubjects.count >= summaries.count {
                            expandedSubjects.removeAll()
                        } else {
                            expandedSubjects = Set(built.subjects.map(\.id))
                        }
                    }
                } label: {
                    Image(systemName: expandedSubjects.count >= summaries.count ? "chevron.up.circle" : "chevron.down.circle")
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
                        Image(systemName: "eye")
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
            loadData()
        }
        .onChange(of: appState.dataVersion) { _, _ in
            loadData()
        }
        .onChange(of: appState.activeProfile?.id) { _, _ in
            loadData()
        }
    }

    private func filterChipsStrip(allCount: Int, changedCount: Int, palette: SzkolnyPalette) -> some View {
        HStack(spacing: 8) {
            filterChip(
                title: "Wszystkie (\(allCount))",
                isSelected: filterMode == .all,
                palette: palette
            ) {
                withAnimation(.easeInOut(duration: 0.15)) { filterMode = .all }
            }

            filterChip(
                title: "Nowe i zmienione (\(changedCount))",
                isSelected: filterMode == .newAndChanged,
                palette: palette
            ) {
                withAnimation(.easeInOut(duration: 0.15)) { filterMode = .newAndChanged }
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(palette.surfaceContainerLow)
    }

    private func filterChip(title: String, isSelected: Bool, palette: SzkolnyPalette, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(isSelected ? palette.onSecondaryContainer : palette.onSurfaceVariant)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected ? palette.secondaryContainer : Color.clear,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(isSelected ? Color.clear : palette.outline.opacity(0.6), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func filteredSummaries(
        from summaries: [SubjectGradesSummary],
        forceOnlyNewOrChanged: Bool = false
    ) -> [SubjectGradesSummary] {
        let onlyChanged = forceOnlyNewOrChanged || (filterMode == .newAndChanged)
        guard onlyChanged else { return summaries }
        return summaries.filter { summary in
            let allSubjGrades = summary.semesters.flatMap(\.grades)
            return summary.hasUnseen || allSubjGrades.contains { !$0.seen || $0.grade.isImproved || $0.grade.isImprovement }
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
    }
}

// MARK: - Subject Accordion Row (`grades_item_subject.xml` + `grades_item_semester.xml` + `grades_item_grade.xml`)

private struct SzkolnyGradesSubjectRow: View {
    let summary: SubjectGradesSummary
    let onlyNewOrChanged: Bool
    let config: GradesConfig
    let gradesManager: GradesManager
    let palette: SzkolnyPalette
    let isExpanded: Bool
    let isSemesterExpanded: (Int) -> Bool
    let onToggleSubject: () -> Void
    let onToggleSemester: (Int) -> Void
    let onSelectGrade: (GradeFull) -> Void

    var body: some View {
        let allGrades = summary.semesters.flatMap(\.grades)
        let previewGrades = onlyNewOrChanged
            ? allGrades.filter { !$0.seen || $0.grade.isImproved || $0.grade.isImprovement }
            : allGrades
        let visibleSemesters = summary.semesters.filter { sem in
            !sem.grades.isEmpty || sem.proposedGrade != nil || sem.finalGrade != nil
        }

        VStack(alignment: .leading, spacing: 0) {
            // Subject Header (`grades_item_subject.xml`)
            Button(action: onToggleSubject) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 8) {
                        Text(summary.subject.longName)
                            .font(.body.weight(.medium))
                            .foregroundStyle(palette.onSurface)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if summary.hasUnseen {
                            UnreadDotView(size: 11)
                        }

                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.subheadline)
                            .foregroundStyle(palette.onSurfaceVariant)
                    }

                    if !isExpanded {
                        // Collapsed preview: horizontal row of compact GradeView chips + final/proposed
                        HStack(spacing: 5) {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 5) {
                                    ForEach(previewGrades) { item in
                                        SzkolnyGradeChip(
                                            text: item.grade.name,
                                            colorHex: gradesManager.colorHex(for: item.grade, config: config),
                                            isProposed: false,
                                            isImproved: item.grade.isImproved,
                                            style: .compact
                                        )
                                    }
                                    if let proposed = summary.yearProposed ?? summary.semesters.last?.proposedGrade {
                                        SzkolnyGradeChip(
                                            text: proposed.grade.name,
                                            colorHex: gradesManager.colorHex(for: proposed.grade, config: config),
                                            isProposed: true,
                                            isImproved: false,
                                            style: .compact
                                        )
                                    }
                                    if let finalG = summary.yearFinal ?? summary.semesters.last?.finalGrade {
                                        SzkolnyGradeChip(
                                            text: finalG.grade.name,
                                            colorHex: gradesManager.colorHex(for: finalG.grade, config: config),
                                            isProposed: false,
                                            isImproved: false,
                                            style: .compact
                                        )
                                    }
                                }
                            }

                            if let avg = summary.averages.normalAvg {
                                Text(String(format: "%.2f", avg).replacingOccurrences(of: ".", with: ","))
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(palette.onSurfaceVariant)
                            }
                        }
                    } else {
                        // Expanded year summary text (`yearSummary`)
                        Text(yearSummaryText(totalCount: allGrades.count))
                            .font(.caption)
                            .foregroundStyle(palette.onSurfaceVariant)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // Expanded Semesters & Grades
            if isExpanded {
                ForEach(visibleSemesters) { sem in
                    let semGrades = onlyNewOrChanged
                        ? sem.grades.filter { !$0.seen || $0.grade.isImproved || $0.grade.isImprovement }
                        : sem.grades
                    let semOpen = isSemesterExpanded(sem.number) || onlyNewOrChanged
                    let semHasUnseen = sem.grades.contains { !$0.seen }

                    // Semester header (`grades_item_semester.xml`)
                    HStack(spacing: 8) {
                        Button {
                            onToggleSemester(sem.number)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: semOpen ? "chevron.down" : "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(palette.onSurfaceVariant)
                                    .frame(width: 18)

                                Text("Semestr \(sem.number)")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.primary)

                                Spacer(minLength: 4)

                                if semHasUnseen {
                                    UnreadDotView(size: 10)
                                }

                                if let avg = sem.averages.normalAvg {
                                    Text("średnia: \(String(format: "%.2f", avg).replacingOccurrences(of: ".", with: ","))")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(palette.onSurfaceVariant)
                                } else if let pct = sem.averages.pointAvgPercent {
                                    Text(String(format: "%.1f%%", pct).replacingOccurrences(of: ".", with: ","))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(palette.onSurfaceVariant)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if let proposed = sem.proposedGrade {
                            Button {
                                onSelectGrade(proposed)
                            } label: {
                                SzkolnyGradeChip(
                                    text: proposed.grade.name,
                                    colorHex: gradesManager.colorHex(for: proposed.grade, config: config),
                                    isProposed: true,
                                    style: .compact
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        if let finalG = sem.finalGrade {
                            Button {
                                onSelectGrade(finalG)
                            } label: {
                                SzkolnyGradeChip(
                                    text: finalG.grade.name,
                                    colorHex: gradesManager.colorHex(for: finalG.grade, config: config),
                                    isProposed: false,
                                    style: .compact
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(palette.surfaceContainerLow.opacity(0.75))

                    // Individual grade rows (`grades_item_grade.xml`)
                    if semOpen {
                        ForEach(semGrades) { gradeItem in
                            Button {
                                onSelectGrade(gradeItem)
                            } label: {
                                SzkolnyGradeDetailRow(
                                    item: gradeItem,
                                    colorHex: gradesManager.colorHex(for: gradeItem.grade, config: config),
                                    palette: palette
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func yearSummaryText(totalCount: Int) -> String {
        var parts = ["Cały rok: \(totalCount) \(gradeCountWord(totalCount))"]
        if let avg = summary.averages.normalAvg {
            parts.append("średnia: \(String(format: "%.2f", avg).replacingOccurrences(of: ".", with: ","))")
        } else if let pct = summary.averages.pointAvgPercent {
            parts.append("punkty: \(String(format: "%.1f%%", pct).replacingOccurrences(of: ".", with: ","))")
        }
        return parts.joined(separator: " • ")
    }

    private func gradeCountWord(_ n: Int) -> String {
        if n == 1 { return "ocena" }
        let mod10 = n % 10
        let mod100 = n % 100
        if (2...4).contains(mod10) && !(12...14).contains(mod100) {
            return "oceny"
        }
        return "ocen"
    }
}

/// Exact SwiftUI port of `szkolny-android/res/layout/grades_item_grade.xml`.
private struct SzkolnyGradeDetailRow: View {
    let item: GradeFull
    let colorHex: Int
    let palette: SzkolnyPalette

    var body: some View {
        let descriptionText: String = {
            if let desc = item.grade.description, !desc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return desc
            }
            return item.grade.category ?? "Ocena"
        }()

        let categoryText: String = {
            let base = (item.grade.description?.isEmpty == false) ? (item.grade.category ?? "") : ""
            if item.grade.isImprovement {
                return base.isEmpty ? "Poprawa" : "Poprawa • \(base)"
            }
            return base
        }()

        HStack(alignment: .center, spacing: 10) {
            SzkolnyGradeChip(
                text: item.grade.name,
                colorHex: colorHex,
                isProposed: false,
                isImproved: item.grade.isImproved,
                style: .big(36)
            )

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .center, spacing: 6) {
                    Text(descriptionText)
                        .font(.body)
                        .foregroundStyle(palette.onSurface)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if !item.seen {
                        UnreadDotView(size: 10)
                    }

                    if item.grade.addedDate > 0 {
                        Text(SchoolDate.formatShortDatePL(item.grade.addedDate))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(palette.onSurfaceVariant)
                    }
                }

                HStack(alignment: .center, spacing: 8) {
                    if item.grade.weight > 0 {
                        let wStr = item.grade.weight.truncatingRemainder(dividingBy: 1) == 0
                            ? "waga \(Int(item.grade.weight))"
                            : String(format: "waga %.1f", item.grade.weight)
                        Text(wStr)
                            .font(.caption)
                            .foregroundStyle(palette.onSurfaceVariant)
                    }

                    if !categoryText.isEmpty {
                        Text(categoryText)
                            .font(.caption)
                            .foregroundStyle(palette.onSurfaceVariant)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Spacer(minLength: 0)
                    }

                    if !item.teacherName.isEmpty {
                        Text(item.teacherName)
                            .font(.caption)
                            .foregroundStyle(palette.onSurfaceVariant)
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .contentShape(Rectangle())
    }
}

// MARK: - Bottom Grades Stats Section (`grades_item_stats.xml`)

private struct SzkolnyGradesStatsSection: View {
    let summaries: [SubjectGradesSummary]
    let yearAverages: GradesAverages
    let palette: SzkolnyPalette

    var body: some View {
        let sem1Avg = semesterOverallAverage(semester: 1)
        let sem2Avg = semesterOverallAverage(semester: 2)
        let yearAvg = yearAverages.normalAvg

        VStack(alignment: .leading, spacing: 12) {
            Text("Statystyki")
                .font(.title3.weight(.semibold))
                .foregroundStyle(palette.onSurface)

            Text("Średnie ocen")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.primary)

            HStack(spacing: 8) {
                statBox(title: "Semestr 1", value: sem1Avg, palette: palette)
                statBox(title: "Semestr 2", value: sem2Avg, palette: palette)
                statBox(title: "Cały rok", value: yearAvg, palette: palette)
            }

            Text("Średnie obliczane są na podstawie bieżących ustawień ocen i mogą różnić się od wyliczeń szkoły.")
                .font(.caption)
                .foregroundStyle(palette.onSurfaceVariant)

            Divider()
                .overlay(palette.outlineVariant)
                .padding(.vertical, 4)

            HStack(spacing: 12) {
                Text("Sprawdź jak nowe lub poprawione oceny wpłyną na Twoją średnią.")
                    .font(.caption)
                    .foregroundStyle(palette.onSurfaceVariant)
                    .frame(maxWidth: .infinity, alignment: .leading)

                NavigationLink {
                    GradesCalculatorView()
                } label: {
                    Text("Kalkulator")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(palette.onSecondaryContainer)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(palette.secondaryContainer, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
    }

    private func statBox(title: String, value: Float?, palette: SzkolnyPalette) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(palette.onSecondaryContainer)
                .lineLimit(1)

            Text(value.map { String(format: "%.2f", $0).replacingOccurrences(of: ".", with: ",") } ?? "—")
                .font(.title3.weight(.semibold).monospacedDigit())
                .foregroundStyle(palette.primary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            palette.secondaryContainer,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
    }

    private func semesterOverallAverage(semester: Int) -> Float? {
        var sum: Float = 0
        var count: Float = 0
        for s in summaries {
            let sem = s.semesters.first { $0.number == semester }
            let val = sem?.finalGrade?.grade.value ?? sem?.averages.normalAvg
            if let val, val > 0 {
                sum += val
                count += 1
            }
        }
        return count > 0 ? (sum / count) : nil
    }
}
