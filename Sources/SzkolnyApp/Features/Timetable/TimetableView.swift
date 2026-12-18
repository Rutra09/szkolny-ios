// szkolny-ios/Sources/SzkolnyApp/Features/Timetable/TimetableView.swift

import SwiftUI
import SzkolnyCore

public struct TimetableView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    @State private var selectedWeekMonday: SchoolDate = SchoolDate.today().mondayOfWeek()
    @State private var selectedDate: SchoolDate = SchoolDate.today()
    @State private var weekLessons: [LessonFull] = []
    @State private var weekEvents: [EventFull] = []
    @State private var weekAttendances: [AttendanceFull] = []
    @State private var manualEntries: [TimetableManualRecord] = []
    @State private var subjectsMap: [Int64: SubjectRecord] = [:]
    @State private var teachersMap: [Int64: TeacherRecord] = [:]
    @State private var teamsMap: [Int64: TeamRecord] = [:]

    @State private var selectedLesson: LessonFull?
    @State private var showAddManualSheet = false
    @State private var hasAutoSelectedInitialDay = false
    @State private var autoSwitchReason: RecommendedDateReason = .today

    public init() {}

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                weekHeaderBar(palette: palette)
                dayTabStrip(palette: palette)

                if autoSwitchReason != .today && selectedDate != SchoolDate.today() {
                    autoSwitchBanner(palette: palette)
                }

                Divider()
                    .overlay(palette.outlineVariant.opacity(0.6))

                dayTimeGridContent(palette: palette)
            }
            .background(palette.background)

            SzkolnyFAB(
                systemImage: "plus",
                accessibilityLabel: "Dodaj własną lekcję"
            ) {
                showAddManualSheet = true
            }
            .padding(.trailing, 16)
            .padding(.bottom, 16)
        }
        .navigationTitle("Plan lekcji")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if selectedDate != SchoolDate.today() {
                    Button("Dziś") {
                        let today = SchoolDate.today()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedWeekMonday = today.mondayOfWeek()
                            selectedDate = today
                            autoSwitchReason = .today
                        }
                    }
                    .font(.subheadline.weight(.medium))
                }

                Button {
                    Task {
                        await appState.syncActiveProfile(features: [.timetable], weekStart: selectedWeekMonday)
                    }
                } label: {
                    if appState.isSyncing {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .disabled(appState.isSyncing)
                .accessibilityLabel("Odśwież tydzień")
            }
        }
        .sensoryFeedback(.selection, trigger: selectedDate)
        .sheet(item: $selectedLesson) { lesson in
            LessonDetailSheet(lesson: lesson)
        }
        .sheet(isPresented: $showAddManualSheet) {
            ManualLessonEditorSheet(defaultDate: selectedDate)
        }
        .onAppear {
            loadWeekData(autoSelectNextIfEnded: !hasAutoSelectedInitialDay)
        }
        .onChange(of: selectedWeekMonday) { _, _ in
            loadWeekData(autoSelectNextIfEnded: false)
        }
        .onChange(of: appState.dataVersion) { _, _ in
            loadWeekData(autoSelectNextIfEnded: false)
        }
        .onChange(of: appState.activeProfile?.id) { _, _ in
            hasAutoSelectedInitialDay = false
            loadWeekData(autoSelectNextIfEnded: true)
        }
    }

    // MARK: - Week Switcher + Material 3 Day Tab Strip (`fragment_timetable_v2.xml`)

    private func weekHeaderBar(palette: SzkolnyPalette) -> some View {
        let weekSunday = selectedWeekMonday.addingDays(6)

        return HStack(spacing: 12) {
            Button {
                shiftWeek(by: -7)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.onSurfaceVariant)
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Poprzedni tydzień")

            Spacer()

            Text("\(selectedWeekMonday.shortFormattedPL) – \(weekSunday.formattedPL)")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.onSurface)

            Spacer()

            Button {
                shiftWeek(by: 7)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.onSurfaceVariant)
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Następny tydzień")
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .background(palette.surfaceContainerHigh)
    }

    private func dayTabStrip(palette: SzkolnyPalette) -> some View {
        let days = (0..<7).map { selectedWeekMonday.addingDays($0) }
        let today = SchoolDate.today()

        return HStack(spacing: 0) {
            ForEach(days, id: \.value) { day in
                let isSelected = day == selectedDate
                let isToday = day == today
                let dayLessons = lessons(for: day)
                let hasChanges = dayLessons.contains { $0.lesson.isCancelled || $0.lesson.isChange }

                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selectedDate = day
                        if day == today { autoSwitchReason = .today }
                    }
                } label: {
                    VStack(spacing: 3) {
                        Text(day.weekdayShortPL)
                            .font(.caption.weight(isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? palette.primary : (isToday ? palette.primary : palette.onSurfaceVariant))

                        HStack(spacing: 2) {
                            Text(day.shortFormattedPL)
                                .font(.caption2.monospacedDigit().weight(isSelected || isToday ? .semibold : .regular))
                                .foregroundStyle(isSelected ? palette.primary : palette.onSurfaceVariant)
                            if hasChanges {
                                Circle()
                                    .fill(palette.error)
                                    .frame(width: 5, height: 5)
                            }
                        }

                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(isSelected ? palette.primary : Color.clear)
                            .frame(height: 3)
                            .padding(.top, 4)
                            .padding(.horizontal, 6)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 4)
        .background(palette.surfaceContainerHigh)
    }

    private func autoSwitchBanner(palette: SzkolnyPalette) -> some View {
        let msg = autoSwitchReason == .afterTodayLessons
            ? "Dzisiejsze lekcje się skończyły — pokazuję \(selectedDate.weekdayNamePL.lowercased())"
            : "Dzień wolny — pokazuję \(selectedDate.weekdayNamePL.lowercased())"

        return HStack(spacing: 8) {
            Image(systemName: "arrow.uturn.forward")
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.onSecondaryContainer)
            Text(msg)
                .font(.caption.weight(.medium))
                .foregroundStyle(palette.onSecondaryContainer)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(palette.secondaryContainer.opacity(0.75))
    }

    // MARK: - Proportional Time-Grid Day View (`timetable_day_fragment.xml` + `timetable_lesson.xml`)

    private func dayTimeGridContent(palette: SzkolnyPalette) -> some View {
        let dayLessons = lessons(for: selectedDate)
        let dayEvents = weekEvents.filter { $0.event.date == selectedDate.value }
        let dayAttendances = weekAttendances.filter { $0.attendance.date == selectedDate.value }
        let isToday = selectedDate == SchoolDate.today()

        return Group {
            if dayLessons.isEmpty {
                ScrollView {
                    EmptyStateView(
                        systemImage: "calendar",
                        title: "Brak lekcji",
                        subtitle: "W dniu \(selectedDate.weekdayNamePL.lowercased()) (\(selectedDate.formattedPL)) nie zaplanowano żadnych lekcji."
                    )
                    .padding(.top, 48)
                }
                .refreshable {
                    await appState.syncActiveProfile(features: [.timetable], weekStart: selectedWeekMonday)
                }
            } else {
                let startHour = max(6, min(8, dayLessons.compactMap { $0.lesson.displayStartTime?.hour }.min() ?? 8))
                let maxEndH = dayLessons.compactMap { lesson -> Int? in
                    guard let end = lesson.lesson.displayEndTime else { return nil }
                    return end.minute > 0 ? end.hour + 1 : end.hour
                }.max() ?? 16
                let endHour = min(22, max(startHour + 4, maxEndH))

                TimelineView(.periodic(from: .now, by: 30)) { context in
                    ScrollView {
                        SzkolnyTimetableDayGrid(
                            lessons: dayLessons,
                            events: dayEvents,
                            attendances: dayAttendances,
                            startHour: startHour,
                            endHour: endHour,
                            isToday: isToday,
                            nowDate: context.date,
                            bellSyncOffsetSeconds: appState.settings.bellSyncOffsetSeconds,
                            palette: palette,
                            onSelectLesson: { lesson in
                                selectedLesson = lesson
                            }
                        )
                        .padding(.top, 12)
                        .padding(.bottom, 88)
                    }
                    .refreshable {
                        await appState.syncActiveProfile(features: [.timetable], weekStart: selectedWeekMonday)
                    }
                }
            }
        }
        .gesture(
            DragGesture(minimumDistance: 40)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) * 1.4 else { return }
                    if value.translation.width < -50 {
                        stepDay(by: 1)
                    } else if value.translation.width > 50 {
                        stepDay(by: -1)
                    }
                }
        )
    }

    // MARK: - Data & Navigation Helpers

    private func lessons(for date: SchoolDate) -> [LessonFull] {
        appState.timetableManager.lessonsForDay(
            date: date,
            lessons: weekLessons,
            manualEntries: manualEntries,
            subjects: subjectsMap,
            teachers: teachersMap,
            teams: teamsMap
        )
    }

    private func stepDay(by delta: Int) {
        let next = selectedDate.addingDays(delta)
        withAnimation(.easeInOut(duration: 0.18)) {
            selectedDate = next
            selectedWeekMonday = next.mondayOfWeek()
            autoSwitchReason = .today
        }
    }

    private func shiftWeek(by days: Int) {
        let newMonday = selectedWeekMonday.addingDays(days)
        let offsetFromMonday = selectedDate.weekdayIndex
        selectedWeekMonday = newMonday
        selectedDate = newMonday.addingDays(offsetFromMonday)
        autoSwitchReason = .today
    }

    private func loadWeekData(autoSelectNextIfEnded: Bool) {
        guard let profile = appState.activeProfile else {
            weekLessons = []
            weekEvents = []
            weekAttendances = []
            manualEntries = []
            subjectsMap = [:]
            teachersMap = [:]
            teamsMap = [:]
            return
        }

        manualEntries = (try? appState.timetableRepo.manualEntries(profileId: profile.id)) ?? []
        subjectsMap = (try? appState.schoolMetaRepo.subjectsMap(profileId: profile.id)) ?? [:]
        let teachers = (try? appState.schoolMetaRepo.teachers(profileId: profile.id)) ?? []
        teachersMap = Dictionary(uniqueKeysWithValues: teachers.map { ($0.id, $0) })
        let teams = (try? appState.schoolMetaRepo.teams(profileId: profile.id)) ?? []
        teamsMap = Dictionary(uniqueKeysWithValues: teams.map { ($0.id, $0) })

        if autoSelectNextIfEnded {
            hasAutoSelectedInitialDay = true
            let today = SchoolDate.today()
            let twoWeekLessons = (try? appState.timetableRepo.lessons(profileId: profile.id, from: today, to: today.addingDays(7))) ?? []
            let recommended = appState.timetableManager.recommendedDisplayDate(
                today: today,
                lessonsForDate: { date in
                    appState.timetableManager.lessonsForDay(
                        date: date,
                        lessons: twoWeekLessons,
                        manualEntries: manualEntries,
                        subjects: subjectsMap,
                        teachers: teachersMap,
                        teams: teamsMap
                    )
                },
                bellSyncOffsetSeconds: appState.settings.bellSyncOffsetSeconds
            )
            if recommended.date != selectedDate {
                selectedDate = recommended.date
                selectedWeekMonday = recommended.date.mondayOfWeek()
                autoSwitchReason = recommended.reason
            }
        }

        let sunday = selectedWeekMonday.addingDays(6)
        weekLessons = (try? appState.timetableRepo.lessons(profileId: profile.id, from: selectedWeekMonday, to: sunday)) ?? []
        let allEvents = (try? appState.agendaRepo.events(profileId: profile.id)) ?? []
        weekEvents = allEvents.filter { $0.event.date >= selectedWeekMonday.value && $0.event.date <= sunday.value }
        let allAttendances = (try? appState.attendanceRepo.attendances(profileId: profile.id)) ?? []
        weekAttendances = allAttendances.filter { $0.attendance.date >= selectedWeekMonday.value && $0.attendance.date <= sunday.value }
    }
}

// MARK: - Szkolny.eu Proportional DayView Grid (`timetable_day_fragment.xml` + `timetable_lesson.xml`)

private struct SzkolnyTimetableDayGrid: View {
    let lessons: [LessonFull]
    let events: [EventFull]
    let attendances: [AttendanceFull]
    let startHour: Int
    let endHour: Int
    let isToday: Bool
    let nowDate: Date
    let bellSyncOffsetSeconds: Int
    let palette: SzkolnyPalette
    let onSelectLesson: (LessonFull) -> Void

    private let halfHourHeight: CGFloat = 62
    private var hourHeight: CGFloat { halfHourHeight * 2 }
    private var minuteHeight: CGFloat { hourHeight / 60.0 }
    private let hourLabelWidth: CGFloat = 44
    private let horizontalPadding: CGFloat = 10

    private struct PositionedLesson: Identifiable {
        let id: Int64
        let item: LessonFull
        let startMinute: Int
        let endMinute: Int
        let columnIndex: Int
        let columnCount: Int
    }

    private var positionedLessons: [PositionedLesson] {
        let raw: [(item: LessonFull, start: Int, end: Int)] = lessons.compactMap { item in
            guard let start = item.lesson.displayStartTime else { return nil }
            let end = item.lesson.displayEndTime ?? SchoolTime.fromSeconds(start.inSeconds + 45 * 60)
            let sMin = start.inMinutes
            let eMin = max(sMin + 35, end.inMinutes)
            return (item, sMin, eMin)
        }.sorted { a, b in
            if a.start != b.start { return a.start < b.start }
            return a.item.id < b.item.id
        }

        // Partition overlapping lessons into side-by-side columns (e.g. cancelled + replacement)
        var result: [PositionedLesson] = []
        var group: [(item: LessonFull, start: Int, end: Int)] = []
        var groupMaxEnd = -1

        func flushGroup() {
            guard !group.isEmpty else { return }
            let count = group.count
            for (idx, entry) in group.enumerated() {
                result.append(PositionedLesson(
                    id: entry.item.id,
                    item: entry.item,
                    startMinute: entry.start,
                    endMinute: entry.end,
                    columnIndex: idx,
                    columnCount: count
                ))
            }
            group = []
            groupMaxEnd = -1
        }

        for entry in raw {
            if group.isEmpty || entry.start < groupMaxEnd {
                group.append(entry)
                groupMaxEnd = max(groupMaxEnd, entry.end)
            } else {
                flushGroup()
                group.append(entry)
                groupMaxEnd = entry.end
            }
        }
        flushGroup()
        return result
    }

    var body: some View {
        let totalHours = max(1, endHour - startHour)
        let totalHeight = CGFloat(totalHours) * hourHeight + 24

        GeometryReader { geo in
            let gridLeft = horizontalPadding + hourLabelWidth + 8
            let gridWidth = max(120, geo.size.width - gridLeft - horizontalPadding)

            ZStack(alignment: .topLeading) {
                // Hour & half-hour labels and dividers
                ForEach(startHour...endHour, id: \.self) { hour in
                    let y = CGFloat(hour - startHour) * hourHeight + 10

                    Text("\(hour):00")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(palette.onSurfaceVariant)
                        .frame(width: hourLabelWidth, alignment: .trailing)
                        .position(x: horizontalPadding + hourLabelWidth / 2, y: y)

                    Rectangle()
                        .fill(palette.outlineVariant.opacity(0.65))
                        .frame(width: gridWidth, height: 1)
                        .offset(x: gridLeft, y: y)

                    if hour < endHour {
                        Rectangle()
                            .fill(palette.outlineVariant.opacity(0.28))
                            .frame(width: gridWidth, height: 1)
                            .offset(x: gridLeft, y: y + halfHourHeight)
                    }
                }

                // Lesson cards positioned on the time axis
                ForEach(positionedLessons) { placed in
                    let topOffset = CGFloat(placed.startMinute - startHour * 60) * minuteHeight + 10
                    let rawHeight = CGFloat(placed.endMinute - placed.startMinute) * minuteHeight
                    let cardHeight = max(78, rawHeight - 3)
                    let colWidth = gridWidth / CGFloat(placed.columnCount)
                    let xOffset = gridLeft + CGFloat(placed.columnIndex) * colWidth

                    let matchedEvents = events.filter { ev in
                        if let t = ev.event.schoolTime, let lt = placed.item.lesson.displayStartTime {
                            return t.value == lt.value
                        }
                        return false
                    }
                    let matchedAttendance = attendances.first { att in
                        if let t = att.attendance.schoolTime, let lt = placed.item.lesson.displayStartTime {
                            return t.value == lt.value
                        }
                        return false
                    }

                    Button {
                        onSelectLesson(placed.item)
                    } label: {
                        SzkolnyTimetableLessonCard(
                            item: placed.item,
                            events: Array(matchedEvents.prefix(3)),
                            attendance: matchedAttendance,
                            palette: palette
                        )
                        .frame(width: max(60, colWidth - 3), height: cardHeight)
                    }
                    .buttonStyle(.plain)
                    .offset(x: xOffset + 1.5, y: topOffset + 1.5)
                }

                // Live Current Time Indicator (`timeIndicatorMarker` + `timeIndicator`)
                if isToday {
                    let syncedNow = SchoolTime.now(date: nowDate.addingTimeInterval(TimeInterval(bellSyncOffsetSeconds)))
                    let nowMinutes = Double(syncedNow.inSeconds) / 60.0
                    let startMinutes = Double(startHour * 60)
                    let endMinutes = Double(endHour * 60)
                    if nowMinutes >= startMinutes && nowMinutes <= endMinutes {
                        let y = CGFloat(nowMinutes - startMinutes) * minuteHeight + 10

                        HStack(spacing: 0) {
                            Image(systemName: "arrowtriangle.right.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(palette.tertiary)
                            Rectangle()
                                .fill(palette.tertiary)
                                .frame(height: 1.5)
                        }
                        .frame(width: geo.size.width - horizontalPadding * 2)
                        .offset(x: horizontalPadding, y: y - 6)
                    }
                }
            }
        }
        .frame(height: totalHeight)
    }
}

/// Exact SwiftUI port of `szkolny-android/res/layout/timetable_lesson.xml`.
private struct SzkolnyTimetableLessonCard: View {
    let item: LessonFull
    let events: [EventFull]
    let attendance: AttendanceFull?
    let palette: SzkolnyPalette

    var body: some View {
        let isCancelled = item.lesson.isCancelled
        let hasAnnotation = item.annotationText != nil

        VStack(alignment: .leading, spacing: 2) {
            // Top row: Subject name + Unread dot + Attendance icon + Large lesson number + Event dots
            HStack(alignment: .top, spacing: 6) {
                Text(item.subjectName.isEmpty ? "Lekcja" : item.subjectName)
                    .font(.subheadline.weight(.semibold))
                    .strikethrough(isCancelled)
                    .foregroundStyle(isCancelled ? palette.onSurfaceVariant : palette.primary)
                    .lineLimit(hasAnnotation ? 1 : 2)
                    .minimumScaleFactor(0.85)
                    .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .trailing, spacing: 3) {
                    HStack(spacing: 5) {
                        if !item.seen && item.lesson.type != LessonRecord.typeNormal {
                            UnreadDotView(size: 9)
                        }

                        if let attendance {
                            Circle()
                                .fill(Color(argbHex: attendance.attendance.typeColor ?? 0xFF4CAF50))
                                .frame(width: 14, height: 14)
                                .overlay(
                                    Text(attendance.attendance.typeSymbol.prefix(1))
                                        .font(.system(size: 8, weight: .bold))
                                        .foregroundStyle(.white)
                                )
                        }

                        if let num = item.lesson.displayLessonNumber {
                            Text("\(num)")
                                .font(.title3.weight(.semibold).monospacedDigit())
                                .foregroundStyle(isCancelled ? palette.onSurfaceVariant : palette.onSurface)
                        }
                    }

                    if !events.isEmpty {
                        HStack(spacing: 3) {
                            ForEach(events) { ev in
                                Circle()
                                    .fill(Color(argbHex: ev.typeColor))
                                    .frame(width: 8, height: 8)
                            }
                        }
                    }
                }
            }

            Spacer(minLength: 2)

            // Bottom row: detailsFirst + detailsSecond | error Chip annotation
            HStack(alignment: .bottom, spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(detailsFirst)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(palette.onSurfaceVariant)
                        .lineLimit(1)

                    if !detailsSecond.isEmpty {
                        Text(detailsSecond)
                            .font(.caption2)
                            .foregroundStyle(palette.onSurfaceVariant.opacity(0.9))
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if let annotation = item.annotationText {
                    Text(annotation)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.onError)
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(palette.error, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                } else if item.isManualOverride {
                    Text("Własna")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.onSecondaryContainer)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(palette.secondaryContainer, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            palette.surfaceContainerHigh,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(
                    isCancelled ? palette.error.opacity(0.35) : palette.outlineVariant.opacity(0.35),
                    lineWidth: 0.75
                )
        )
    }

    private var detailsFirst: String {
        var parts: [String] = []
        if let s = item.lesson.displayStartTime?.formattedHM,
           let e = item.lesson.displayEndTime?.formattedHM {
            parts.append("\(s) - \(e)")
        }
        if let room = item.lesson.displayClassroom, !room.isEmpty {
            parts.append(room)
        }
        return parts.joined(separator: " • ")
    }

    private var detailsSecond: String {
        var parts: [String] = []
        if !item.teacherName.isEmpty { parts.append(item.teacherName) }
        if !item.teamName.isEmpty { parts.append(item.teamName) }
        return parts.joined(separator: " • ")
    }
}
