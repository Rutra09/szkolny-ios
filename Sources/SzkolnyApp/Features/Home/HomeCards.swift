// szkolny-ios/Sources/SzkolnyApp/Features/Home/HomeCards.swift

import SwiftUI
import SzkolnyCore

public struct HomeLuckyNumberCard: View {
    public let luckyNumber: LuckyNumberRecord?
    public let studentNumber: Int

    public init(luckyNumber: LuckyNumberRecord?, studentNumber: Int) {
        self.luckyNumber = luckyNumber
        self.studentNumber = studentNumber
    }

    public var body: some View {
        CardSectionView(title: "Szczęśliwy numerek", systemImage: "sparkles") {
            if let luckyNumber {
                let isMine = studentNumber > 0 && luckyNumber.number == studentNumber
                let dateLabel = Self.relativeDateLabel(for: luckyNumber.schoolDate)

                HStack(spacing: 16) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isMine ? Color.green.gradient : Color.accentColor.gradient)
                            .frame(width: 60, height: 60)
                        Text("\(luckyNumber.number)")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(isMine ? "To Twój numerek!" : "Wylosowany numer: \(luckyNumber.number)")
                            .font(.headline)
                            .foregroundStyle(isMine ? .green : .primary)

                        Text("Obowiązuje: \(dateLabel) (\(luckyNumber.schoolDate.formattedPL))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        if studentNumber > 0 {
                            Text("Twój numer w dzienniku: \(studentNumber)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
            } else {
                Text("Brak aktualnego szczęśliwego numerka dla Twojej szkoły.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private static func relativeDateLabel(for date: SchoolDate) -> String {
        let today = SchoolDate.today()
        if date == today { return "dzisiaj" }
        if date == today.addingDays(1) { return "jutro" }
        return date.weekdayNamePL.lowercased()
    }
}

public struct HomeTimetableCard: View {
    @Environment(AppState.self) private var appState

    public let todayLessons: [LessonFull]
    public let onOpenCountdown: () -> Void
    public let onOpenTimetable: () -> Void

    public init(
        todayLessons: [LessonFull],
        onOpenCountdown: @escaping () -> Void,
        onOpenTimetable: @escaping () -> Void
    ) {
        self.todayLessons = todayLessons
        self.onOpenCountdown = onOpenCountdown
        self.onOpenTimetable = onOpenTimetable
    }

    public var body: some View {
        CardSectionView(title: "Plan lekcji na dziś", systemImage: "clock.fill") {
            TimelineView(.periodic(from: .now, by: 1.0)) { context in
                let status = appState.timetableManager.liveStatus(
                    todayLessons: todayLessons,
                    bellSyncOffsetSeconds: appState.settings.bellSyncOffsetSeconds,
                    now: context.date
                )
                VStack(alignment: .leading, spacing: 12) {
                    liveStatusBanner(status)

                    let visibleLessons = todayLessons.prefix(5)
                    if !visibleLessons.isEmpty {
                        Divider()
                        VStack(spacing: 8) {
                            ForEach(Array(visibleLessons)) { item in
                                lessonRow(item)
                            }
                        }
                    }

                    HStack {
                        if !todayLessons.filter({ !$0.lesson.isCancelled }).isEmpty {
                            Button(action: onOpenCountdown) {
                                Label("Odliczanie", systemImage: "timer")
                                    .font(.subheadline.weight(.medium))
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        Spacer()
                        Button(action: onOpenTimetable) {
                            Label("Pełny plan", systemImage: "arrow.right")
                                .font(.subheadline.weight(.medium))
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func liveStatusBanner(_ status: LiveLessonStatus) -> some View {
        switch status {
        case .activeLesson(let lesson, let remainingSeconds, let progress):
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Trwa lekcja")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                        Text(lesson.subjectName.isEmpty ? "Lekcja" : lesson.subjectName)
                            .font(.headline)
                        if let room = lesson.lesson.displayClassroom, !room.isEmpty {
                            Text("Sala \(room)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(TimetableManager.formatCountdown(remainingSeconds))
                            .font(.title2.bold().monospacedDigit())
                            .foregroundStyle(Color.accentColor)
                        Text("do dzwonka")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                ProgressView(value: max(0, min(1, progress)), total: 1.0)
                    .tint(Color.accentColor)
            }
            .padding(12)
            .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

        case .breakBeforeLesson(let nextLesson, let remainingSeconds):
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Przerwa")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                    Text("Następna: \(nextLesson.subjectName.isEmpty ? "Lekcja" : nextLesson.subjectName)")
                        .font(.subheadline.weight(.semibold))
                    if let room = nextLesson.lesson.displayClassroom, !room.isEmpty {
                        Text("Sala \(room)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(TimetableManager.formatCountdown(remainingSeconds))
                        .font(.title3.bold().monospacedDigit())
                        .foregroundStyle(.orange)
                    Text("do lekcji")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

        case .afterLessons:
            Label("Wszystkie dzisiejsze lekcje już się zakończyły.", systemImage: "checkmark.seal.fill")
                .font(.subheadline)
                .foregroundStyle(.secondary)

        case .noLessonsToday:
            Label("Brak zaplanowanych lekcji na dzisiaj.", systemImage: "sun.max.fill")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func lessonRow(_ item: LessonFull) -> some View {
        HStack(spacing: 10) {
            Text(item.lesson.displayLessonNumber.map(String.init) ?? "•")
                .font(.caption.bold().monospacedDigit())
                .foregroundStyle(item.lesson.isCancelled ? .secondary : Color.accentColor)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.subjectName.isEmpty ? "Lekcja" : item.subjectName)
                    .font(.subheadline.weight(.medium))
                    .strikethrough(item.lesson.isCancelled)
                    .foregroundStyle(item.lesson.isCancelled ? .secondary : .primary)
                    .lineLimit(1)

                if let note = item.annotationText {
                    Text(note)
                        .font(.caption2)
                        .foregroundStyle(item.lesson.isCancelled ? .red : .orange)
                }
            }

            Spacer(minLength: 6)

            if let room = item.lesson.displayClassroom, !room.isEmpty {
                Text("s. \(room)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let start = item.lesson.displayStartTime?.formattedHM {
                Text(start)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }
}

public struct HomeGradesCard: View {
    @Environment(AppState.self) private var appState

    public let recentGrades: [GradeFull]
    public let onOpenGrades: () -> Void

    public init(recentGrades: [GradeFull], onOpenGrades: @escaping () -> Void) {
        self.recentGrades = recentGrades
        self.onOpenGrades = onOpenGrades
    }

    public var body: some View {
        CardSectionView(title: "Ostatnie oceny", systemImage: "graduationcap.fill") {
            if recentGrades.isEmpty {
                Text("Brak zapisanych ocen.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 10) {
                    ForEach(recentGrades.prefix(5)) { item in
                        let colorHex = appState.gradesManager.colorHex(
                            for: item.grade,
                            config: appState.settings.gradesConfig
                        )
                        HStack(spacing: 12) {
                            GradeBadgeView(
                                name: item.grade.name,
                                colorHex: colorHex,
                                isUnseen: !item.seen,
                                isImproved: item.grade.isImproved,
                                size: 36
                            )
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.subjectName)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Text(item.grade.category ?? item.grade.description ?? "Ocena bieżąca")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Text(SchoolDate.formatShortDatePL(item.grade.addedDate))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack {
                        Spacer()
                        Button(action: onOpenGrades) {
                            Label("Wszystkie oceny", systemImage: "arrow.right")
                                .font(.subheadline.weight(.medium))
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
    }
}

public struct HomeEventsCard: View {
    public let upcomingEvents: [EventFull]
    public let onOpenAgenda: () -> Void
    public let onOpenHomework: () -> Void

    public init(
        upcomingEvents: [EventFull],
        onOpenAgenda: @escaping () -> Void,
        onOpenHomework: @escaping () -> Void
    ) {
        self.upcomingEvents = upcomingEvents
        self.onOpenAgenda = onOpenAgenda
        self.onOpenHomework = onOpenHomework
    }

    public var body: some View {
        CardSectionView(title: "Nadchodzące wydarzenia i zadania", systemImage: "calendar") {
            if upcomingEvents.isEmpty {
                Text("Brak nadchodzących wydarzeń ani zadań domowych.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 10) {
                    ForEach(upcomingEvents.prefix(5)) { item in
                        HStack(alignment: .top, spacing: 10) {
                            Circle()
                                .fill(Color(argbHex: item.typeColor))
                                .frame(width: 10, height: 10)
                                .padding(.top, 5)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(item.typeName)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Color(argbHex: item.typeColor))
                                    if !item.subjectName.isEmpty {
                                        Text("• \(item.subjectName)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    if !item.seen {
                                        UnreadDotView()
                                    }
                                }
                                Text(item.event.topic)
                                    .font(.subheadline)
                                    .lineLimit(2)
                            }

                            Spacer(minLength: 6)

                            Text(item.event.schoolDate.shortFormattedPL)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack {
                        Button(action: onOpenHomework) {
                            Label("Zadania", systemImage: "book.closed")
                                .font(.subheadline.weight(.medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Spacer()

                        Button(action: onOpenAgenda) {
                            Label("Terminarz", systemImage: "arrow.right")
                                .font(.subheadline.weight(.medium))
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
    }
}

public struct HomeNotesCard: View {
    public let notes: [NoteRecord]
    public let onOpenNotes: () -> Void

    public init(notes: [NoteRecord], onOpenNotes: @escaping () -> Void) {
        self.notes = notes
        self.onOpenNotes = onOpenNotes
    }

    public var body: some View {
        CardSectionView(title: "Notatki", systemImage: "note.text") {
            if notes.isEmpty {
                Text("Nie masz jeszcze żadnych notatek.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 10) {
                    ForEach(notes.prefix(3)) { note in
                        HStack(spacing: 10) {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(Color(argbHex64: note.color ?? 0xFF0091EA))
                                .frame(width: 4, height: 34)

                            VStack(alignment: .leading, spacing: 2) {
                                if let topic = note.topic, !topic.isEmpty {
                                    Text(topic)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                }
                                Text(note.body)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            Spacer()
                        }
                    }

                    HStack {
                        Spacer()
                        Button(action: onOpenNotes) {
                            Label("Wszystkie notatki", systemImage: "arrow.right")
                                .font(.subheadline.weight(.medium))
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
    }
}
