// szkolny-ios/Sources/SzkolnyApp/Features/Grades/GradeDetailSheet.swift

import SwiftUI
import SzkolnyCore

public struct GradeDetailSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    public let grade: GradeFull
    public let allGrades: [GradeFull]

    public init(grade: GradeFull, allGrades: [GradeFull] = []) {
        self.grade = grade
        self.allGrades = allGrades
    }

    public var body: some View {
        let g = grade.grade
        let config = appState.settings.gradesConfig
        let colorHex = appState.gradesManager.colorHex(for: g, config: config)
        let effectiveVal = appState.gradesManager.effectiveValue(for: g, config: config)
        let replacementGrade = g.parentId.flatMap { pid in allGrades.first { $0.id == pid } }
        let replacedOriginals = allGrades.filter { $0.grade.parentId == g.id }

        NavigationStack {
            List {
                Section {
                    HStack(spacing: 16) {
                        GradeBadgeView(
                            name: g.name,
                            colorHex: colorHex,
                            isUnseen: false,
                            isImproved: g.isImproved,
                            isImprovement: g.isImprovement,
                            size: 60
                        )

                        VStack(alignment: .leading, spacing: 5) {
                            Text(grade.subjectName)
                                .font(.headline)
                            Text(gradeTypeLabel(for: g.type))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)

                            if g.isImproved || g.isImprovement {
                                Label(
                                    g.isImprovement ? "Ocena poprawkowa" : "Ocena poprawiona",
                                    systemImage: "arrow.triangle.2.circlepath"
                                )
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .background(Color.purple.opacity(0.14), in: Capsule())
                                .foregroundStyle(.purple)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }

                if replacementGrade != nil || !replacedOriginals.isEmpty {
                    Section("Historia zmiany / poprawy") {
                        if let replacementGrade {
                            HStack(spacing: 12) {
                                GradeBadgeView(
                                    name: g.name,
                                    colorHex: colorHex,
                                    isImproved: true,
                                    size: 34
                                )
                                Image(systemName: "arrow.right")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.purple)
                                GradeBadgeView(
                                    name: replacementGrade.grade.name,
                                    colorHex: appState.gradesManager.colorHex(for: replacementGrade.grade, config: config),
                                    isImprovement: true,
                                    size: 34
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Poprawiono na \(replacementGrade.grade.name)")
                                        .font(.subheadline.weight(.semibold))
                                    Text("Poprzednia ocena nie wlicza się do średniej")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }

                        ForEach(replacedOriginals) { old in
                            HStack(spacing: 12) {
                                GradeBadgeView(
                                    name: old.grade.name,
                                    colorHex: appState.gradesManager.colorHex(for: old.grade, config: config),
                                    isImproved: true,
                                    size: 34
                                )
                                Image(systemName: "arrow.right")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.purple)
                                GradeBadgeView(
                                    name: g.name,
                                    colorHex: colorHex,
                                    isImprovement: true,
                                    size: 34
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Poprawia ocenę \(old.grade.name)")
                                        .font(.subheadline.weight(.semibold))
                                    Text("Dodano wcześniej: \(SchoolDate.formatShortDatePL(old.grade.addedDate))")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                Section("Szczegóły oceny") {
                    detailRow(title: "Wartość", value: String(format: "%.2f", g.value), icon: "number")
                    if abs(effectiveVal - g.value) > 0.001 {
                        detailRow(
                            title: "Wartość efektywna (+/−)",
                            value: String(format: "%.2f", effectiveVal),
                            icon: "plusminus"
                        )
                    }
                    detailRow(title: "Waga", value: String(format: "%.2g", g.weight), icon: "scalemass")
                    detailRow(title: "Okres", value: "Okres \(g.semester)", icon: "calendar")

                    if let cat = g.category, !cat.isEmpty {
                        detailRow(title: "Kategoria", value: cat, icon: "tag")
                    }
                    if !grade.teacherName.isEmpty {
                        detailRow(title: "Nauczyciel", value: grade.teacherName, icon: "person")
                    }
                    detailRow(
                        title: "Data dodania",
                        value: SchoolDate.formatTimestampPL(g.addedDate),
                        icon: "clock"
                    )

                    if let maxVal = g.valueMax, maxVal > 0 {
                        detailRow(title: "Maks. punktów", value: String(format: "%.2g", maxVal), icon: "flag")
                    }
                    if let classAvg = g.classAverage, classAvg > 0 {
                        detailRow(title: "Średnia klasy", value: String(format: "%.2f", classAvg), icon: "person.3")
                    }
                }

                if let desc = g.description, !desc.isEmpty {
                    Section("Opis") {
                        Text(desc)
                            .font(.body)
                    }
                }

                if let comment = g.comment, !comment.isEmpty {
                    Section("Komentarz") {
                        Text(comment)
                            .font(.body)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Szczegóły oceny")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zamknij") { dismiss() }
                }
            }
            .onAppear {
                markAsSeenIfNeeded()
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func gradeTypeLabel(for type: Int) -> String {
        switch type {
        case GradeRecord.typeSemester1Proposed: return "Proponowana za 1. okres"
        case GradeRecord.typeSemester1Final: return "Końcowa za 1. okres"
        case GradeRecord.typeSemester2Proposed: return "Proponowana za 2. okres"
        case GradeRecord.typeSemester2Final: return "Końcowa za 2. okres"
        case GradeRecord.typeYearProposed: return "Proponowana roczna"
        case GradeRecord.typeYearFinal: return "Końcowa roczna"
        case GradeRecord.typePointAvg: return "Ocena punktowa (średnia)"
        case GradeRecord.typePointSum: return "Ocena punktowa (suma)"
        case GradeRecord.typeDescriptive, GradeRecord.typeDescriptiveText: return "Ocena opisowa"
        case GradeRecord.typeText: return "Ocena tekstowa"
        default: return "Ocena cząstkowa"
        }
    }

    private func detailRow(title: String, value: String, icon: String) -> some View {
        HStack {
            Label(title, systemImage: icon)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
        }
    }

    private func markAsSeenIfNeeded() {
        guard !grade.seen else { return }
        try? appState.gradeRepo.markGradeSeen(
            profileId: grade.grade.profileId,
            gradeId: grade.grade.id
        )
        appState.refreshBadges()
        appState.notifyDataChanged()
    }
}
