// szkolny-ios/Sources/SzkolnyApp/Features/Home/HomeView.swift

import SwiftUI
import SzkolnyCore

public struct HomeView: View {
    @Environment(AppState.self) private var appState

    @State private var luckyNumber: LuckyNumberRecord?
    @State private var todayLessons: [LessonFull] = []
    @State private var recentGrades: [GradeFull] = []
    @State private var upcomingEvents: [EventFull] = []
    @State private var notes: [NoteRecord] = []

    @State private var showLayoutEditor = false
    @State private var showCountdownSheet = false

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let profile = appState.activeProfile {
                    profileHeaderCard(profile)
                    unseenSummaryRow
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
        .navigationTitle("Start")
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
                    appState.showSearchSheet = true
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .accessibilityLabel("Szukaj")

                Button {
                    showLayoutEditor = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }
                .accessibilityLabel("Dostosuj ekran startowy")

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
            }
        }
        .refreshable {
            await appState.syncActiveProfile()
        }
        .task(id: "\(appState.activeProfile?.id ?? -1)-\(appState.dataVersion)") {
            loadDashboardData()
        }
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
        HStack(spacing: 14) {
            ProfileAvatarView(name: profile.studentNameLong, size: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text(profile.studentNameLong)
                    .font(.headline)
                HStack(spacing: 8) {
                    if let className = profile.studentClassName, !className.isEmpty {
                        Label("Klasa \(className)", systemImage: "person.3")
                    }
                    if profile.studentNumber > 0 {
                        Label("Nr \(profile.studentNumber)", systemImage: "number")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                appState.selectedNavTarget = .notifications
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "bell.fill")
                        .font(.title3)
                        .foregroundStyle(Color.accentColor)
                        .padding(8)
                        .background(Color.accentColor.opacity(0.12), in: Circle())
                    if totalUnseenCount > 0 {
                        UnreadDotView()
                            .offset(x: 2, y: -2)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Powiadomienia")
        }
        .padding(16)
        .background(AppTheme.cardBackground, in: RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                .stroke(AppTheme.subtleBorder, lineWidth: 0.5)
        )
    }

    @ViewBuilder
    private var unseenSummaryRow: some View {
        let gradesCount = appState.unseenCounts[.grade] ?? 0
        let msgCount = appState.unseenCounts[.message] ?? 0
        let annCount = appState.unseenCounts[.announcement] ?? 0
        let noticeCount = appState.unseenCounts[.notice] ?? 0

        if gradesCount + msgCount + annCount + noticeCount > 0 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if gradesCount > 0 {
                        quickBadgeChip(title: "Nowe oceny: \(gradesCount)", systemImage: "graduationcap.fill", target: .grades)
                    }
                    if msgCount > 0 {
                        quickBadgeChip(title: "Wiadomości: \(msgCount)", systemImage: "envelope.fill", target: .messages)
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
                onOpenCountdown: { showCountdownSheet = true },
                onOpenTimetable: { appState.selectedNavTarget = .timetable }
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
        guard let profileId = appState.activeProfile?.id else {
            luckyNumber = nil
            todayLessons = []
            recentGrades = []
            upcomingEvents = []
            notes = []
            return
        }

        let today = SchoolDate.today()
        luckyNumber = try? appState.schoolMetaRepo.nearestLuckyNumber(profileId: profileId, fromDate: today)

        let rawLessons = (try? appState.timetableRepo.lessons(profileId: profileId, date: today)) ?? []
        let manual = (try? appState.timetableRepo.manualEntries(profileId: profileId)) ?? []
        let subjects = (try? appState.schoolMetaRepo.subjectsMap(profileId: profileId)) ?? [:]
        let teachersList = (try? appState.schoolMetaRepo.teachers(profileId: profileId)) ?? []
        let teachers = Dictionary(uniqueKeysWithValues: teachersList.map { ($0.id, $0) })
        let teamsList = (try? appState.schoolMetaRepo.teams(profileId: profileId)) ?? []
        let teams = Dictionary(uniqueKeysWithValues: teamsList.map { ($0.id, $0) })

        todayLessons = appState.timetableManager.lessonsForDay(
            date: today,
            lessons: rawLessons,
            manualEntries: manual,
            subjects: subjects,
            teachers: teachers,
            teams: teams
        )

        recentGrades = ((try? appState.gradeRepo.grades(profileId: profileId)) ?? [])
            .filter { $0.grade.type == GradeRecord.typeNormal || $0.grade.type == GradeRecord.typePointAvg || $0.grade.type == GradeRecord.typePointSum }

        let allEvents = (try? appState.agendaRepo.events(profileId: profileId)) ?? []
        upcomingEvents = allEvents.filter { item in
            item.event.schoolDate >= today && !(item.event.isHomework && item.event.isDone)
        }

        notes = (try? appState.userContentRepo.notes(profileId: profileId)) ?? []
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
                        ZStack {
                            Circle()
                                .stroke(Color.accentColor.opacity(0.18), lineWidth: 16)
                                .frame(width: 240, height: 240)

                            Circle()
                                .trim(from: 0, to: max(0, min(1, progress)))
                                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .frame(width: 240, height: 240)

                            VStack(spacing: 6) {
                                Text("KONIEC LEKCJI ZA")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Text(TimetableManager.formatCountdown(remainingSeconds))
                                    .font(.system(size: 46, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(Color.accentColor)
                                Text("\(Int((max(0, min(1, progress)) * 100).rounded()))%")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }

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
                        ZStack {
                            Circle()
                                .stroke(Color.orange.opacity(0.22), lineWidth: 16)
                                .frame(width: 240, height: 240)
                            VStack(spacing: 6) {
                                Text("PRZERWA")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.orange)
                                Text(TimetableManager.formatCountdown(remainingSeconds))
                                    .font(.system(size: 46, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(.orange)
                                Text("do rozpoczęcia")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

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
