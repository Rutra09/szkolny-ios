// szkolny-ios/Sources/SzkolnyApp/Features/Search/GlobalSearchView.swift

import SwiftUI
import SzkolnyCore

public struct GlobalSearchView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var query: String = ""
    @State private var grades: [GradeFull] = []
    @State private var subjects: [SubjectRecord] = []
    @State private var events: [EventFull] = []
    @State private var homework: [EventFull] = []
    @State private var messages: [MessageFull] = []
    @State private var announcements: [AnnouncementFull] = []
    @State private var notices: [NoticeFull] = []
    @State private var teachers: [TeacherRecord] = []
    @State private var notes: [NoteRecord] = []

    public init() {}

    public var body: some View {
        Group {
            if trimmedQuery.isEmpty {
                EmptyStateView(
                    systemImage: "magnifyingglass",
                    title: "Wyszukiwarka",
                    subtitle: "Wpisz frazę, aby przeszukać oceny, terminarz, zadania, wiadomości, ogłoszenia, uwagi, nauczycieli, przedmioty i notatki."
                )
            } else if totalMatches == 0 {
                EmptyStateView(
                    systemImage: "doc.text.magnifyingglass",
                    title: "Brak wyników",
                    subtitle: "Nic nie pasuje do zapytania „\(trimmedQuery)”."
                )
            } else {
                List {
                    if !matchedGrades.isEmpty {
                        Section("Oceny (\(matchedGrades.count))") {
                            ForEach(matchedGrades) { item in
                                resultRow(
                                    title: "\(item.subjectName): \(item.grade.name)",
                                    subtitle: [item.grade.category, item.grade.description, item.teacherName]
                                        .compactMap { $0 }
                                        .filter { !$0.isEmpty }
                                        .joined(separator: " • "),
                                    icon: NavTarget.grades.systemImage,
                                    target: .grades
                                )
                            }
                        }
                    }

                    if !matchedSubjects.isEmpty {
                        Section("Przedmioty (\(matchedSubjects.count))") {
                            ForEach(matchedSubjects) { subject in
                                resultRow(
                                    title: subject.longName,
                                    subtitle: subject.shortName,
                                    icon: "book.fill",
                                    target: .grades
                                )
                            }
                        }
                    }

                    if !matchedEvents.isEmpty {
                        Section("Wydarzenia (\(matchedEvents.count))") {
                            ForEach(matchedEvents) { item in
                                resultRow(
                                    title: item.event.topic.isEmpty ? item.typeName : item.event.topic,
                                    subtitle: "\(item.event.schoolDate.formattedPL) • \(item.subjectName.isEmpty ? item.typeName : item.subjectName)",
                                    icon: NavTarget.agenda.systemImage,
                                    target: .agenda
                                )
                            }
                        }
                    }

                    if !matchedHomework.isEmpty {
                        Section("Zadania domowe (\(matchedHomework.count))") {
                            ForEach(matchedHomework) { item in
                                resultRow(
                                    title: item.event.topic.isEmpty ? "Zadanie domowe" : item.event.topic,
                                    subtitle: "\(item.event.schoolDate.formattedPL) • \(item.subjectName)",
                                    icon: NavTarget.homework.systemImage,
                                    target: .homework
                                )
                            }
                        }
                    }

                    if !matchedMessages.isEmpty {
                        Section("Wiadomości (\(matchedMessages.count))") {
                            ForEach(matchedMessages) { item in
                                resultRow(
                                    title: item.message.subject.isEmpty ? "(Bez tematu)" : item.message.subject,
                                    subtitle: "\(item.senderName) • \(SchoolDate.formatShortDatePL(item.message.addedDate))",
                                    icon: NavTarget.messages.systemImage,
                                    target: .messages
                                )
                            }
                        }
                    }

                    if !matchedAnnouncements.isEmpty {
                        Section("Ogłoszenia (\(matchedAnnouncements.count))") {
                            ForEach(matchedAnnouncements) { item in
                                resultRow(
                                    title: item.announcement.subject,
                                    subtitle: "\(item.teacherName) • \(SchoolDate.formatShortDatePL(item.announcement.addedDate))",
                                    icon: NavTarget.announcements.systemImage,
                                    target: .announcements
                                )
                            }
                        }
                    }

                    if !matchedNotices.isEmpty {
                        Section("Uwagi (\(matchedNotices.count))") {
                            ForEach(matchedNotices) { item in
                                resultRow(
                                    title: item.notice.text,
                                    subtitle: "\(item.teacherName) • \(SchoolDate.formatShortDatePL(item.notice.addedDate))",
                                    icon: NavTarget.behaviour.systemImage,
                                    target: .behaviour
                                )
                            }
                        }
                    }

                    if !matchedTeachers.isEmpty {
                        Section("Nauczyciele (\(matchedTeachers.count))") {
                            ForEach(matchedTeachers) { teacher in
                                resultRow(
                                    title: teacher.fullName,
                                    subtitle: teacher.roleDescriptions().joined(separator: " • "),
                                    icon: NavTarget.teachers.systemImage,
                                    target: .teachers
                                )
                            }
                        }
                    }

                    if !matchedNotes.isEmpty {
                        Section("Notatki (\(matchedNotes.count))") {
                            ForEach(matchedNotes) { note in
                                resultRow(
                                    title: (note.topic?.isEmpty == false) ? (note.topic ?? "") : "Notatka",
                                    subtitle: note.body,
                                    icon: NavTarget.notes.systemImage,
                                    target: .notes
                                )
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Szukaj")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Szukaj w dzienniku...")
        .onAppear {
            loadAllData()
        }
        .onChange(of: appState.dataVersion) { _, _ in
            loadAllData()
        }
        .onChange(of: appState.activeProfile?.id) { _, _ in
            loadAllData()
        }
    }

    private func resultRow(title: String, subtitle: String, icon: String, target: NavTarget) -> some View {
        Button {
            appState.selectedNavTarget = target
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundStyle(AppTheme.accentColor(for: appState.settings.colorTheme))
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain)
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var matchedGrades: [GradeFull] {
        grades.filter { item in
            item.grade.name.localizedCaseInsensitiveContains(trimmedQuery) ||
            item.subjectName.localizedCaseInsensitiveContains(trimmedQuery) ||
            (item.grade.category?.localizedCaseInsensitiveContains(trimmedQuery) ?? false) ||
            (item.grade.description?.localizedCaseInsensitiveContains(trimmedQuery) ?? false) ||
            (item.grade.comment?.localizedCaseInsensitiveContains(trimmedQuery) ?? false) ||
            item.teacherName.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    private var matchedSubjects: [SubjectRecord] {
        subjects.filter {
            $0.longName.localizedCaseInsensitiveContains(trimmedQuery) ||
            $0.shortName.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    private var matchedEvents: [EventFull] {
        events.filter { item in
            item.event.topic.localizedCaseInsensitiveContains(trimmedQuery) ||
            item.typeName.localizedCaseInsensitiveContains(trimmedQuery) ||
            item.subjectName.localizedCaseInsensitiveContains(trimmedQuery) ||
            item.teacherName.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    private var matchedHomework: [EventFull] {
        homework.filter { item in
            item.event.topic.localizedCaseInsensitiveContains(trimmedQuery) ||
            item.subjectName.localizedCaseInsensitiveContains(trimmedQuery) ||
            item.teacherName.localizedCaseInsensitiveContains(trimmedQuery) ||
            (item.event.homeworkBody.map { TextUtilities.htmlToPlainText($0).localizedCaseInsensitiveContains(trimmedQuery) } ?? false)
        }
    }

    private var matchedMessages: [MessageFull] {
        messages.filter { item in
            item.message.subject.localizedCaseInsensitiveContains(trimmedQuery) ||
            item.senderName.localizedCaseInsensitiveContains(trimmedQuery) ||
            item.recipientSummary.localizedCaseInsensitiveContains(trimmedQuery) ||
            (item.message.body.map { TextUtilities.htmlToPlainText($0).localizedCaseInsensitiveContains(trimmedQuery) } ?? false)
        }
    }

    private var matchedAnnouncements: [AnnouncementFull] {
        announcements.filter { item in
            item.announcement.subject.localizedCaseInsensitiveContains(trimmedQuery) ||
            item.teacherName.localizedCaseInsensitiveContains(trimmedQuery) ||
            (item.announcement.text.map { TextUtilities.htmlToPlainText($0).localizedCaseInsensitiveContains(trimmedQuery) } ?? false)
        }
    }

    private var matchedNotices: [NoticeFull] {
        notices.filter { item in
            item.notice.text.localizedCaseInsensitiveContains(trimmedQuery) ||
            (item.notice.category?.localizedCaseInsensitiveContains(trimmedQuery) ?? false) ||
            item.teacherName.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    private var matchedTeachers: [TeacherRecord] {
        teachers.filter { teacher in
            teacher.fullName.localizedCaseInsensitiveContains(trimmedQuery) ||
            teacher.roleDescriptions().joined(separator: " ").localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    private var matchedNotes: [NoteRecord] {
        notes.filter { note in
            (note.topic?.localizedCaseInsensitiveContains(trimmedQuery) ?? false) ||
            note.body.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    private var totalMatches: Int {
        matchedGrades.count + matchedSubjects.count + matchedEvents.count +
        matchedHomework.count + matchedMessages.count + matchedAnnouncements.count +
        matchedNotices.count + matchedTeachers.count + matchedNotes.count
    }

    private func loadAllData() {
        guard let profileId = appState.activeProfile?.id else {
            grades = []
            subjects = []
            events = []
            homework = []
            messages = []
            announcements = []
            notices = []
            teachers = []
            notes = []
            return
        }
        grades = (try? appState.gradeRepo.grades(profileId: profileId)) ?? []
        subjects = (try? appState.gradeRepo.subjects(profileId: profileId)) ?? []
        events = (try? appState.agendaRepo.events(profileId: profileId, onlyHomework: false)) ?? []
        homework = (try? appState.agendaRepo.events(profileId: profileId, onlyHomework: true)) ?? []
        messages = (try? appState.messageRepo.messages(profileId: profileId)) ?? []
        announcements = (try? appState.behaviourRepo.announcements(profileId: profileId)) ?? []
        notices = (try? appState.behaviourRepo.notices(profileId: profileId)) ?? []
        teachers = (try? appState.schoolMetaRepo.teachers(profileId: profileId)) ?? []
        notes = (try? appState.userContentRepo.notes(profileId: profileId)) ?? []
    }
}
