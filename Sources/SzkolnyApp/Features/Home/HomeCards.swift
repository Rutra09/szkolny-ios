// szkolny-ios/Sources/SzkolnyApp/Features/Home/HomeCards.swift

import SwiftUI
import SzkolnyCore

// MARK: - Lucky Number Card (`card_home_lucky_number.xml` + `HomeLuckyNumberCard.kt`)

public struct HomeLuckyNumberCard: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    public let luckyNumber: LuckyNumberRecord?
    public let studentNumber: Int

    public init(luckyNumber: LuckyNumberRecord?, studentNumber: Int) {
        self.luckyNumber = luckyNumber
        self.studentNumber = studentNumber
    }

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        let today = SchoolDate.today()
        let tomorrow = today.addingDays(1)
        let isYours = luckyNumber != nil && studentNumber > 0 && luckyNumber?.number == studentNumber

        let titleText: String = {
            guard let luckyNumber, luckyNumber.number > 0 else {
                return "Brak informacji o szczęśliwym numerku"
            }
            if isYours {
                if luckyNumber.schoolDate == today { return "Dzisiaj Twój szczęśliwy numerek!" }
                if luckyNumber.schoolDate == tomorrow { return "Jutro Twój szczęśliwy numerek!" }
                return "\(luckyNumber.schoolDate.formattedPL) – Twój szczęśliwy numerek!"
            } else {
                if luckyNumber.schoolDate == today { return "Dzisiaj \(luckyNumber.number) to szczęśliwy numerek" }
                if luckyNumber.schoolDate == tomorrow { return "Jutro \(luckyNumber.number) to szczęśliwy numerek" }
                return "\(luckyNumber.schoolDate.formattedPL) – szczęśliwy numerek: \(luckyNumber.number)"
            }
        }()

        let iconName: String = {
            guard let luckyNumber, luckyNumber.number > 0 else {
                return "face.dashed"
            }
            return isYours ? "sparkles" : "face.smiling"
        }()

        HStack(spacing: 12) {
            SzkolnyCircleIcon(systemImage: iconName, size: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(titleText)
                    .font(.headline)
                    .foregroundStyle(palette.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if studentNumber > 0 {
                    Text("Numer w dzienniku to \(studentNumber)")
                        .font(.subheadline)
                        .foregroundStyle(palette.onSurfaceVariant)
                } else {
                    Text("Brak ustawionego numeru w dzienniku")
                        .font(.subheadline)
                        .foregroundStyle(palette.onSurfaceVariant)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .szkolnyCard()
    }
}

// MARK: - Timetable Card (`card_home_timetable.xml` + `HomeTimetableCard.kt`)

public struct HomeTimetableCard: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    public let todayLessons: [LessonFull]
    public let nextDayDate: SchoolDate?
    public let nextDayLessons: [LessonFull]
    public let onOpenBellSync: () -> Void
    public let onOpenCountdown: () -> Void
    public let onOpenTimetable: () -> Void

    public init(
        todayLessons: [LessonFull],
        nextDayDate: SchoolDate? = nil,
        nextDayLessons: [LessonFull] = [],
        onOpenBellSync: @escaping () -> Void = {},
        onOpenCountdown: @escaping () -> Void,
        onOpenTimetable: @escaping () -> Void
    ) {
        self.todayLessons = todayLessons
        self.nextDayDate = nextDayDate
        self.nextDayLessons = nextDayLessons
        self.onOpenBellSync = onOpenBellSync
        self.onOpenCountdown = onOpenCountdown
        self.onOpenTimetable = onOpenTimetable
    }

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            let status = appState.timetableManager.liveStatus(
                todayLessons: todayLessons,
                bellSyncOffsetSeconds: appState.settings.bellSyncOffsetSeconds,
                now: context.date
            )
            let showingNextDay: Bool = {
                switch status {
                case .afterLessons:
                    return nextDayDate != nil && !nextDayLessons.isEmpty
                case .noLessonsToday:
                    return nextDayDate != nil && !nextDayLessons.isEmpty
                case .activeLesson, .breakBeforeLesson:
                    return false
                }
            }()

            let activeLessons = showingNextDay ? nextDayLessons : todayLessons
            let nonCancelled = activeLessons.filter { !$0.lesson.isCancelled }

            VStack(alignment: .leading, spacing: 12) {
                // Header row (`dayInfo` + `lessonInfo`)
                Button(action: onOpenTimetable) {
                    HStack(spacing: 12) {
                        SzkolnyCircleIcon(systemImage: "calendar", size: 40)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(dayInfoTitle(showingNextDay: showingNextDay))
                                .font(.headline)
                                .foregroundStyle(palette.primary)

                            Text(lessonInfoSubtitle(lessons: nonCancelled, showingNextDay: showingNextDay, status: status))
                                .font(.caption)
                                .foregroundStyle(palette.onSurfaceVariant)
                        }

                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if nonCancelled.isEmpty {
                    Text("Brak zaplanowanych lekcji w najbliższych dniach.")
                        .font(.subheadline)
                        .foregroundStyle(palette.onSurfaceVariant)
                } else {
                    // Progress bar when lesson is currently ongoing
                    if case .activeLesson(_, _, let progress) = status, !showingNextDay {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(palette.surfaceVariant)
                                    .frame(height: 6)
                                Capsule()
                                    .fill(palette.primary)
                                    .frame(width: max(6, geo.size.width * min(max(progress, 0), 1)), height: 6)
                            }
                        }
                        .frame(height: 6)
                    }

                    // Two-column current/next lesson + classroom (`lessonBig` / `counter` | `Sala` / `classroom`)
                    let highlightedLesson = primaryLesson(status: status, showingNextDay: showingNextDay, lessons: nonCancelled)
                    if let highlighted = highlightedLesson {
                        Button(action: onOpenTimetable) {
                            HStack(alignment: .top, spacing: 16) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(lessonBigTitle(lesson: highlighted, status: status, showingNextDay: showingNextDay))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(palette.primary)
                                        .fixedSize(horizontal: false, vertical: true)

                                    Text(counterSubtitle(lesson: highlighted, status: status, showingNextDay: showingNextDay))
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(palette.onSurface)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)

                                if let room = highlighted.lesson.displayClassroom, !room.isEmpty {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Sala")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(palette.primary)
                                        Text(room)
                                            .font(.subheadline)
                                            .foregroundStyle(palette.onSurface)
                                    }
                                    .frame(minWidth: 70, alignment: .leading)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    // Upcoming / All lessons compact text block (`nextLessonsTitle` + `nextLessons`)
                    let isOngoing: Bool = {
                        if case .activeLesson = status, !showingNextDay { return true }
                        return false
                    }()
                    let listLessons = remainingLessonsList(
                        allDayLessons: activeLessons,
                        status: status,
                        showingNextDay: showingNextDay
                    )

                    Button(action: onOpenTimetable) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(isOngoing ? "Później:" : "Wszystkie lekcje:")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(palette.primary)
                                .padding(.top, 2)

                            if listLessons.isEmpty {
                                Text("Brak kolejnych lekcji tego dnia")
                                    .font(.subheadline)
                                    .foregroundStyle(palette.onSurfaceVariant)
                            } else {
                                VStack(alignment: .leading, spacing: 3) {
                                    ForEach(listLessons) { item in
                                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                                            Text(item.lesson.displayStartTime?.formattedHM ?? "     ")
                                                .font(.subheadline.monospacedDigit())
                                                .foregroundStyle(palette.onSurfaceVariant)
                                                .frame(width: 44, alignment: .trailing)

                                            Text(item.subjectName.isEmpty ? "Lekcja" : item.subjectName)
                                                .font(.subheadline)
                                                .italic(item.lesson.isChange)
                                                .strikethrough(item.lesson.isCancelled)
                                                .foregroundStyle(item.lesson.isCancelled ? palette.onSurfaceVariant : palette.onSurface)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    // Action buttons matching `card_home_timetable.xml` (`bellSync` + `showCounter`)
                    HStack(spacing: 10) {
                        Button(action: onOpenBellSync) {
                            Label("Dzwonki", systemImage: "bell.and.waves.left.and.right")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(palette.onPrimary)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)
                                .background(palette.primary, in: Capsule())
                        }
                        .buttonStyle(.plain)

                        if !todayLessons.filter({ !$0.lesson.isCancelled }).isEmpty && !showingNextDay {
                            Button(action: onOpenCountdown) {
                                Label("Odliczanie", systemImage: "arrow.up.left.and.arrow.down.right")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(palette.onSecondaryContainer)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 9)
                                    .background(palette.secondaryContainer, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 4)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .szkolnyCard()
        }
    }

    private func dayInfoTitle(showingNextDay: Bool) -> String {
        guard showingNextDay, let nextDayDate else {
            return "Dzisiaj"
        }
        let today = SchoolDate.today()
        if nextDayDate == today.addingDays(1) {
            return "Jutro"
        }
        return "\(nextDayDate.weekdayNamePL), \(nextDayDate.shortFormattedPL)"
    }

    private func lessonInfoSubtitle(
        lessons: [LessonFull],
        showingNextDay: Bool,
        status: LiveLessonStatus
    ) -> String {
        guard !lessons.isEmpty else { return "Brak lekcji" }
        let firstStart = lessons.first?.lesson.displayStartTime?.formattedHM ?? "?"
        let lastEnd = lessons.last?.lesson.displayEndTime?.formattedHM ?? "?"
        let countLabel = lessonCountPolish(lessons.count)
        if !showingNextDay {
            if case .afterLessons = status {
                return "Lekcje zakończone"
            }
            return "\(countLabel) • \(firstStart) do \(lastEnd)"
        }
        return "\(countLabel) • \(firstStart) do \(lastEnd)"
    }

    private func lessonCountPolish(_ count: Int) -> String {
        if count == 1 { return "1 lekcja" }
        let mod10 = count % 10
        let mod100 = count % 100
        if (2...4).contains(mod10) && !(12...14).contains(mod100) {
            return "\(count) lekcje"
        }
        return "\(count) lekcji"
    }

    private func primaryLesson(
        status: LiveLessonStatus,
        showingNextDay: Bool,
        lessons: [LessonFull]
    ) -> LessonFull? {
        if !showingNextDay {
            switch status {
            case .activeLesson(let active, _, _):
                return active
            case .breakBeforeLesson(let next, _):
                return next
            default:
                return lessons.first
            }
        }
        return lessons.first
    }

    private func lessonBigTitle(lesson: LessonFull, status: LiveLessonStatus, showingNextDay: Bool) -> String {
        let name = lesson.subjectName.isEmpty ? "Lekcja" : lesson.subjectName
        if !showingNextDay {
            switch status {
            case .activeLesson:
                return "Trwa: \(name)"
            case .breakBeforeLesson:
                return "Następna: \(name)"
            default:
                return "Pierwsza: \(name)"
            }
        }
        return "Pierwsza: \(name)"
    }

    private func counterSubtitle(lesson: LessonFull, status: LiveLessonStatus, showingNextDay: Bool) -> String {
        if !showingNextDay {
            switch status {
            case .activeLesson(_, let remaining, _):
                return "zostało \(TimetableManager.formatCountdown(remaining))"
            case .breakBeforeLesson(_, let remaining):
                if remaining >= 3600 {
                    return lesson.lesson.displayStartTime?.formattedHM ?? ""
                }
                return "za \(TimetableManager.formatCountdown(remaining))"
            default:
                return lesson.lesson.displayStartTime?.formattedHM ?? ""
            }
        }
        return lesson.lesson.displayStartTime?.formattedHM ?? ""
    }

    private func remainingLessonsList(
        allDayLessons: [LessonFull],
        status: LiveLessonStatus,
        showingNextDay: Bool
    ) -> [LessonFull] {
        if !showingNextDay, case .activeLesson(let active, _, _) = status {
            if let idx = allDayLessons.firstIndex(where: { $0.id == active.id }) {
                return Array(allDayLessons.dropFirst(idx + 1))
            }
        }
        return allDayLessons
    }
}

// MARK: - Recent Grades Card (`card_home_grades.xml` + `HomeGradesCard.kt`)

public struct HomeGradesCard: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    public let recentGrades: [GradeFull]
    public let onOpenGrades: () -> Void

    public init(recentGrades: [GradeFull], onOpenGrades: @escaping () -> Void) {
        self.recentGrades = recentGrades
        self.onOpenGrades = onOpenGrades
    }

    private struct SubjectGroup: Identifiable {
        let id: Int64
        let subjectName: String
        let grades: [GradeFull]
    }

    private var groupedSubjects: [SubjectGroup] {
        var order: [Int64] = []
        var map: [Int64: (name: String, grades: [GradeFull])] = [:]
        for item in recentGrades {
            let sid = item.grade.subjectId
            if map[sid] == nil {
                order.append(sid)
                map[sid] = (item.subjectName, [item])
            } else {
                map[sid]?.grades.append(item)
            }
        }
        return order.compactMap { sid in
            guard let entry = map[sid] else { return nil }
            return SubjectGroup(id: sid, subjectName: entry.name, grades: entry.grades)
        }
    }

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        let config = appState.settings.gradesConfig
        let groups = groupedSubjects

        Button(action: onOpenGrades) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    SzkolnyCircleIcon(systemImage: "5.square", size: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ostatnie oceny")
                            .font(.headline)
                            .foregroundStyle(palette.primary)

                        if groups.isEmpty {
                            Text("Brak ocen z ostatnich 7 dni")
                                .font(.subheadline)
                                .foregroundStyle(palette.onSurfaceVariant)
                        }
                    }

                    Spacer(minLength: 0)
                }

                if !groups.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(groups.prefix(6)) { group in
                            HStack(alignment: .center, spacing: 5) {
                                ForEach(group.grades.prefix(5)) { item in
                                    let isProposed = item.grade.type == GradeRecord.typeSemester1Proposed
                                        || item.grade.type == GradeRecord.typeSemester2Proposed
                                        || item.grade.type == GradeRecord.typeYearProposed
                                    SzkolnyGradeChip(
                                        text: item.grade.name,
                                        colorHex: appState.gradesManager.colorHex(for: item.grade, config: config),
                                        isProposed: isProposed,
                                        isImproved: item.grade.isImproved,
                                        style: .compact
                                    )
                                }

                                if group.grades.count > 5 {
                                    Text("…")
                                        .font(.subheadline.bold())
                                        .foregroundStyle(palette.onSurfaceVariant)
                                }

                                Text(group.subjectName)
                                    .font(.subheadline)
                                    .foregroundStyle(palette.onSurface)
                                    .lineLimit(1)

                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .szkolnyCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Upcoming Events Card (`card_home_events.xml`)

public struct HomeEventsCard: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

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
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        Button(action: onOpenAgenda) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    SzkolnyCircleIcon(systemImage: "calendar.badge.clock", size: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Najbliższe wydarzenia")
                            .font(.headline)
                            .foregroundStyle(palette.primary)

                        if upcomingEvents.isEmpty {
                            Text("Brak nadchodzących wydarzeń")
                                .font(.subheadline)
                                .foregroundStyle(palette.onSurfaceVariant)
                        }
                    }

                    Spacer(minLength: 0)
                }

                if !upcomingEvents.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(upcomingEvents.prefix(5)) { item in
                            HStack(alignment: .top, spacing: 10) {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(Color(argbHex: item.typeColor))
                                    .frame(width: 4, height: 32)
                                    .padding(.top, 2)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(item.event.topic)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(palette.onSurface)
                                            .lineLimit(2)

                                        if !item.seen {
                                            UnreadDotView(size: 8)
                                        }
                                    }

                                    Text(eventSubtitle(for: item))
                                        .font(.caption)
                                        .foregroundStyle(palette.onSurfaceVariant)
                                        .lineLimit(1)
                                }

                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .szkolnyCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func eventSubtitle(for item: EventFull) -> String {
        var parts: [String] = [item.event.schoolDate.shortFormattedPL, item.typeName]
        if !item.subjectName.isEmpty {
            parts.append(item.subjectName)
        }
        return parts.joined(separator: " • ")
    }
}

// MARK: - Notes Card (`card_home_notes.xml`)

public struct HomeNotesCard: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    public let notes: [NoteRecord]
    public let onAddNote: () -> Void
    public let onOpenNotes: () -> Void

    public init(
        notes: [NoteRecord],
        onAddNote: @escaping () -> Void = {},
        onOpenNotes: @escaping () -> Void
    ) {
        self.notes = notes
        self.onAddNote = onAddNote
        self.onOpenNotes = onOpenNotes
    }

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 12) {
            Button(action: onOpenNotes) {
                HStack(spacing: 12) {
                    SzkolnyCircleIcon(systemImage: "square.and.pencil", size: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Notatki")
                            .font(.headline)
                            .foregroundStyle(palette.primary)

                        if notes.isEmpty {
                            Text("Brak zapisanych notatek")
                                .font(.subheadline)
                                .foregroundStyle(palette.onSurfaceVariant)
                        }
                    }

                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !notes.isEmpty {
                Button(action: onOpenNotes) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(notes.prefix(3)) { note in
                            HStack(spacing: 10) {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(Color(argbHex64: note.color ?? 0xFF0078C7))
                                    .frame(width: 4, height: 32)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text((note.topic?.isEmpty == false) ? (note.topic ?? "") : "Notatka")
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(palette.onSurface)
                                            .lineLimit(1)
                                        if !note.attachments.isEmpty {
                                            Label("\(note.attachments.count)", systemImage: "paperclip")
                                                .font(.caption2)
                                                .foregroundStyle(palette.onSurfaceVariant)
                                        }
                                    }
                                    if !note.body.isEmpty {
                                        Text(note.body)
                                            .font(.caption)
                                            .foregroundStyle(palette.onSurfaceVariant)
                                            .lineLimit(2)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Button(action: onAddNote) {
                Text("Dodaj notatkę")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(palette.onPrimary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(palette.primary, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .szkolnyCard()
    }
}

// MARK: - Attendance Card (Material 3 Szkolny.eu style)

public struct HomeAttendanceCard: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    public let percentage: Double
    public let totalCounted: Int
    public let buckets: [AttendanceStatBucket]
    public let accentColor: Color
    public let onOpenAttendance: () -> Void

    public init(
        percentage: Double,
        totalCounted: Int,
        buckets: [AttendanceStatBucket],
        accentColor: Color,
        onOpenAttendance: @escaping () -> Void
    ) {
        self.percentage = percentage
        self.totalCounted = totalCounted
        self.buckets = buckets
        self.accentColor = accentColor
        self.onOpenAttendance = onOpenAttendance
    }

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        let ringColor: Color = totalCounted == 0 ? palette.primary : (percentage < 50.0 ? palette.error : palette.primary)

        Button(action: onOpenAttendance) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    SzkolnyCircleIcon(systemImage: "calendar.badge.minus", size: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Frekwencja")
                            .font(.headline)
                            .foregroundStyle(palette.primary)

                        Text(totalCounted > 0
                             ? String(format: "Obecność w tym okresie: %.1f%%", percentage)
                             : "Brak wpisów frekwencji")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(palette.onSurfaceVariant)
                    }

                    Spacer(minLength: 0)

                    if totalCounted > 0 {
                        CircularGaugeView(
                            progress: percentage / 100.0,
                            ringColor: ringColor,
                            lineWidth: 6,
                            size: 46,
                            primaryText: String(format: "%.0f%%", percentage),
                            secondaryText: ""
                        )
                    }
                }

                if totalCounted > 0 && !buckets.isEmpty {
                    SzkolnyAttendanceBar(buckets: buckets, height: 14)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(buckets.prefix(4)) { bucket in
                                HStack(spacing: 5) {
                                    SzkolnyAttendanceBadge(
                                        symbol: bucket.shortLabel,
                                        colorHex: bucket.colorHex,
                                        compact: true
                                    )
                                    Text(String(format: "%.1f%%", bucket.percentage))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(palette.onSurfaceVariant)
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .szkolnyCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
