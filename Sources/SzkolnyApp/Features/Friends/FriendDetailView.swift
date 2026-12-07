// szkolny-ios/Sources/SzkolnyApp/Features/Friends/FriendDetailView.swift

import SwiftUI
import SzkolnyCore

public struct FriendDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    public let friendId: Int64
    @State private var friend: FriendRecord
    @State private var selectedWeekday: Int = min(max(SchoolDate.today().weekdayIndex, 0), 4)
    @State private var myDayLessons: [LessonFull] = []
    @State private var showEditSheet = false

    private let weekdays: [(index: Int, short: String, full: String)] = [
        (0, "Pn", "Poniedziałek"),
        (1, "Wt", "Wtorek"),
        (2, "Śr", "Środa"),
        (3, "Cz", "Czwartek"),
        (4, "Pt", "Piątek")
    ]

    public init(friendId: Int64, initialFriend: FriendRecord) {
        self.friendId = friendId
        _friend = State(initialValue: initialFriend)
    }

    public var body: some View {
        let daySlots = friend.timetable
            .filter { $0.weekday == selectedWeekday }
            .sorted { $0.startTime < $1.startTime }
        let sharedBreaks = FriendTimetableHelper.sharedFreeSlots(
            myLessons: myDayLessons,
            friendSlots: friend.timetable,
            weekday: selectedWeekday
        )

        List {
            Section {
                HStack(spacing: 14) {
                    ProfileAvatarView(name: friend.name, size: 54)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(friend.displayName)
                            .font(.headline)
                        HStack(spacing: 8) {
                            if let cls = friend.className, !cls.isEmpty {
                                Label("Klasa \(cls)", systemImage: "person.3")
                            }
                            if let school = friend.schoolName, !school.isEmpty {
                                Text(school)
                                    .lineLimit(1)
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                if let phone = friend.phone, !phone.isEmpty,
                   let telURL = URL(string: "tel:\(phone.filter { $0.isNumber || $0 == "+" })") {
                    Link(destination: telURL) {
                        Label("Zadzwoń: \(phone)", systemImage: "phone.fill")
                    }
                }

                if let email = friend.email, !email.isEmpty,
                   let mailURL = URL(string: "mailto:\(email)") {
                    Link(destination: mailURL) {
                        Label("Napisz e-mail: \(email)", systemImage: "envelope.fill")
                    }
                }

                if let notes = friend.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if !friend.timetable.isEmpty {
                Section("Dzień tygodnia") {
                    Picker("Dzień", selection: $selectedWeekday) {
                        ForEach(weekdays, id: \.index) { day in
                            Text(day.short).tag(day.index)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                }

                if !sharedBreaks.isEmpty {
                    Section("Wspólne okienka i dłuższe przerwy") {
                        ForEach(sharedBreaks) { slot in
                            HStack(spacing: 12) {
                                IconBadgeView(systemImage: "cup.and.saucer.fill", color: .green, size: 28)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(slot.startTime.formattedHM) – \(slot.endTime.formattedHM)")
                                        .font(.subheadline.weight(.semibold).monospacedDigit())
                                    Text("Obie osoby mają wolne w tym czasie")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("\(slot.durationMinutes) min")
                                    .font(.caption.bold().monospacedDigit())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.green.opacity(0.14), in: Capsule())
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                }

                Section(weekdays.first(where: { $0.index == selectedWeekday })?.full ?? "Plan dnia") {
                    if daySlots.isEmpty {
                        Text("Brak wpisanych lekcji tego dnia.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(daySlots) { slot in
                            HStack(spacing: 12) {
                                VStack(spacing: 2) {
                                    Text(slot.lessonNumber.map(String.init) ?? "•")
                                        .font(.headline.monospacedDigit())
                                    Text(slot.startSchoolTime.formattedHM)
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                    Text(slot.endSchoolTime.formattedHM)
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.tertiary)
                                }
                                .frame(width: 44)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(slot.subject)
                                        .font(.body.weight(.semibold))
                                    HStack(spacing: 8) {
                                        if let room = slot.classroom, !room.isEmpty {
                                            Label("s. \(room)", systemImage: "door.left.hand.closed")
                                        }
                                        if let teacher = slot.teacher, !teacher.isEmpty {
                                            Label(teacher, systemImage: "person")
                                        }
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(friend.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Edytuj") {
                    showEditSheet = true
                }
                Button(role: .destructive) {
                    try? appState.userContentRepo.deleteFriend(id: friend.id)
                    appState.notifyDataChanged()
                    dismiss()
                } label: {
                    Image(systemName: "trash")
                }
            }
        }
        .sheet(isPresented: $showEditSheet) {
            FriendEditorSheet(existingFriend: friend)
        }
        .onAppear {
            loadContext()
        }
        .onChange(of: selectedWeekday) { _, _ in
            loadMyDayLessons()
        }
        .onChange(of: appState.dataVersion) { _, _ in
            loadContext()
        }
    }

    private func loadContext() {
        if let profileId = appState.activeProfile?.id,
           let latest = (try? appState.userContentRepo.friends(profileId: profileId))?.first(where: { $0.id == friendId }) {
            friend = latest
        }
        loadMyDayLessons()
    }

    private func loadMyDayLessons() {
        guard let profile = appState.activeProfile else {
            myDayLessons = []
            return
        }
        let monday = SchoolDate.today().mondayOfWeek()
        let sunday = monday.addingDays(6)
        let targetDate = monday.addingDays(selectedWeekday)

        let raw = (try? appState.timetableRepo.lessons(profileId: profile.id, from: monday, to: sunday)) ?? []
        let manual = (try? appState.timetableRepo.manualEntries(profileId: profile.id)) ?? []
        let subjects = (try? appState.schoolMetaRepo.subjectsMap(profileId: profile.id)) ?? [:]
        let teachersList = (try? appState.schoolMetaRepo.teachers(profileId: profile.id)) ?? []
        let teachers = Dictionary(uniqueKeysWithValues: teachersList.map { ($0.id, $0) })
        let teamsList = (try? appState.schoolMetaRepo.teams(profileId: profile.id)) ?? []
        let teams = Dictionary(uniqueKeysWithValues: teamsList.map { ($0.id, $0) })

        myDayLessons = appState.timetableManager.lessonsForDay(
            date: targetDate,
            lessons: raw,
            manualEntries: manual,
            subjects: subjects,
            teachers: teachers,
            teams: teams
        )
    }
}
