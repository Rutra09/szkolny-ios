// szkolny-ios/Sources/SzkolnyApp/Features/Home/HomeView.swift

import SwiftUI
import SzkolnyCore

public struct HomeView: View {
    @Environment(AppState.self) private var appState

    @State private var luckyNumber: LuckyNumberRecord?
    @State private var todayLessons: [LessonFull] = []
    @State private var nextDayDate: SchoolDate?
    @State private var nextDayLessons: [LessonFull] = []
    @State private var recentGrades: [GradeFull] = []
    @State private var upcomingEvents: [EventFull] = []
    @State private var notes: [NoteRecord] = []

    @State private var overallGPA: Float?
    @State private var attendancePct: Double = 100
    @State private var attendanceCounted: Int = 0
    @State private var attendanceBuckets: [AttendanceStatBucket] = []
    @State private var friendsCount: Int = 0

    @State private var showLayoutEditor = false
    @State private var showCountdownSheet = false
    @State private var markAllReadHapticCounter = 0

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let profile = appState.activeProfile {
                    profileHeaderCard(profile)
                    unseenSummaryRow
                    quickBentoGrid
                }

                ForEach(visibleCardOrder) { cardType in
                    cardView(for: cardType)
                }

                if visibleCardOrder.isEmpty {
                    EmptyStateView(
                        systemImage: "rectangle.grid.1x2",
                        title: "Brak widocznych kart",
                        subtitle: "Dotknij ikony układu w prawym górnym rogu, aby włączyć karty ekranu startowego."
                    )
                    .padding(.vertical, 32)
                }
            }
            .padding()
        }
        .background(AppTheme.pageBackground)
        .navigationTitle("Szkolny.eu")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if let profile = appState.activeProfile {
                    Button {
                        appState.showProfileSwitcher = true
                    } label: {
                        HStack(spacing: 6) {
                            ProfileAvatarView(name: profile.studentNameLong, size: 28)
                            Text(profile.studentNameShort)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            Image(systemName: "chevron.down")
                                .font(.caption2.weight(.semibold))
                        }
                    }
                }
            }

            ToolbarItemGroup(placement: .topBarTrailing) {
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
                            Label("Oznacz wszystko jako przeczytane (\(totalUnseenCount))", systemImage: "checkmark.circle.fill")
                        }
                    }

                    Button {
                        appState.showSearchSheet = true
                    } label: {
                        Label("Szukaj w dzienniku", systemImage: "magnifyingglass")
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
    }

    private var visibleCardOrder: [HomeCardType] {
        appState.settings.homeCardsOrder.filter { appState.settings.enabledHomeCards.contains($0) }
    }

    private var totalUnseenCount: Int {
        appState.unseenCounts.values.reduce(0, +)
    }

    private func profileHeaderCard(_ profile: ProfileRecord) -> some View {
        let theme = appState.settings.colorTheme
        let firstName = profile.studentNameLong
            .split(whereSeparator: { $0.isWhitespace })
            .first
            .map(String.init) ?? profile.studentNameShort

        return HStack(spacing: 14) {
            ProfileAvatarView(name: profile.studentNameLong, size: 50)
            VStack(alignment: .leading, spacing: 4) {
                Text("Cześć, \(firstName)!")
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                HStack(spacing: 10) {
                    if let className = profile.studentClassName, !className.isEmpty {
                        Label("Klasa \(className)", systemImage: "person.3.fill")
                    }
                    if profile.studentNumber > 0 {
                        Label("Nr \(profile.studentNumber)", systemImage: "number")
                    }
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.88))
            }
            Spacer()
            Button {
                appState.selectedNavTarget = .notifications
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "bell.fill")
                        .font(.title3)
                        .foregroundStyle(.white)
                        .padding(10)
                        .background(Color.white.opacity(0.18), in: Circle())
                    if totalUnseenCount > 0 {
                        Text("\(min(totalUnseenCount, 99))")
                            .font(.system(size: 10, weight: .bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Color.red, in: Capsule())
                            .offset(x: 4, y: -4)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Powiadomienia")
        }
        .padding(16)
        .background(
            AppTheme.heroGradient(for: theme),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.24), lineWidth: 0.75)
        )
        .shadow(color: AppTheme.accentColor(for: theme).opacity(0.24), radius: 12, y: 6)
    }

    @ViewBuilder
    private var unseenSummaryRow: some View {
        let gradesCount = appState.unseenCounts[.grade] ?? 0
        let msgCount = appState.unseenCounts[.message] ?? 0
        let annCount = appState.unseenCounts[.announcement] ?? 0
        let noticeCount = appState.unseenCounts[.notice] ?? 0
        let attendanceCount = appState.unseenCounts[.attendance] ?? 0

        if totalUnseenCount > 0 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button {
                        Task {
                            await appState.markEverythingAsRead()
                            markAllReadHapticCounter += 1
                        }
                    } label: {
                        Label("Odczytaj wszystko (\(totalUnseenCount))", systemImage: "checkmark.circle.fill")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.accentColor, in: Capsule())
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)

                    if gradesCount > 0 {
                        quickBadgeChip(title: "Oceny: \(gradesCount)", systemImage: "graduationcap.fill", target: .grades)
                    }
                    if msgCount > 0 {
                        quickBadgeChip(title: "Wiadomości: \(msgCount)", systemImage: "envelope.fill", target: .messages)
                    }
                    if attendanceCount > 0 {
                        quickBadgeChip(title: "Frekwencja: \(attendanceCount)", systemImage: "checkmark.circle.fill", target: .attendance)
                    }
                    if annCount > 0 {
                        quickBadgeChip(title: "Ogłoszenia: \(annCount)", systemImage: "megaphone.fill", target: .announcements)
                    }
                    if noticeCount > 0 {
                        quickBadgeChip(title: "Uwagi: \(noticeCount)", systemImage: "star.bubble.fill", target: .behaviour)
                    }
                }
            }
        }
    }

    private func quickBadgeChip(title: String, systemImage: String, target: NavTarget) -> some View {
        Button {
            appState.selectedNavTarget = target
        } label: {
            Label(title, systemImage: systemImage)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.accentColor.opacity(0.14), in: Capsule())
                .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
    }

    private var quickBentoGrid: some View {
        let columns = [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12)
        ]
        let accent = AppTheme.accentColor(for: appState.settings.colorTheme)
        let attColor: Color = attendanceCounted == 0 ? accent : (attendancePct < 50 ? .red : (attendancePct < 75 ? .orange : .green))
        let gpaStr = overallGPA.map { String(format: "%.2f", $0) } ?? "—"
        let msgUnseen = appState.unseenCounts[.message] ?? 0
        let gradeUnseen = appState.unseenCounts[.grade] ?? 0

        return LazyVGrid(columns: columns, spacing: 12) {
            HomeBentoTile(
                title: "Frekwencja",
                value: attendanceCounted > 0 ? String(format: "%.1f%%", attendancePct) : "—",
                subtitle: attendanceCounted > 0 ? "Zajęć: \(attendanceCounted)" : "Otwórz statystyki",
                systemImage: "checkmark.circle.fill",
                tint: attColor,
                badgeCount: appState.unseenCounts[.attendance] ?? 0
            ) {
                appState.selectedNavTarget = .attendance
            }

            HomeBentoTile(
                title: "Oceny",
                value: gpaStr,
                subtitle: "Średnia w okresie",
                systemImage: "graduationcap.fill",
                tint: .indigo,
                badgeCount: gradeUnseen
            ) {
                appState.selectedNavTarget = .grades
            }

            HomeBentoTile(
                title: "Wiadomości",
                value: msgUnseen > 0 ? "\(msgUnseen) nowe" : "Skrzynka",
                subtitle: "Otwórz pocztę",
                systemImage: "envelope.fill",
                tint: .blue,
                badgeCount: msgUnseen
            ) {
                appState.selectedNavTarget = .messages
            }

            HomeBentoTile(
                title: "Znajomi",
                value: "\(friendsCount)",
                subtitle: friendsCount == 0 ? "Dodaj plan znajomych" : "Okienka i plany",
                systemImage: "person.2.wave.2.fill",
                tint: .purple
            ) {
                appState.selectedNavTarget = .friends
            }
        }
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
            overallGPA = nil
            attendancePct = 100
            attendanceCounted = 0
            attendanceBuckets = []
            friendsCount = 0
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
        recentGrades = allGrades.filter {
            $0.grade.type == GradeRecord.typeNormal || $0.grade.type == GradeRecord.typePointAvg || $0.grade.type == GradeRecord.typePointSum
        }

        let subjectArray = Array(subjects.values)
        let built = appState.gradesManager.buildSummaries(
            grades: allGrades,
            subjects: subjectArray,
            config: appState.settings.gradesConfig
        )
        let semIndex = profile.currentSemester == 2 ? 2 : 1
        var sum: Float = 0
        var count: Float = 0
        for s in built.subjects {
            let sem = s.semesters.first { $0.number == semIndex }
            let val = sem?.finalGrade?.grade.value ?? sem?.averages.normalAvg
            if let val, val > 0 {
                sum += val
                count += 1
            }
        }
        overallGPA = count > 0 ? (sum / count) : built.yearAverages.normalAvg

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
        friendsCount = ((try? appState.userContentRepo.friends(profileId: profileId)) ?? []).count
    }
}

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
                    Text("Karty ekranu startowego")
                } footer: {
                    Text("Przeciągnij karty, aby zmienić ich kolejność na ekranie startowym.")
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
            .navigationTitle("Układ ekranu Start")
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

private struct LessonCountdownSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let todayLessons: [LessonFull]

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1.0)) { context in
                let status = appState.timetableManager.liveStatus(
                    todayLessons: todayLessons,
                    bellSyncOffsetSeconds: appState.settings.bellSyncOffsetSeconds,
                    now: context.date
                )

                VStack(spacing: 28) {
                    Spacer()

                    switch status {
                    case .activeLesson(let lesson, let remainingSeconds, let progress):
                        CircularGaugeView(
                            progress: progress,
                            ringColor: Color.accentColor,
                            lineWidth: 16,
                            size: 240,
                            primaryText: TimetableManager.formatCountdown(remainingSeconds),
                            secondaryText: "do końca lekcji"
                        )

                        VStack(spacing: 6) {
                            Text(lesson.subjectName.isEmpty ? "Lekcja" : lesson.subjectName)
                                .font(.title2.bold())
                                .multilineTextAlignment(.center)
                            if !lesson.teacherName.isEmpty {
                                Text(lesson.teacherName)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            HStack(spacing: 12) {
                                if let start = lesson.lesson.displayStartTime?.formattedHM,
                                   let end = lesson.lesson.displayEndTime?.formattedHM {
                                    Label("\(start) – \(end)", systemImage: "clock")
                                }
                                if let room = lesson.lesson.displayClassroom, !room.isEmpty {
                                    Label("Sala \(room)", systemImage: "door.left.hand.open")
                                }
                            }
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        }

                    case .breakBeforeLesson(let nextLesson, let remainingSeconds):
                        CircularGaugeView(
                            progress: 1.0,
                            ringColor: .orange,
                            lineWidth: 16,
                            size: 240,
                            primaryText: TimetableManager.formatCountdown(remainingSeconds),
                            secondaryText: "przerwa"
                        )

                        VStack(spacing: 6) {
                            Text("Następna lekcja: \(nextLesson.subjectName)")
                                .font(.title3.bold())
                                .multilineTextAlignment(.center)
                            if let room = nextLesson.lesson.displayClassroom, !room.isEmpty {
                                Label("Sala \(room)", systemImage: "door.left.hand.open")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }

                    case .afterLessons:
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 72))
                            .foregroundStyle(.green)
                        Text("Lekcje na dziś zakończone")
                            .font(.title2.bold())

                    case .noLessonsToday:
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 72))
                            .foregroundStyle(.yellow)
                        Text("Brak lekcji w dniu dzisiejszym")
                            .font(.title2.bold())
                    }

                    Spacer()

                    if appState.settings.bellSyncOffsetSeconds != 0 {
                        Text("Przesunięcie dzwonków: \(appState.settings.bellSyncOffsetSeconds > 0 ? "+" : "")\(appState.settings.bellSyncOffsetSeconds) s")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(AppTheme.pageBackground)
            }
            .navigationTitle("Odliczanie lekcji")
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
