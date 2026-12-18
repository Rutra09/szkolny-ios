// szkolny-ios/Sources/SzkolnyApp/Features/Home/HomeView.swift

import SwiftUI
import SzkolnyCore

public struct HomeView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    @State private var luckyNumber: LuckyNumberRecord?
    @State private var todayLessons: [LessonFull] = []
    @State private var nextDayDate: SchoolDate?
    @State private var nextDayLessons: [LessonFull] = []
    @State private var recentGrades: [GradeFull] = []
    @State private var upcomingEvents: [EventFull] = []
    @State private var notes: [NoteRecord] = []

    @State private var attendancePct: Double = 100
    @State private var attendanceCounted: Int = 0
    @State private var attendanceBuckets: [AttendanceStatBucket] = []

    @State private var showLayoutEditor = false
    @State private var showCountdownSheet = false
    @State private var showBellSyncSheet = false
    @State private var showAddNoteSheet = false
    @State private var markAllReadHapticCounter = 0

    public init() {}

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        ScrollView {
            VStack(spacing: 12) {
                ForEach(visibleCardOrder) { cardType in
                    cardView(for: cardType)
                }

                if visibleCardOrder.isEmpty {
                    EmptyStateView(
                        systemImage: "rectangle.grid.1x2",
                        title: "Brak widocznych kart",
                        subtitle: "Dotknij przycisku poniżej, aby włączyć karty ekranu głównego."
                    )
                    .padding(.vertical, 24)
                }

                // Bottom configuration hint footer matching `fragment_home.xml`
                Divider()
                    .overlay(palette.outlineVariant)
                    .padding(.top, 4)

                HStack(spacing: 12) {
                    Text("Możesz dodać, usunąć lub zmienić kolejność kart ekranu głównego.")
                        .font(.caption)
                        .foregroundStyle(palette.onSurfaceVariant)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        showLayoutEditor = true
                    } label: {
                        Text("Dostosuj")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(palette.onSecondaryContainer)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 9)
                            .background(palette.secondaryContainer, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.bottom, 12)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
        .background(palette.background)
        .navigationTitle("Szkolny.eu")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    appState.showSearchSheet = true
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .accessibilityLabel("Szukaj")

                Button {
                    Task { await appState.syncActiveProfile() }
                } label: {
                    if appState.isSyncing {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .disabled(appState.isSyncing)
                .accessibilityLabel("Synchronizuj")

                Menu {
                    if totalUnseenCount > 0 {
                        Button {
                            Task {
                                await appState.markEverythingAsRead()
                                markAllReadHapticCounter += 1
                            }
                        } label: {
                            Label("Oznacz wszystko jako przeczytane (\(totalUnseenCount))", systemImage: "eye")
                        }
                    }

                    Button {
                        showLayoutEditor = true
                    } label: {
                        Label("Dostosuj karty Start", systemImage: "slider.horizontal.3")
                    }

                    Button {
                        appState.showLogsSheet = true
                    } label: {
                        Label("Logi diagnostyczne", systemImage: "doc.text.magnifyingglass")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Więcej opcji")
            }
        }
        .refreshable {
            await appState.syncActiveProfile()
        }
        .task(id: "\(appState.activeProfile?.id ?? -1)-\(appState.dataVersion)") {
            loadDashboardData()
        }
        .sensoryFeedback(.success, trigger: markAllReadHapticCounter)
        .sheet(isPresented: $showLayoutEditor) {
            HomeLayoutEditorSheet()
        }
        .sheet(isPresented: $showCountdownSheet) {
            LessonCountdownSheet(todayLessons: todayLessons)
        }
        .sheet(isPresented: $showBellSyncSheet) {
            NavigationStack {
                BellSyncView()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Zamknij") {
                                showBellSyncSheet = false
                            }
                        }
                    }
            }
        }
        .sheet(isPresented: $showAddNoteSheet) {
            NoteEditorSheet()
        }
    }

    private var visibleCardOrder: [HomeCardType] {
        appState.settings.homeCardsOrder.filter { appState.settings.enabledHomeCards.contains($0) }
    }

    private var totalUnseenCount: Int {
        appState.unseenCounts.values.reduce(0, +)
    }

    @ViewBuilder
    private func cardView(for type: HomeCardType) -> some View {
        switch type {
        case .luckyNumber:
            HomeLuckyNumberCard(
                luckyNumber: luckyNumber,
                studentNumber: appState.activeProfile?.studentNumber ?? -1
            )
        case .timetable:
            HomeTimetableCard(
                todayLessons: todayLessons,
                nextDayDate: nextDayDate,
                nextDayLessons: nextDayLessons,
                onOpenBellSync: { showBellSyncSheet = true },
                onOpenCountdown: { showCountdownSheet = true },
                onOpenTimetable: { appState.selectedNavTarget = .timetable }
            )
        case .attendance:
            HomeAttendanceCard(
                percentage: attendancePct,
                totalCounted: attendanceCounted,
                buckets: attendanceBuckets,
                accentColor: AppTheme.accentColor(for: appState.settings.colorTheme),
                onOpenAttendance: { appState.selectedNavTarget = .attendance }
            )
        case .grades:
            HomeGradesCard(
                recentGrades: recentGrades,
                onOpenGrades: { appState.selectedNavTarget = .grades }
            )
        case .events:
            HomeEventsCard(
                upcomingEvents: upcomingEvents,
                onOpenAgenda: { appState.selectedNavTarget = .agenda },
                onOpenHomework: { appState.selectedNavTarget = .homework }
            )
        case .notes:
            HomeNotesCard(
                notes: notes,
                onAddNote: { showAddNoteSheet = true },
                onOpenNotes: { appState.selectedNavTarget = .notes }
            )
        }
    }

    private func loadDashboardData() {
        guard let profile = appState.activeProfile else {
            luckyNumber = nil
            todayLessons = []
            nextDayDate = nil
            nextDayLessons = []
            recentGrades = []
            upcomingEvents = []
            notes = []
            attendancePct = 100
            attendanceCounted = 0
            attendanceBuckets = []
            return
        }

        let profileId = profile.id
        let today = SchoolDate.today()
        luckyNumber = try? appState.schoolMetaRepo.nearestLuckyNumber(profileId: profileId, fromDate: today)

        let windowLessons = (try? appState.timetableRepo.lessons(profileId: profileId, from: today, to: today.addingDays(7))) ?? []
        let manual = (try? appState.timetableRepo.manualEntries(profileId: profileId)) ?? []
        let subjects = (try? appState.schoolMetaRepo.subjectsMap(profileId: profileId)) ?? [:]
        let teachersList = (try? appState.schoolMetaRepo.teachers(profileId: profileId)) ?? []
        let teachers = Dictionary(uniqueKeysWithValues: teachersList.map { ($0.id, $0) })
        let teamsList = (try? appState.schoolMetaRepo.teams(profileId: profileId)) ?? []
        let teams = Dictionary(uniqueKeysWithValues: teamsList.map { ($0.id, $0) })

        func lessons(for date: SchoolDate) -> [LessonFull] {
            appState.timetableManager.lessonsForDay(
                date: date,
                lessons: windowLessons,
                manualEntries: manual,
                subjects: subjects,
                teachers: teachers,
                teams: teams
            )
        }

        todayLessons = lessons(for: today)
        let recommended = appState.timetableManager.recommendedDisplayDate(
            today: today,
            lessonsForDate: lessons(for:),
            bellSyncOffsetSeconds: appState.settings.bellSyncOffsetSeconds
        )
        if recommended.date != today {
            nextDayDate = recommended.date
            nextDayLessons = lessons(for: recommended.date)
        } else {
            nextDayDate = nil
            nextDayLessons = []
        }

        let allGrades = (try? appState.gradeRepo.grades(profileId: profileId)) ?? []
        let sevenDaysAgoMillis = today.addingDays(-7).millis
        let recentSevenDays = allGrades.filter {
            $0.grade.type != GradeRecord.typeNoGrade && $0.grade.addedDate >= sevenDaysAgoMillis
        }
        recentGrades = recentSevenDays.isEmpty
            ? allGrades.filter { $0.grade.type != GradeRecord.typeNoGrade }.prefix(12).map { $0 }
            : recentSevenDays

        let semIndex = profile.currentSemester == 2 ? 2 : 1
        let attendanceRecords = (try? appState.attendanceRepo.attendances(profileId: profileId)) ?? []
        let attStats = appState.attendanceManager.overallStats(records: attendanceRecords, semester: semIndex)
        attendancePct = attStats.percentage
        attendanceCounted = attStats.totalCounted
        attendanceBuckets = attStats.buckets

        let allEvents = (try? appState.agendaRepo.events(profileId: profileId)) ?? []
        upcomingEvents = allEvents.filter { item in
            item.event.schoolDate >= today && !(item.event.isHomework && item.event.isDone)
        }

        notes = (try? appState.userContentRepo.notes(profileId: profileId)) ?? []
    }
}

// MARK: - Home Layout Editor Sheet

private struct HomeLayoutEditorSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var orderedCards: [HomeCardType] = []
    @State private var enabledCards: Set<HomeCardType> = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(orderedCards) { card in
                        HStack {
                            Toggle(card.title, isOn: Binding(
                                get: { enabledCards.contains(card) },
                                set: { isOn in
                                    if isOn {
                                        enabledCards.insert(card)
                                    } else {
                                        enabledCards.remove(card)
                                    }
                                    appState.settings.enabledHomeCards = enabledCards
                                }
                            ))
                        }
                    }
                    .onMove { indices, newOffset in
                        orderedCards.move(fromOffsets: indices, toOffset: newOffset)
                        appState.settings.homeCardsOrder = orderedCards
                    }
                } header: {
                    Text("Karty ekranu głównego")
                } footer: {
                    Text("Przeciągnij karty, aby zmienić ich kolejność na ekranie głównym.")
                }

                Section {
                    Button("Przywróć układ domyślny") {
                        orderedCards = HomeCardType.allCases
                        enabledCards = Set(HomeCardType.allCases)
                        appState.settings.homeCardsOrder = orderedCards
                        appState.settings.enabledHomeCards = enabledCards
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Dostosuj karty")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gotowe") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                let currentOrder = appState.settings.homeCardsOrder
                let missing = HomeCardType.allCases.filter { !currentOrder.contains($0) }
                orderedCards = currentOrder + missing
                enabledCards = appState.settings.enabledHomeCards
            }
        }
    }
}

// MARK: - Full-Screen Szkolny.eu Counter Activity Sheet (`activity_counter.xml`)

private struct LessonCountdownSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    let todayLessons: [LessonFull]

    var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1.0)) { context in
                let status = appState.timetableManager.liveStatus(
                    todayLessons: todayLessons,
                    bellSyncOffsetSeconds: appState.settings.bellSyncOffsetSeconds,
                    now: context.date
                )

                VStack(spacing: 24) {
                    Spacer()

                    switch status {
                    case .activeLesson(let lesson, let remainingSeconds, let progress):
                        Text("Do końca lekcji")
                            .font(.title3.weight(.medium))
                            .foregroundStyle(palette.onSurfaceVariant)

                        Text(TimetableManager.formatCountdown(remainingSeconds))
                            .font(.system(size: 64, weight: .light).monospacedDigit())
                            .foregroundStyle(palette.primary)

                        ProgressView(value: max(0, min(1, progress)), total: 1.0)
                            .progressViewStyle(.linear)
                            .tint(palette.primary)
                            .padding(.horizontal, 36)

                        VStack(spacing: 6) {
                            Text(lesson.subjectName.isEmpty ? "Lekcja" : lesson.subjectName)
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(palette.onSurface)
                                .multilineTextAlignment(.center)
                            if let room = lesson.lesson.displayClassroom, !room.isEmpty {
                                Text("Sala \(room)")
                                    .font(.body)
                                    .foregroundStyle(palette.onSurfaceVariant)
                            }
                            if let start = lesson.lesson.displayStartTime?.formattedHM,
                               let end = lesson.lesson.displayEndTime?.formattedHM {
                                Text("\(start) – \(end)")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(palette.onSurfaceVariant)
                            }
                        }

                    case .breakBeforeLesson(let nextLesson, let remainingSeconds):
                        Text("Przerwa • do lekcji")
                            .font(.title3.weight(.medium))
                            .foregroundStyle(palette.onSurfaceVariant)

                        Text(TimetableManager.formatCountdown(remainingSeconds))
                            .font(.system(size: 64, weight: .light).monospacedDigit())
                            .foregroundStyle(palette.primary)

                        VStack(spacing: 6) {
                            Text("Następna: \(nextLesson.subjectName)")
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(palette.onSurface)
                                .multilineTextAlignment(.center)
                            if let room = nextLesson.lesson.displayClassroom, !room.isEmpty {
                                Text("Sala \(room)")
                                    .font(.body)
                                    .foregroundStyle(palette.onSurfaceVariant)
                            }
                        }

                    case .afterLessons:
                        SzkolnyCircleIcon(systemImage: "checkmark", size: 64)
                        Text("Dzisiejsze lekcje już się zakończyły")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(palette.primary)

                    case .noLessonsToday:
                        SzkolnyCircleIcon(systemImage: "calendar", size: 64)
                        Text("Brak lekcji w dniu dzisiejszym")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(palette.primary)
                    }

                    Spacer()

                    if appState.settings.bellSyncOffsetSeconds != 0 {
                        Text("Przesunięcie dzwonków: \(appState.settings.bellSyncOffsetSeconds > 0 ? "+" : "")\(appState.settings.bellSyncOffsetSeconds) s")
                            .font(.caption)
                            .foregroundStyle(palette.onSurfaceVariant)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(palette.background)
            }
            .navigationTitle("Odliczanie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zamknij") {
                        dismiss()
                    }
                }
            }
        }
    }
}
