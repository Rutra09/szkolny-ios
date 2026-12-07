// szkolny-ios/Tests/SzkolnyCoreTests/DatabaseTests.swift

import XCTest
import GRDB
import SzkolnyCore

final class DatabaseTests: XCTestCase {
    private func makeSeededDatabase() throws -> AppDatabase {
        let db = try AppDatabase.inMemory()
        let profileRepo = ProfileRepository(db: db)

        let store = LoginStoreRecord(id: 1, type: .librus, mode: .librusEmail)
        let p1 = ProfileRecord(
            id: 1,
            loginStoreId: 1,
            name: "Jan Kowalski",
            studentNameLong: "Jan Kowalski",
            studentNameShort: "Jan K.",
            empty: false,
            studentNumber: 12,
            studentClassName: "2A"
        )
        let p2 = ProfileRecord(
            id: 2,
            loginStoreId: 1,
            name: "Anna Nowak",
            studentNameLong: "Anna Nowak",
            studentNameShort: "Anna N.",
            empty: false,
            archived: true,
            studentNumber: 5,
            studentClassName: "3B"
        )
        try profileRepo.save(loginStore: store, profiles: [p1, p2])

        try db.writer.write { rawDb in
            try SubjectRecord(profileId: 1, id: 100, longName: "Matematyka", shortName: "Mat").save(rawDb)
            try SubjectRecord(profileId: 2, id: 100, longName: "Fizyka", shortName: "Fiz").save(rawDb)

            try TeacherRecord(profileId: 1, id: 200, name: "Maria", surname: "Wiśniewska").save(rawDb)
            try TeacherRecord(profileId: 2, id: 200, name: "Piotr", surname: "Zieliński").save(rawDb)

            try TeamRecord(profileId: 1, id: 300, name: "Klasa 2A", type: TeamRecord.typeClass, code: "2A", teacherId: 200).save(rawDb)
        }
        return db
    }

    func testInitialMigrationCreatesAllExpectedTables() throws {
        let db = try AppDatabase.inMemory()
        let expectedTables = [
            "loginStores", "profiles", "endpointTimers", "config",
            "subjects", "teachers", "teacherAbsenceTypes", "teacherAbsence",
            "teams", "classrooms", "lessonRanges", "librusLessons", "luckyNumbers",
            "gradeCategories", "grades", "timetable", "timetableManual",
            "eventTypes", "events", "attendanceTypes", "attendances",
            "noticeTypes", "notices", "announcements", "messages",
            "messageRecipients", "notes", "notifications", "metadata"
        ]
        try db.writer.read { rawDb in
            for table in expectedTables {
                XCTAssertTrue(try rawDb.tableExists(table), "Missing table \(table)")
            }
        }
    }

    func testProfileRepositoryCRUDAndCascadeDelete() throws {
        let db = try makeSeededDatabase()
        let repo = ProfileRepository(db: db)

        XCTAssertEqual(try repo.allProfiles().count, 2)
        XCTAssertEqual(try repo.activeProfiles().map(\.id), [1])
        XCTAssertEqual(try repo.profile(id: 2)?.studentClassName, "3B")
        XCTAssertEqual(try repo.loginStore(id: 1)?.mode, .librusEmail)
        XCTAssertEqual(try repo.nextLoginStoreID(), 2)
        XCTAssertEqual(try repo.nextProfileID(), 3)

        let timer = EndpointTimerRecord(profileId: 1, endpointId: 10, lastSync: 1000, nextSync: 2000, featureType: .grades)
        try repo.saveEndpointTimers([timer])
        XCTAssertEqual(try repo.endpointTimers(profileId: 1).count, 1)

        try repo.setConfigValue(profileId: 1, key: "theme", value: "teal")
        XCTAssertEqual(try repo.configValue(profileId: 1, key: "theme"), "teal")

        try repo.deleteProfile(id: 1)
        XCTAssertNil(try repo.profile(id: 1))
        XCTAssertEqual(try repo.allProfiles().map(\.id), [2])
        XCTAssertTrue(try repo.endpointTimers(profileId: 1).isEmpty)
        XCTAssertNil(try repo.configValue(profileId: 1, key: "theme"))
        XCTAssertEqual(try SchoolMetaRepository(db: db).subjectsMap(profileId: 2)[100]?.longName, "Fizyka")
    }

    func testGradeRepositoryJoinsAndSeenState() throws {
        let db = try makeSeededDatabase()
        let gradeRepo = GradeRepository(db: db)

        try db.writer.write { rawDb in
            try GradeCategoryRecord(profileId: 1, categoryId: 1, weight: 2.0, color: 0xFF0000, text: "Sprawdzian").save(rawDb)
            try GradeRecord(
                profileId: 1, id: 10, name: "5", type: GradeRecord.typeNormal,
                value: 5.0, weight: 2.0, color: 0xFF00C853,
                semester: 1, teacherId: 200, subjectId: 100
            ).save(rawDb)
            try GradeRecord(
                profileId: 1, id: 11, name: "4+", type: GradeRecord.typeNormal,
                value: 4.5, weight: 1.0, color: 0xFF64DD17,
                semester: 1, teacherId: 200, subjectId: 100
            ).save(rawDb)
            try MetadataRecord(profileId: 1, thingType: .grade, thingId: 10, seen: false).save(rawDb)
            try MetadataRecord(profileId: 1, thingType: .grade, thingId: 11, seen: false).save(rawDb)
        }

        let grades = try gradeRepo.grades(profileId: 1)
        XCTAssertEqual(grades.count, 2)
        XCTAssertEqual(grades.first?.subjectName, "Matematyka")
        XCTAssertEqual(grades.first?.teacherName, "Maria Wiśniewska")
        XCTAssertTrue(grades.allSatisfy { !$0.seen })
        XCTAssertEqual(try gradeRepo.categories(profileId: 1).count, 1)

        try gradeRepo.markGradeSeen(profileId: 1, gradeId: 10)
        let afterOne = try gradeRepo.grades(profileId: 1)
        XCTAssertEqual(afterOne.first(where: { $0.id == 10 })?.seen, true)
        XCTAssertEqual(afterOne.first(where: { $0.id == 11 })?.seen, false)

        try gradeRepo.markAllSeen(profileId: 1)
        XCTAssertTrue(try gradeRepo.grades(profileId: 1).allSatisfy(\.seen))
    }

    func testTimetableRepositoryDateRangeAndManualEntries() throws {
        let db = try makeSeededDatabase()
        let repo = TimetableRepository(db: db)

        let mon = SchoolDate(year: 2025, month: 3, day: 10)
        let tue = SchoolDate(year: 2025, month: 3, day: 11)
        let wed = SchoolDate(year: 2025, month: 3, day: 12)

        try db.writer.write { rawDb in
            try LessonRangeRecord(profileId: 1, lessonNumber: 1, startTime: SchoolTime(hour: 8, minute: 0), endTime: SchoolTime(hour: 8, minute: 45)).save(rawDb)
            try LessonRecord(
                profileId: 1, id: 1, type: LessonRecord.typeNormal,
                date: mon.value, lessonNumber: 1,
                startTime: 80000, endTime: 84500,
                subjectId: 100, teacherId: 200, teamId: 300, classroom: "12"
            ).save(rawDb)
            // Lesson shifted from Monday to Wednesday should appear in Monday query via oldDate
            try LessonRecord(
                profileId: 1, id: 2, type: LessonRecord.typeShiftedSource,
                date: wed.value, lessonNumber: 2,
                startTime: 85500, endTime: 94000,
                subjectId: 100, teacherId: 200, teamId: 300, classroom: "14",
                oldDate: mon.value, oldLessonNumber: 2,
                oldStartTime: 85500, oldEndTime: 94000,
                oldSubjectId: 100, oldTeacherId: 200, oldTeamId: 300, oldClassroom: "12"
            ).save(rawDb)
        }

        XCTAssertEqual(try repo.lessonRanges(profileId: 1).count, 1)
        let monLessons = try repo.lessons(profileId: 1, date: mon)
        XCTAssertEqual(monLessons.count, 2)
        XCTAssertEqual(monLessons.first?.teamName, "Klasa 2A")
        XCTAssertTrue(try repo.lessons(profileId: 1, date: tue).isEmpty)

        let manual = TimetableManualRecord(profileId: 1, type: TimetableManualRecord.typeNormal, repeatBy: TimetableManualRecord.repeatWeekly, weekDay: 0, lessonNumber: 3)
        try repo.saveManualEntry(manual)
        let savedManuals = try repo.manualEntries(profileId: 1)
        XCTAssertEqual(savedManuals.count, 1)
        if let mid = savedManuals.first?.id {
            try repo.deleteManualEntry(id: mid)
        }
        XCTAssertTrue(try repo.manualEntries(profileId: 1).isEmpty)
    }

    func testAgendaRepositoryFilteringAndCompletion() throws {
        let db = try makeSeededDatabase()
        let repo = AgendaRepository(db: db)
        let date = SchoolDate(year: 2025, month: 3, day: 15)

        let exam = EventRecord(profileId: 1, id: 1, date: date, topic: "Sprawdzian z funkcji", type: EventRecord.typeExam, teacherId: 200, subjectId: 100, teamId: 300)
        let hw = EventRecord(profileId: 1, id: 2, date: date, topic: "Zadanie 1-5", type: EventRecord.typeHomework, teacherId: 200, subjectId: 100, teamId: 300, addedManually: true)
        try repo.saveEvent(exam)
        try repo.saveEvent(hw)

        XCTAssertEqual(try repo.events(profileId: 1).count, 2)
        XCTAssertEqual(try repo.events(profileId: 1, onlyHomework: true).map(\.id), [2])
        XCTAssertEqual(try repo.events(profileId: 1, onlyHomework: false).map(\.id), [1])

        try repo.setHomeworkDone(profileId: 1, eventId: 2, done: true)
        XCTAssertEqual(try repo.events(profileId: 1, onlyHomework: true).first?.event.isDone, true)

        try repo.deleteManualEvent(profileId: 1, eventId: 2)
        XCTAssertTrue(try repo.events(profileId: 1, onlyHomework: true).isEmpty)
        XCTAssertEqual(try repo.events(profileId: 1, onlyHomework: false).count, 1)
    }

    func testAttendanceBehaviourAndMessageRepositories() throws {
        let db = try makeSeededDatabase()
        let attRepo = AttendanceRepository(db: db)
        let behRepo = BehaviourRepository(db: db)
        let msgRepo = MessageRepository(db: db)

        try db.writer.write { rawDb in
            try AttendanceRecord(
                profileId: 1, id: 50, baseType: AttendanceRecord.typeAbsent,
                typeName: "Nieobecność", typeShort: "nb", typeSymbol: "nb",
                date: SchoolDate(year: 2025, month: 3, day: 11), semester: 2,
                teacherId: 200, subjectId: 100
            ).save(rawDb)
            try MetadataRecord(profileId: 1, thingType: .attendance, thingId: 50, seen: false).save(rawDb)

            try NoticeRecord(
                profileId: 1, id: 60, type: NoticeRecord.typePositive, semester: 2,
                text: "Pomoc koleżeńska", teacherId: 200
            ).save(rawDb)
            try MetadataRecord(profileId: 1, thingType: .notice, thingId: 60, seen: false).save(rawDb)

            try AnnouncementRecord(
                profileId: 1, id: 70, subject: "Dzień sportu", text: "Zapraszamy",
                startDate: SchoolDate(year: 2025, month: 3, day: 20), endDate: nil, teacherId: 200
            ).save(rawDb)
            try MetadataRecord(profileId: 1, thingType: .announcement, thingId: 70, seen: false).save(rawDb)

            try MessageRecord(
                profileId: 1, id: 80, type: MessageRecord.typeReceived,
                subject: "Wycieczka", body: "Zgoda do piątku", senderId: 200
            ).save(rawDb)
            try MessageRecipientRecord(profileId: 1, id: 200, messageId: 80, fullName: nil).save(rawDb)
            try MetadataRecord(profileId: 1, thingType: .message, thingId: 80, seen: false).save(rawDb)
        }

        XCTAssertEqual(try attRepo.attendances(profileId: 1).first?.seen, false)
        try attRepo.markSeen(profileId: 1, attendanceId: 50)
        XCTAssertEqual(try attRepo.attendances(profileId: 1).first?.seen, true)

        XCTAssertEqual(try behRepo.notices(profileId: 1).first?.seen, false)
        try behRepo.markNoticeSeen(profileId: 1, noticeId: 60)
        XCTAssertEqual(try behRepo.notices(profileId: 1).first?.seen, true)

        XCTAssertEqual(try behRepo.announcements(profileId: 1).first?.seen, false)
        try behRepo.markAllAnnouncementsSeen(profileId: 1)
        XCTAssertEqual(try behRepo.announcements(profileId: 1).first?.seen, true)

        let msgs = try msgRepo.messages(profileId: 1, type: MessageRecord.typeReceived)
        XCTAssertEqual(msgs.count, 1)
        XCTAssertEqual(msgs.first?.senderName, "Maria Wiśniewska")
        XCTAssertEqual(msgs.first?.recipients.first?.fullName, "Maria Wiśniewska")
        XCTAssertEqual(msgs.first?.seen, false)

        try msgRepo.toggleStarred(profileId: 1, messageId: 80)
        try msgRepo.markSeen(profileId: 1, messageId: 80)
        let updatedMsg = try msgRepo.messages(profileId: 1).first
        XCTAssertEqual(updatedMsg?.message.isStarred, true)
        XCTAssertEqual(updatedMsg?.seen, true)
    }

    func testUserContentRepositoryUnseenCountsAndMultiProfileIsolation() throws {
        let db = try makeSeededDatabase()
        let userRepo = UserContentRepository(db: db)

        try db.writer.write { rawDb in
            try MetadataRecord(profileId: 1, thingType: .grade, thingId: 1, seen: false).save(rawDb)
            try MetadataRecord(profileId: 1, thingType: .grade, thingId: 2, seen: false).save(rawDb)
            try MetadataRecord(profileId: 1, thingType: .message, thingId: 3, seen: false).save(rawDb)
            try MetadataRecord(profileId: 1, thingType: .grade, thingId: 4, seen: true).save(rawDb)

            try MetadataRecord(profileId: 2, thingType: .grade, thingId: 1, seen: false).save(rawDb)
            try MetadataRecord(profileId: 2, thingType: .notice, thingId: 2, seen: false).save(rawDb)
        }

        let p1Counts = try userRepo.unseenCounts(profileId: 1)
        XCTAssertEqual(p1Counts[.grade], 2)
        XCTAssertEqual(p1Counts[.message], 1)
        XCTAssertNil(p1Counts[.notice])

        let p2Counts = try userRepo.unseenCounts(profileId: 2)
        XCTAssertEqual(p2Counts[.grade], 1)
        XCTAssertEqual(p2Counts[.notice], 1)
        XCTAssertNil(p2Counts[.message])

        // Marking all seen on profile 1 must NOT affect profile 2
        try userRepo.markAllSeen(profileId: 1)
        XCTAssertTrue(try userRepo.unseenCounts(profileId: 1).isEmpty)
        XCTAssertEqual(try userRepo.unseenCounts(profileId: 2)[.grade], 1)
        XCTAssertEqual(try userRepo.unseenCounts(profileId: 2)[.notice], 1)

        // Notes & Notifications per profile
        let note1 = NoteRecord(profileId: 1, id: 10, body: "Notatka P1")
        let note2 = NoteRecord(profileId: 2, id: 11, body: "Notatka P2")
        try userRepo.saveNote(note1)
        try userRepo.saveNote(note2)
        XCTAssertEqual(try userRepo.notes(profileId: 1).map(\.body), ["Notatka P1"])
        XCTAssertEqual(try userRepo.notes(profileId: 2).map(\.body), ["Notatka P2"])
        try userRepo.deleteNote(id: 10)
        XCTAssertTrue(try userRepo.notes(profileId: 1).isEmpty)
        XCTAssertEqual(try userRepo.notes(profileId: 2).count, 1)

        try userRepo.insertNotifications([
            AppNotificationRecord(title: "Nowa ocena", text: "5 z Matematyki", type: .grade, profileId: 1, profileName: "Jan"),
            AppNotificationRecord(title: "Uwaga", text: "Pochwała", type: .notice, profileId: 2, profileName: "Anna")
        ])
        XCTAssertEqual(try userRepo.notifications(profileId: 1).count, 1)
        XCTAssertEqual(try userRepo.notifications(profileId: 2).count, 1)
        try userRepo.clearNotifications(profileId: 1)
        XCTAssertTrue(try userRepo.notifications(profileId: 1).isEmpty)
        XCTAssertEqual(try userRepo.notifications(profileId: 2).count, 1)
    }
}
