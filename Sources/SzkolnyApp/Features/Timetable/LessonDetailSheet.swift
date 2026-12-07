// szkolny-ios/Sources/SzkolnyApp/Features/Timetable/LessonDetailSheet.swift

import SwiftUI
import SzkolnyCore

public struct LessonDetailSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    public let lesson: LessonFull

    @State private var showDeleteConfirm = false

    public init(lesson: LessonFull) {
        self.lesson = lesson
    }

    public var body: some View {
        NavigationStack {
            List {
                headerSection
                detailsSection

                if hasChangeDetails {
                    changeComparisonSection
                }

                if lesson.isManualOverride {
                    Section {
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Label("Usuń własny wpis z planu", systemImage: "trash")
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Szczegóły lekcji")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zamknij") { dismiss() }
                }
            }
            .confirmationDialog(
                "Usunąć ten wpis z planu lekcji?",
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("Usuń", role: .destructive) {
                    deleteManualOverride()
                }
                Button("Anuluj", role: .cancel) {}
            }
            .onAppear {
                markLessonAsSeenIfNeeded()
            }
        }
    }

    private var headerSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    statusBadge
                    if lesson.isManualOverride {
                        Text("Wpis własny")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.purple.opacity(0.15), in: Capsule())
                            .foregroundStyle(.purple)
                    }
                    Spacer()
                }

                Text(lesson.subjectName.isEmpty ? "Lekcja" : lesson.subjectName)
                    .font(.title2.bold())
                    .strikethrough(lesson.lesson.isCancelled)

                if let annotation = lesson.annotationText {
                    Text(annotation)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(lesson.lesson.isCancelled ? .red : .orange)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var detailsSection: some View {
        Section("Informacje") {
            if let date = lesson.lesson.displayDate {
                detailRow(title: "Data", value: "\(date.weekdayNamePL), \(date.formattedPL)", icon: "calendar")
            }

            if let num = lesson.lesson.displayLessonNumber {
                detailRow(title: "Numer lekcji", value: "\(num). godzina lekcyjna", icon: "number")
            }

            if let start = lesson.lesson.displayStartTime?.formattedHM {
                let end = lesson.lesson.displayEndTime?.formattedHM ?? ""
                let timeText = end.isEmpty ? start : "\(start) – \(end)"
                detailRow(title: "Godzina", value: timeText, icon: "clock")
            }

            if let room = lesson.lesson.displayClassroom, !room.isEmpty {
                detailRow(title: "Sala", value: room, icon: "door.left.hand.closed")
            }

            if !lesson.teacherName.isEmpty {
                detailRow(title: "Nauczyciel", value: lesson.teacherName, icon: "person")
            }

            if !lesson.teamName.isEmpty {
                detailRow(title: "Grupa / klasa", value: lesson.teamName, icon: "person.3")
            }
        }
    }

    private var changeComparisonSection: some View {
        Section("Poprzednie dane (przed zmianą)") {
            if let oldDateVal = lesson.lesson.oldDate {
                let oldDate = SchoolDate(value: oldDateVal)
                detailRow(title: "Poprzednia data", value: "\(oldDate.weekdayNamePL), \(oldDate.formattedPL)", icon: "calendar.badge.minus")
            }

            if let oldNum = lesson.lesson.oldLessonNumber {
                detailRow(title: "Poprzedni numer", value: "\(oldNum). lekcja", icon: "number")
            }

            if let oldStartVal = lesson.lesson.oldStartTime {
                let oldStart = SchoolTime(value: oldStartVal).formattedHM
                let oldEnd = lesson.lesson.oldEndTime.map { SchoolTime(value: $0).formattedHM } ?? ""
                let text = oldEnd.isEmpty ? oldStart : "\(oldStart) – \(oldEnd)"
                detailRow(title: "Poprzednia godzina", value: text, icon: "clock.arrow.circlepath")
            }

            if let oldSubject = lesson.oldSubjectName, !oldSubject.isEmpty {
                detailRow(title: "Poprzedni przedmiot", value: oldSubject, icon: "book")
            }

            if let oldTeacher = lesson.oldTeacherName, !oldTeacher.isEmpty {
                detailRow(title: "Poprzedni nauczyciel", value: oldTeacher, icon: "person.badge.minus")
            }

            if let oldRoom = lesson.lesson.oldClassroom, !oldRoom.isEmpty {
                detailRow(title: "Poprzednia sala", value: oldRoom, icon: "door.left.hand.open")
            }
        }
    }

    private var hasChangeDetails: Bool {
        lesson.lesson.isCancelled || lesson.lesson.isChange ||
        lesson.oldSubjectName != nil || lesson.oldTeacherName != nil ||
        lesson.lesson.oldClassroom != nil || lesson.lesson.oldDate != nil ||
        lesson.lesson.oldStartTime != nil
    }

    @ViewBuilder
    private var statusBadge: some View {
        let (title, color): (String, Color) = {
            if lesson.lesson.isCancelled { return ("Odwołana", .red) }
            if lesson.lesson.isChange { return ("Zmiana w planie", .orange) }
            return ("Planowa", AppTheme.accentColor(for: appState.settings.colorTheme))
        }()

        Text(title)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
    }

    private func detailRow(title: String, value: String, icon: String) -> some View {
        HStack {
            Label(title, systemImage: icon)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
                .foregroundStyle(.primary)
        }
    }

    private func markLessonAsSeenIfNeeded() {
        guard !lesson.seen else { return }
        let profileId = lesson.lesson.profileId
        let lessonId = lesson.lesson.id
        try? appState.timetableRepo.markSeen(profileId: profileId, lessonId: lessonId)
        appState.refreshBadges()
        appState.notifyDataChanged()
    }

    private func deleteManualOverride() {
        guard let profile = appState.activeProfile else { return }
        if let entries = try? appState.timetableRepo.manualEntries(profileId: profile.id),
           let matching = entries.first(where: { entry in
               let fallbackDay = lesson.lesson.displayDateValue ?? 0
               let computedId = -1_000_000 - (entry.id ?? Int64(fallbackDay))
               return computedId == lesson.lesson.id
           }),
           let manualRowId = matching.id {
            try? appState.timetableRepo.deleteManualEntry(id: manualRowId)
            appState.notifyDataChanged()
        }
        dismiss()
    }
}
