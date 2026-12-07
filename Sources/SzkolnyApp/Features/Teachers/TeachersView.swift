// szkolny-ios/Sources/SzkolnyApp/Features/Teachers/TeachersView.swift

import SwiftUI
import SzkolnyCore

public struct TeachersView: View {
    @Environment(AppState.self) private var appState

    @State private var teachers: [TeacherRecord] = []
    @State private var subjectsMap: [Int64: SubjectRecord] = [:]
    @State private var absencesByTeacher: [Int64: [TeacherAbsenceRecord]] = [:]
    @State private var searchText: String = ""
    @State private var composeTarget: TeacherRecord?

    public init() {}

    public var body: some View {
        Group {
            if filteredTeachers.isEmpty {
                EmptyStateView(
                    systemImage: "person.2.slash",
                    title: searchText.isEmpty ? "Brak nauczycieli" : "Brak wyników",
                    subtitle: searchText.isEmpty
                        ? "Lista nauczycieli pojawi się po synchronizacji danych szkoły."
                        : "Nie znaleziono nauczyciela pasującego do zapytania."
                )
            } else {
                List(filteredTeachers) { teacher in
                    teacherRow(teacher)
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Nauczyciele")
        .searchable(text: $searchText, prompt: "Szukaj nauczyciela lub przedmiotu...")
        .sheet(item: $composeTarget) { teacher in
            MessageComposeView(initialRecipients: [teacher])
        }
        .refreshable {
            await appState.syncActiveProfile(features: [.teachers, .subjects])
            reloadData()
        }
        .onAppear {
            reloadData()
        }
        .onChange(of: appState.dataVersion) { _, _ in
            reloadData()
        }
        .onChange(of: appState.activeProfile?.id) { _, _ in
            reloadData()
        }
    }

    private func teacherRow(_ teacher: TeacherRecord) -> some View {
        let roles = teacher.roleDescriptions(subjects: subjectsMap)
        let activeAbsences = activeAbsencesFor(teacher.id)

        return HStack(alignment: .center, spacing: 12) {
            ProfileAvatarView(name: teacher.fullName, size: 42)

            VStack(alignment: .leading, spacing: 4) {
                Text(teacher.fullName)
                    .font(.headline)

                if !roles.isEmpty {
                    Text(roles.joined(separator: " • "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                ForEach(activeAbsences) { absence in
                    let fromDate = SchoolDate(value: absence.dateFrom).shortFormattedPL
                    let toDate = SchoolDate(value: absence.dateTo).shortFormattedPL
                    let label = fromDate == toDate
                        ? "Nieobecny \(fromDate)"
                        : "Nieobecny \(fromDate)–\(toDate)"
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.triangle.fill")
                        Text(label)
                        if let name = absence.name, !name.isEmpty {
                            Text("(\(name))")
                        }
                    }
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.orange.opacity(0.16), in: Capsule())
                    .foregroundStyle(.orange)
                }
            }

            Spacer(minLength: 8)

            Button {
                composeTarget = teacher
            } label: {
                Label("Wyślij wiadomość", systemImage: "envelope")
                    .labelStyle(.iconOnly)
                    .padding(8)
                    .background(
                        AppTheme.accentColor(for: appState.settings.colorTheme).opacity(0.12),
                        in: Circle()
                    )
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Wyślij wiadomość do \(teacher.fullName)")
        }
        .padding(.vertical, 4)
    }

    private var filteredTeachers: [TeacherRecord] {
        let staff = teachers.filter { teacher in
            !teacher.isType(TeacherRecord.typeStudent) && !teacher.isType(TeacherRecord.typeParent)
        }
        let base = staff.isEmpty ? teachers : staff
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return base }
        return base.filter { teacher in
            if teacher.fullName.localizedCaseInsensitiveContains(query) { return true }
            if teacher.roleDescriptions(subjects: subjectsMap).joined(separator: " ").localizedCaseInsensitiveContains(query) {
                return true
            }
            return false
        }
    }

    private func activeAbsencesFor(_ teacherId: Int64) -> [TeacherAbsenceRecord] {
        let today = SchoolDate.today().value
        return (absencesByTeacher[teacherId] ?? []).filter { absence in
            today >= absence.dateFrom && today <= absence.dateTo
        }
    }

    private func reloadData() {
        guard let profileId = appState.activeProfile?.id else {
            teachers = []
            subjectsMap = [:]
            absencesByTeacher = [:]
            return
        }
        teachers = (try? appState.schoolMetaRepo.teachers(profileId: profileId)) ?? []
        subjectsMap = (try? appState.schoolMetaRepo.subjectsMap(profileId: profileId)) ?? [:]
        let absences = (try? appState.schoolMetaRepo.teacherAbsences(profileId: profileId)) ?? []
        absencesByTeacher = Dictionary(grouping: absences, by: \.teacherId)
    }
}
