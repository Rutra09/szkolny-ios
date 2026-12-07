// szkolny-ios/Sources/SzkolnyApp/Features/Home/HomeCards.swift

import SwiftUI
import SzkolnyCore

public struct HomeBentoTile: View {
    public let title: String
    public let value: String
    public let subtitle: String
    public let systemImage: String
    public let tint: Color
    public let badgeCount: Int
    public let action: () -> Void

    public init(
        title: String,
        value: String,
        subtitle: String,
        systemImage: String,
        tint: Color,
        badgeCount: Int = 0,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.value = value
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.tint = tint
        self.badgeCount = badgeCount
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center) {
                    IconBadgeView(systemImage: systemImage, color: tint, size: 30)
                    Spacer()
                    if badgeCount > 0 {
                        Text("+\(badgeCount)")
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(tint, in: Capsule())
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.tertiary)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(value)
                        .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                        .contentTransition(.numericText())
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .higCard(cornerRadius: 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

public struct HomeAttendanceCard: View {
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

    private var ringColor: Color {
        if totalCounted == 0 { return accentColor }
        if percentage < 50.0 { return .red }
        if percentage < 75.0 { return .orange }
        return accentColor
    }

    public var body: some View {
        Button(action: onOpenAttendance) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    IconBadgeView(systemImage: "checkmark.circle.fill", color: ringColor, size: 26)
                    Text("Frekwencja")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Spacer()
                    Text("Szczegóły")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ringColor)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }

                if totalCounted == 0 {
                    Text("Brak wpisów frekwencji — dotknij, aby otworzyć statystyki i wykresy.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 16) {
                        CircularGaugeView(
                            progress: percentage / 100.0,
                            ringColor: ringColor,
                            lineWidth: 8,
                            size: 72,
                            primaryText: String(format: "%.0f%%", percentage),
                            secondaryText: "obecności"
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            Text(String(format: "%.1f%% w tym okresie", percentage))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.primary)

                            Text("Zajęć wliczanych: \(totalCounted)")
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            if percentage < 50.0 {
                                Label("Poniżej progu 50%", systemImage: "exclamationmark.triangle.fill")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.red)
                            } else if !buckets.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(buckets.prefix(3)) { bucket in
                                            HStack(spacing: 4) {
                                                Circle()
                                                    .fill(Color(argbHex: bucket.colorHex))
                                                    .frame(width: 7, height: 7)
                                                Text("\(bucket.shortLabel): \(bucket.count)")
                                                    .font(.caption2.monospacedDigit())
                                                    .foregroundStyle(.secondary)
                                            }
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(Color(uiColor: .tertiarySystemGroupedBackground), in: Capsule())
                                        }
                                    }
                                }
                            }
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .higCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

public struct HomeLuckyNumberCard: View {
    public let luckyNumber: LuckyNumberRecord?
    public let studentNumber: Int

    public init(luckyNumber: LuckyNumberRecord?, studentNumber: Int) {
        self.luckyNumber = luckyNumber
        self.studentNumber = studentNumber
    }

    public var body: some View {
        CardSectionView(
            title: "Szczęśliwy numerek",
            systemImage: "sparkles",
            accentColor: .orange
        ) {
            if let luckyNumber {
                let isMine = studentNumber > 0 && luckyNumber.number == studentNumber
                let dateLabel = Self.relativeDateLabel(for: luckyNumber.schoolDate)

                HStack(spacing: 16) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isMine ? Color.green.gradient : Color.orange.gradient)
                            .frame(width: 58, height: 58)
                            .shadow(color: (isMine ? Color.green : Color.orange).opacity(0.25), radius: 6, y: 3)
                        Text("\(luckyNumber.number)")
                            .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(isMine ? "To Twój szczęśliwy numerek!" : "Wylosowany numer: \(luckyNumber.number)")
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
    public let nextDayDate: SchoolDate?
    public let nextDayLessons: [LessonFull]
    public let onOpenCountdown: () -> Void
    public let onOpenTimetable: () -> Void

    public init(
        todayLessons: [LessonFull],
        nextDayDate: SchoolDate? = nil,
        nextDayLessons: [LessonFull] = [],
        onOpenCountdown: @escaping () -> Void,
        onOpenTimetable: @escaping () -> Void
    ) {
        self.todayLessons = todayLessons
        self.nextDayDate = nextDayDate
        self.nextDayLessons = nextDayLessons
        self.onOpenCountdown = onOpenCountdown
        self.onOpenTimetable = onOpenTimetable
    }

    public var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            let status = appState.timetableManager.liveStatus(
                todayLessons: todayLessons,
                bellSyncOffsetSeconds: appState.settings.bellSyncOffsetSeconds,
                now: context.date
            )
            let showingNextDay: Bool = {
                switch status {
                case .afterLessons:
                    return nextDayDate != nil
                case .noLessonsToday:
                    return nextDayDate != nil && !nextDayLessons.isEmpty
                case .activeLesson, .breakBeforeLesson:
                    return false
                }
            }()
            let headerTitle: String = {
                if showingNextDay, let nextDayDate {
                    return "Następny dzień: \(nextDayDate.weekdayNamePL)"
                }
                return "Plan lekcji na dziś"
            }()

            CardSectionView(
                title: headerTitle,
                systemImage: "calendar.day.timeline.left",
                accentColor: .blue,
                trailingLabel: "Pełny plan",
                onTapHeader: onOpenTimetable
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    liveStatusBanner(status, showingNextDay: showingNextDay)

                    let previewList = Array((showingNextDay ? nextDayLessons : todayLessons).prefix(5))
                    if !previewList.isEmpty {
                        Divider()
                        Button(action: onOpenTimetable) {
                            VStack(spacing: 8) {
                                ForEach(previewList) { item in
                                    lessonRow(item)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    if !todayLessons.filter({ !$0.lesson.isCancelled }).isEmpty || showingNextDay {
                        HStack {
                            if !todayLessons.filter({ !$0.lesson.isCancelled }).isEmpty && !showingNextDay {
                                Button(action: onOpenCountdown) {
                                    Label("Odliczanie", systemImage: "timer")
                                        .font(.subheadline.weight(.medium))
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            } else if let nextDayDate, showingNextDay {
                                Text("\(nextDayDate.formattedPL) • \(nextDayLessons.filter { !$0.lesson.isCancelled }.count) lekcji")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(action: onOpenTimetable) {
                                Label("Zobacz tydzień", systemImage: "arrow.right")
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func liveStatusBanner(_ status: LiveLessonStatus, showingNextDay: Bool) -> some View {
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
                            .contentTransition(.numericText())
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
                        .contentTransition(.numericText())
                        .foregroundStyle(.orange)
                    Text("do lekcji")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

        case .afterLessons:
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                Text(showingNextDay ? "Dzisiejsze lekcje zakończone • podgląd kolejnego dnia" : "Wszystkie dzisiejsze lekcje już się zakończyły.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.green.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

        case .noLessonsToday:
            HStack(spacing: 8) {
                Image(systemName: "sun.max.fill")
                    .foregroundStyle(.orange)
                Text(showingNextDay ? "Dziś wolne • nadchodzące lekcje:" : "Brak zaplanowanych lekcji na dzisiaj.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func lessonRow(_ item: LessonFull) -> some View {
        HStack(spacing: 10) {
            Text(item.lesson.displayLessonNumber.map(String.init) ?? "•")
                .font(.caption.bold().monospacedDigit())
                .foregroundStyle(item.lesson.isCancelled ? .secondary : Color.accentColor)
                .frame(width: 24)
                .padding(.vertical, 3)
                .background(
                    (item.lesson.isCancelled ? Color.secondary : Color.accentColor).opacity(0.1),
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(item.subjectName.isEmpty ? "Lekcja" : item.subjectName)
                    .font(.subheadline.weight(.medium))
                    .strikethrough(item.lesson.isCancelled)
                    .foregroundStyle(item.lesson.isCancelled ? .secondary : .primary)
                    .lineLimit(1)

                if let note = item.annotationText {
                    Text(note)
                        .font(.caption2.weight(.medium))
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
        CardSectionView(
            title: "Ostatnie i zmienione oceny",
            systemImage: "graduationcap.fill",
            accentColor: .indigo,
            trailingLabel: "Wszystkie",
            onTapHeader: onOpenGrades
        ) {
            if recentGrades.isEmpty {
                Text("Brak zapisanych ocen.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Button(action: onOpenGrades) {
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
                                    isImprovement: item.grade.isImprovement,
                                    size: 36
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(item.subjectName)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        if item.grade.isImprovement || item.grade.isImproved {
                                            Text("Zmieniona")
                                                .font(.caption2.weight(.semibold))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 1)
                                                .background(Color.purple.opacity(0.14), in: Capsule())
                                                .foregroundStyle(.purple)
                                        }
                                    }
                                    Text(item.grade.category ?? item.grade.description ?? "Ocena bieżąca")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text(SchoolDate.formatShortDatePL(item.grade.addedDate))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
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
        CardSectionView(
            title: "Nadchodzące wydarzenia",
            systemImage: "calendar",
            accentColor: .red,
            trailingLabel: "Terminarz",
            onTapHeader: onOpenAgenda
        ) {
            if upcomingEvents.isEmpty {
                Text("Brak nadchodzących wydarzeń ani zadań domowych.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 10) {
                    Button(action: onOpenAgenda) {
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
                                            .foregroundStyle(.primary)
                                            .lineLimit(2)
                                    }

                                    Spacer(minLength: 6)

                                    Text(item.event.schoolDate.shortFormattedPL)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    HStack {
                        Button(action: onOpenHomework) {
                            Label("Zadania domowe", systemImage: "book.closed")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Spacer()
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
        CardSectionView(
            title: "Notatki",
            systemImage: "note.text",
            accentColor: .teal,
            trailingLabel: "Otwórz",
            onTapHeader: onOpenNotes
        ) {
            if notes.isEmpty {
                Button(action: onOpenNotes) {
                    Text("Dodaj własną notatkę lub załącznik PDF/zdjęcie.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            } else {
                Button(action: onOpenNotes) {
                    VStack(spacing: 10) {
                        ForEach(notes.prefix(3)) { note in
                            HStack(spacing: 10) {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(Color(argbHex64: note.color ?? 0xFF0091EA))
                                    .frame(width: 4, height: 34)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        if let topic = note.topic, !topic.isEmpty {
                                            Text(topic)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(.primary)
                                                .lineLimit(1)
                                        } else {
                                            Text("Notatka")
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(.primary)
                                        }
                                        if !note.attachments.isEmpty {
                                            Label("\(note.attachments.count)", systemImage: "paperclip")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    if !note.body.isEmpty {
                                        Text(note.body)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }
                                }
                                Spacer()
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
