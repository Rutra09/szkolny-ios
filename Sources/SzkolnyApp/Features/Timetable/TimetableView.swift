// szkolny-ios/Sources/SzkolnyApp/Features/Timetable/TimetableView.swift

import SwiftUI
import SzkolnyCore

public struct TimetableView: View {
    @Environment(AppState.self) private var appState
    @Namespace private var dayPillNamespace

    @State private var selectedWeekMonday: SchoolDate = SchoolDate.today().mondayOfWeek()
    @State private var selectedDate: SchoolDate = SchoolDate.today()
    @State private var weekLessons: [LessonFull] = []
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
        VStack(spacing: 0) {
            weekSwitcherHeader
            dayStrip
            if autoSwitchReason != .today && selectedDate != SchoolDate.today() {
                autoSwitchBanner
            }
            Divider()
            lessonsContent
        }
        .navigationTitle("Plan lekcji")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    Task {
                        await appState.syncActiveProfile(features: [.timetable], weekStart: selectedWeekMonday)
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(appState.isSyncing)
                .accessibilityLabel("Odśwież tydzień")

                Button {
                    showAddManualSheet = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Dodaj własną lekcję")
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

    private var autoSwitchBanner: some View {
        let accent = AppTheme.accentColor(for: appState.settings.colorTheme)
        let msg = autoSwitchReason == .afterTodayLessons
            ? "Dzisiejsze lekcje się skończyły — pokazuję \(selectedDate.weekdayNamePL.lowercased())"
            : "Dzień wolny — pokazuję \(selectedDate.weekdayNamePL.lowercased())"

        return HStack(spacing: 8) {
            Image(systemName: "arrow.uturn.forward.circle.fill")
                .foregroundStyle(accent)
            Text(msg)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            Button("Dziś") {
                let today = SchoolDate.today()
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    selectedWeekMonday = today.mondayOfWeek()
                    selectedDate = today
                    autoSwitchReason = .today
                }
            }
            .font(.caption.weight(.bold))
            .buttonStyle(.bordered)
            .controlSize(.mini)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(accent.opacity(0.08))
    }

    private var weekSwitcherHeader: some View {
        let weekSunday = selectedWeekMonday.addingDays(6)
        let accent = AppTheme.accentColor(for: appState.settings.colorTheme)

        return HStack(spacing: 12) {
            Button {
                shiftWeek(by: -7)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .padding(8)
                    .background(.quaternary.opacity(0.6), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Poprzedni tydzień")

            Spacer()

            Button {
                let today = SchoolDate.today()
                selectedWeekMonday = today.mondayOfWeek()
                selectedDate = today
                autoSwitchReason = .today
            } label: {
                VStack(spacing: 2) {
                    Text("\(selectedWeekMonday.shortFormattedPL) – \(weekSunday.formattedPL)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    if selectedWeekMonday != SchoolDate.today().mondayOfWeek() {
                        Text("Wróć do bieżącego tygodnia")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(accent)
                    } else {
                        Text("Bieżący tydzień")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                shiftWeek(by: 7)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .padding(8)
                    .background(.quaternary.opacity(0.6), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Następny tydzień")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemGroupedBackground))
    }

    private var dayStrip: some View {
        let days = (0..<7).map { selectedWeekMonday.addingDays($0) }
        let today = SchoolDate.today()
        let accent = AppTheme.accentColor(for: appState.settings.colorTheme)

        return HStack(spacing: 6) {
            ForEach(days, id: \.value) { day in
                let isSelected = day == selectedDate
                let isToday = day == today
                let dayLessons = lessons(for: day)
                let hasChanges = dayLessons.contains { $0.lesson.isCancelled || $0.lesson.isChange }

                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        selectedDate = day
                    }
                } label: {
                    VStack(spacing: 4) {
                        Text(day.weekdayShortPL)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(isSelected ? .white : .secondary)

                        Text("\(day.day)")
                            .font(.subheadline.weight(isSelected || isToday ? .bold : .medium))
                            .foregroundStyle(isSelected ? .white : (isToday ? accent : .primary))

                        HStack(spacing: 3) {
                            if !dayLessons.isEmpty {
                                Circle()
                                    .fill(isSelected ? Color.white : (hasChanges ? Color.orange : accent))
                                    .frame(width: 5, height: 5)
                            } else {
                                Circle()
                                    .fill(Color.clear)
                                    .frame(width: 5, height: 5)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(accent.gradient)
                                .matchedGeometryEffect(id: "dayPill", in: dayPillNamespace)
                        } else if isToday {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(accent.opacity(0.12))
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemGroupedBackground))
    }

    private var lessonsContent: some View {
        let dayLessons = lessons(for: selectedDate)
        let isToday = selectedDate == SchoolDate.today()

        return Group {
            if dayLessons.isEmpty {
                ScrollView {
                    EmptyStateView(
                        systemImage: "calendar.badge.clock",
                        title: "Brak lekcji",
                        subtitle: "W dniu \(selectedDate.weekdayNamePL.lowercased()) (\(selectedDate.formattedPL)) nie zaplanowano żadnych zajęć."
                    )
                    .padding(.top, 48)
                    .frame(maxWidth: .infinity)
                }
                .background(AppTheme.pageBackground)
                .refreshable {
                    await appState.syncActiveProfile(features: [.timetable], weekStart: selectedWeekMonday)
                }
            } else {
                TimelineView(.periodic(from: .now, by: 15)) { context in
                    let status = isToday
                        ? appState.timetableManager.liveStatus(
                            todayLessons: dayLessons,
                            bellSyncOffsetSeconds: appState.settings.bellSyncOffsetSeconds,
                            now: context.date
                        )
                        : .noLessonsToday

                    List {
                        if isToday {
                            liveStatusBanner(status: status)
                        }

                        Section {
                            ForEach(dayLessons) { item in
                                let activeInfo = activeLessonInfo(for: item, in: status)
                                Button {
                                    selectedLesson = item
                                } label: {
                                    TimetableLessonRow(
                                        item: item,
                                        subjectColorHex: item.lesson.displaySubjectId.flatMap { subjectsMap[$0]?.color } ?? item.lesson.color,
                                        isActive: activeInfo.isActive,
                                        remainingSeconds: activeInfo.remainingSeconds,
                                        progress: activeInfo.progress,
                                        accentColor: AppTheme.accentColor(for: appState.settings.colorTheme)
                                    )
                                }
                                .buttonStyle(.plain)
                                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                            }
                        } header: {
                            Text("\(selectedDate.weekdayNamePL), \(selectedDate.formattedPL)")
                        }
                    }
                    .listStyle(.insetGrouped)
                    .refreshable {
                        await appState.syncActiveProfile(features: [.timetable], weekStart: selectedWeekMonday)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func liveStatusBanner(status: LiveLessonStatus) -> some View {
        let accent = AppTheme.accentColor(for: appState.settings.colorTheme)
        switch status {
        case .activeLesson(let lesson, let remainingSeconds, let progress):
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("Trwa lekcja", systemImage: "bell.and.waves.left.and.right.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(accent)
                        Spacer()
                        Text("Koniec za \(TimetableManager.formatCountdown(remainingSeconds))")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(accent)
                    }
                    Text(lesson.subjectName)
                        .font(.headline)
                    ProgressView(value: min(max(progress, 0), 1))
                        .tint(accent)
                }
                .padding(.vertical, 4)
            }
        case .breakBeforeLesson(let nextLesson, let remainingSeconds):
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.title3)
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Przerwa • Następna: \(nextLesson.subjectName)")
                            .font(.subheadline.weight(.semibold))
                        if let room = nextLesson.lesson.displayClassroom, !room.isEmpty {
                            Text("Sala \(room)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Text(TimetableManager.formatCountdown(remainingSeconds))
                        .font(.subheadline.monospacedDigit().weight(.bold))
                        .foregroundStyle(.orange)
                }
                .padding(.vertical, 4)
            }
        case .afterLessons, .noLessonsToday:
            EmptyView()
        }
    }

    private func activeLessonInfo(
        for item: LessonFull,
        in status: LiveLessonStatus
    ) -> (isActive: Bool, remainingSeconds: Int?, progress: Double?) {
        if case .activeLesson(let active, let remaining, let progress) = status,
           active.id == item.id {
            return (true, remaining, progress)
        }
        return (false, nil, nil)
    }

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
    }
}

private struct TimetableLessonRow: View {
    let item: LessonFull
    let subjectColorHex: Int?
    let isActive: Bool
    let remainingSeconds: Int?
    let progress: Double?
    let accentColor: Color

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 2) {
                if let num = item.lesson.displayLessonNumber {
                    Text("\(num)")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(isActive ? accentColor : .primary)
                } else {
                    Text("•")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                if let start = item.lesson.displayStartTime?.formattedHM {
                    Text(start)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                if let end = item.lesson.displayEndTime?.formattedHM {
                    Text(end)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(width: 44, alignment: .center)

            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(barColor)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.subjectName.isEmpty ? "Lekcja" : item.subjectName)
                        .font(.body.weight(.semibold))
                        .strikethrough(item.lesson.isCancelled)
                        .foregroundStyle(item.lesson.isCancelled ? .secondary : .primary)
                        .lineLimit(2)

                    if !item.seen {
                        UnreadDotView()
                    }

                    Spacer(minLength: 4)

                    if isActive, let remainingSeconds {
                        Text(TimetableManager.formatCountdown(remainingSeconds))
                            .font(.caption2.monospacedDigit().weight(.bold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(accentColor.opacity(0.16), in: Capsule())
                            .foregroundStyle(accentColor)
                    }
                }

                HStack(spacing: 8) {
                    if let room = item.lesson.displayClassroom, !room.isEmpty {
                        Label(room, systemImage: "door.left.hand.closed")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if !item.teacherName.isEmpty {
                        Label(item.teacherName, systemImage: "person")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                if !item.teamName.isEmpty {
                    Text(item.teamName)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                HStack(spacing: 6) {
                    if let annotation = item.annotationText {
                        Text(annotation)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(badgeColor.opacity(0.15), in: Capsule())
                            .foregroundStyle(badgeColor)
                    }

                    if item.isManualOverride {
                        Text("Własna")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.purple.opacity(0.15), in: Capsule())
                            .foregroundStyle(.purple)
                    }
                }

                if isActive, let progress {
                    ProgressView(value: min(max(progress, 0), 1))
                        .tint(accentColor)
                        .padding(.top, 2)
                }
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, isActive ? 8 : 0)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isActive ? accentColor.opacity(0.08) : Color.clear)
        )
    }

    private var barColor: Color {
        if item.lesson.isCancelled { return .red }
        if item.lesson.isChange { return .orange }
        if isActive { return accentColor }
        if let hex = subjectColorHex { return Color(argbHex: hex) }
        return accentColor
    }

    private var badgeColor: Color {
        item.lesson.isCancelled ? .red : .orange
    }
}
