// szkolny-ios/Sources/SzkolnyApp/Features/Teachers/TeachersView.swift

import SwiftUI
import UIKit
import SzkolnyCore

public struct TeachersView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    @State private var teachers: [TeacherRecord] = []
    @State private var subjectsMap: [Int64: SubjectRecord] = [:]
    @State private var absencesByTeacher: [Int64: [TeacherAbsenceRecord]] = [:]
    @State private var searchText: String = ""
    @State private var composeTarget: TeacherRecord?

    public init() {}

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        Group {
            if filteredTeachers.isEmpty {
                ScrollView {
                    EmptyStateView(
                        systemImage: "person.2.slash",
                        title: searchText.isEmpty ? "Brak nauczycieli" : "Brak wyników",
                        subtitle: searchText.isEmpty
                            ? "Lista nauczycieli pojawi się po synchronizacji danych szkoły."
                            : "Nie znaleziono nauczyciela pasującego do zapytania."
                    )
                    .padding(.top, 48)
                }
                .refreshable {
                    await appState.syncActiveProfile(features: [.teachers, .subjects])
                    reloadData()
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(filteredTeachers) { teacher in
                            szkolnyTeacherRow(teacher, palette: palette)
                            Divider()
                                .overlay(palette.outlineVariant.opacity(0.45))
                                .padding(.leading, 72)
                        }
                    }
                    .padding(.bottom, 24)
                }
                .refreshable {
                    await appState.syncActiveProfile(features: [.teachers, .subjects])
                    reloadData()
                }
            }
        }
        .background(palette.background)
        .navigationTitle("Nauczyciele")
        .searchable(text: $searchText, prompt: "Szukaj nauczyciela lub przedmiotu...")
        .sheet(item: $composeTarget) { teacher in
            MessageComposeView(initialRecipients: [teacher])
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

    /// Exact SwiftUI port of `szkolny-android/res/layout/teacher_item.xml`.
    private func szkolnyTeacherRow(_ teacher: TeacherRecord, palette: SzkolnyPalette) -> some View {
        let roles = teacher.roleDescriptions(subjects: subjectsMap)
        let activeAbsences = activeAbsencesFor(teacher.id)

        return HStack(alignment: .center, spacing: 12) {
            ProfileAvatarView(name: teacher.fullName, size: 46)

            VStack(alignment: .leading, spacing: 3) {
                Text(teacher.fullName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.primary)
                    .lineLimit(1)

                if !roles.isEmpty {
                    Text(roles.joined(separator: " • "))
                        .font(.caption)
                        .foregroundStyle(palette.onSurfaceVariant)
                        .lineLimit(2)
                }

                ForEach(activeAbsences) { absence in
                    let fromDate = SchoolDate(value: absence.dateFrom).shortFormattedPL
                    let toDate = SchoolDate(value: absence.dateTo).shortFormattedPL
                    let label = fromDate == toDate
                        ? "Nieobecny \(fromDate)"
                        : "Nieobecny \(fromDate)–\(toDate)"
                    Text(absence.name.map { "\(label) (\($0))" } ?? label)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.onErrorContainer)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(palette.errorContainer, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                composeTarget = teacher
            } label: {
                Image(systemName: "envelope")
                    .font(.body)
                    .foregroundStyle(palette.onSurfaceVariant)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Wyślij wiadomość do \(teacher.fullName)")

            Button {
                UIPasteboard.general.string = teacher.fullName
            } label: {
                Image(systemName: "doc.on.doc")
                    .font(.subheadline)
                    .foregroundStyle(palette.onSurfaceVariant)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Kopiuj imię i nazwisko")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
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
