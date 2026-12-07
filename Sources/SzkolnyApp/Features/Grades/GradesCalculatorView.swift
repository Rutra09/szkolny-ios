// szkolny-ios/Sources/SzkolnyApp/Features/Grades/GradesCalculatorView.swift

import SwiftUI
import SzkolnyCore

public struct GradesCalculatorView: View {
    @Environment(AppState.self) private var appState

    private enum SemesterChoice: Int, CaseIterable, Identifiable {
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

    private struct HypotheticalGrade: Identifiable, Hashable {
        let id = UUID()
        let subjectId: Int64
        let semester: Int
        let name: String
        let weight: Float
    }

    private let quickGradeNames = ["1", "2", "2+", "3", "3+", "4", "4+", "5", "5+", "6"]
    private let allGradeNames = [
        "1-", "1", "1+", "2-", "2", "2+", "3-", "3", "3+",
        "4-", "4", "4+", "5-", "5", "5+", "6-", "6", "6+"
    ]

    @State private var realGrades: [GradeFull] = []
    @State private var subjects: [SubjectRecord] = []
    @State private var selectedSubjectId: Int64 = 0
    @State private var selectedSemester: SemesterChoice = .first
    @State private var hypotheticalGrades: [HypotheticalGrade] = []

    @State private var customGradeName: String = "5"
    @State private var customWeight: Double = 1.0
    @State private var hasInitialized = false

    public init() {}

    public var body: some View {
        let config = appState.settings.gradesConfig
        let profileId = appState.activeProfile?.id ?? 1
        let fakeRecords: [GradeFull] = hypotheticalGrades.enumerated().map { idx, item in
            let subj = subjects.first { $0.id == item.subjectId }
            let val = appState.gradesManager.getGradeValue(forName: item.name)
            let rec = GradeRecord(
                profileId: profileId,
                id: -100_000 - Int64(idx),
                name: item.name,
                type: GradeRecord.typeNormal,
                value: val,
                weight: item.weight,
                color: 0,
                category: "Symulacja",
                description: "Ocena hipotetyczna",
                semester: item.semester,
                teacherId: -1,
                subjectId: item.subjectId
            )
            return GradeFull(
                grade: rec,
                subjectName: subj?.longName ?? "Przedmiot",
                subjectShortName: subj?.shortName ?? "",
                teacherName: "",
                seen: true
            )
        }

        let realBuilt = appState.gradesManager.buildSummaries(
            grades: realGrades,
            subjects: subjects,
            config: config
        )
        let simulatedBuilt = appState.gradesManager.buildSummaries(
            grades: realGrades + fakeRecords,
            subjects: subjects,
            config: config
        )

        let realSubjectSummary = realBuilt.subjects.first { $0.subject.id == selectedSubjectId }
        let simSubjectSummary = simulatedBuilt.subjects.first { $0.subject.id == selectedSubjectId }

        let realSubjAvg = subjectAverage(summary: realSubjectSummary)
        let simSubjAvg = subjectAverage(summary: simSubjectSummary)
        let realOverall = overallAverage(summaries: realBuilt.subjects, yearAvg: realBuilt.yearAverages)
        let simOverall = overallAverage(summaries: simulatedBuilt.subjects, yearAvg: simulatedBuilt.yearAverages)

        let currentRealGrades = filteredGrades(from: realSubjectSummary)
        let currentHypoGrades = hypotheticalGrades.filter { item in
            item.subjectId == selectedSubjectId &&
            (selectedSemester == .fullYear || item.semester == selectedSemester.rawValue)
        }

        ScrollView {
            VStack(spacing: 16) {
                comparisonHeaderCard(
                    realSubj: realSubjAvg,
                    simSubj: simSubjAvg,
                    realOverall: realOverall,
                    simOverall: simOverall
                )

                CardSectionView(title: "Parametry symulacji", systemImage: "slider.horizontal.3") {
                    VStack(spacing: 12) {
                        if !subjects.isEmpty {
                            HStack {
                                Text("Przedmiot")
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Picker("Przedmiot", selection: $selectedSubjectId) {
                                    ForEach(subjects) { subject in
                                        Text(subject.longName).tag(subject.id)
                                    }
                                }
                                .pickerStyle(.menu)
                            }
                        }

                        Picker("Okres", selection: $selectedSemester) {
                            ForEach(SemesterChoice.allCases) { sem in
                                Text(sem.title).tag(sem)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                CardSectionView(title: "Dodaj ocenę „Co jeśli?”", systemImage: "plus.circle.fill") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Waga oceny: \(String(format: "%.1f", customWeight))")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Stepper("", value: $customWeight, in: 0.5...10.0, step: 0.5)
                                .labelsHidden()
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(quickGradeNames, id: \.self) { name in
                                    Button {
                                        addHypothetical(name: name)
                                    } label: {
                                        Text(name)
                                            .font(.subheadline.bold())
                                            .frame(width: 40, height: 38)
                                            .background(
                                                AppTheme.accentColor(for: appState.settings.colorTheme).opacity(0.14),
                                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            )
                                            .foregroundStyle(AppTheme.accentColor(for: appState.settings.colorTheme))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(selectedSubjectId == 0)
                                }
                            }
                        }

                        Divider()

                        HStack {
                            Picker("Ocena", selection: $customGradeName) {
                                ForEach(allGradeNames, id: \.self) { name in
                                    Text(name).tag(name)
                                }
                            }
                            .pickerStyle(.menu)

                            Spacer()

                            Button {
                                addHypothetical(name: customGradeName)
                            } label: {
                                Label("Dodaj \(customGradeName)", systemImage: "plus")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(AppTheme.accentColor(for: appState.settings.colorTheme))
                            .disabled(selectedSubjectId == 0)
                        }
                    }
                }

                CardSectionView(title: "Oceny w symulacji (\(currentHypoGrades.count))", systemImage: "sparkles") {
                    if currentHypoGrades.isEmpty {
                        Text("Kliknij dowolną ocenę powyżej, aby sprawdzić jak wpłynie na średnią.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        VStack(spacing: 8) {
                            ForEach(currentHypoGrades) { item in
                                HStack {
                                    Text(item.name)
                                        .font(.headline.bold())
                                        .frame(width: 36, height: 32)
                                        .background(Color.purple.opacity(0.15), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                        .foregroundStyle(.purple)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Waga \(String(format: "%.1f", item.weight))")
                                            .font(.subheadline)
                                        Text("Okres \(item.semester)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    Button(role: .destructive) {
                                        hypotheticalGrades.removeAll { $0.id == item.id }
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(.borderless)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }

                CardSectionView(title: "Aktualne oceny z przedmiotu (\(currentRealGrades.count))", systemImage: "list.bullet.rectangle") {
                    if currentRealGrades.isEmpty {
                        Text("Brak prawdziwych ocen w wybranym okresie.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        let columns = [GridItem(.adaptive(minimum: 42), spacing: 8)]
                        LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                            ForEach(currentRealGrades) { item in
                                GradeBadgeView(
                                    name: item.grade.name,
                                    colorHex: appState.gradesManager.colorHex(for: item.grade, config: config),
                                    isUnseen: !item.seen,
                                    isImproved: item.grade.isImproved,
                                    size: 38
                                )
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Kalkulator średniej")
        .toolbar {
            if !hypotheticalGrades.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Wyczyść") {
                        hypotheticalGrades.removeAll()
                    }
                }
            }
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

    private func comparisonHeaderCard(
        realSubj: Float?,
        simSubj: Float?,
        realOverall: Float?,
        simOverall: Float?
    ) -> some View {
        let accent = AppTheme.accentColor(for: appState.settings.colorTheme)

        return VStack(spacing: 12) {
            HStack(spacing: 12) {
                metricColumn(title: "Przedmiot (teraz)", value: realSubj, color: .secondary)
                Image(systemName: "arrow.right")
                    .foregroundStyle(.secondary)
                metricColumn(title: "Przedmiot (symulacja)", value: simSubj, color: accent, deltaFrom: realSubj)
            }

            Divider()

            HStack(spacing: 12) {
                metricColumn(title: "Ogólna (teraz)", value: realOverall, color: .secondary)
                Image(systemName: "arrow.right")
                    .foregroundStyle(.secondary)
                metricColumn(title: "Ogólna (symulacja)", value: simOverall, color: accent, deltaFrom: realOverall)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func metricColumn(title: String, value: Float?, color: Color, deltaFrom: Float? = nil) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value.map { String(format: "%.2f", $0) } ?? "—")
                    .font(.title2.bold().monospacedDigit())
                    .foregroundStyle(color)

                if let value, let deltaFrom {
                    let diff = value - deltaFrom
                    if abs(diff) >= 0.005 {
                        Text(String(format: "%+.2f", diff))
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(diff >= 0 ? .green : .red)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func addHypothetical(name: String) {
        guard selectedSubjectId != 0 else { return }
        let targetSemester: Int = {
            if selectedSemester == .fullYear {
                return appState.activeProfile?.currentSemester ?? 2
            }
            return selectedSemester.rawValue
        }()
        hypotheticalGrades.append(
            HypotheticalGrade(
                subjectId: selectedSubjectId,
                semester: targetSemester,
                name: name,
                weight: Float(customWeight)
            )
        )
    }

    private func subjectAverage(summary: SubjectGradesSummary?) -> Float? {
        guard let summary else { return nil }
        switch selectedSemester {
        case .first:
            return summary.semesters.first { $0.number == 1 }?.averages.normalAvg
        case .second:
            return summary.semesters.first { $0.number == 2 }?.averages.normalAvg
        case .fullYear:
            return summary.averages.normalAvg
        }
    }

    private func overallAverage(summaries: [SubjectGradesSummary], yearAvg: GradesAverages) -> Float? {
        if selectedSemester == .fullYear {
            return yearAvg.normalAvg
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

    private func filteredGrades(from summary: SubjectGradesSummary?) -> [GradeFull] {
        guard let summary else { return [] }
        switch selectedSemester {
        case .first: return summary.semesters.first { $0.number == 1 }?.grades ?? []
        case .second: return summary.semesters.first { $0.number == 2 }?.grades ?? []
        case .fullYear: return summary.semesters.flatMap { $0.grades }
        }
    }

    private func loadData() {
        guard let profile = appState.activeProfile else {
            realGrades = []
            subjects = []
            selectedSubjectId = 0
            return
        }
        realGrades = (try? appState.gradeRepo.grades(profileId: profile.id)) ?? []
        subjects = (try? appState.gradeRepo.subjects(profileId: profile.id)) ?? []
        if selectedSubjectId == 0 || !subjects.contains(where: { $0.id == selectedSubjectId }) {
            selectedSubjectId = subjects.first?.id ?? 0
        }
    }
}
