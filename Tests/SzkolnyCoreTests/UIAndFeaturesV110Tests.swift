// szkolny-ios/Tests/SzkolnyCoreTests/UIAndFeaturesV110Tests.swift

import XCTest
import SzkolnyCore

final class UIAndFeaturesV110Tests: XCTestCase {
    private func makeSeededDB() throws -> AppDatabase {
        let db = try AppDatabase.inMemory()
        let repo = ProfileRepository(db: db)
        let store = LoginStoreRecord(id: 1, type: .librus, mode: .librusEmail)
        let profile = ProfileRecord(
            id: 1,
            loginStoreId: 1,
            name: "Jan Kowalski",
            studentNameLong: "Jan Kowalski",
            studentNameShort: "Jan K.",
            studentClassName: "3A"
        )
        try repo.save(loginStore: store, profiles: [profile])
        return db
    }

    func testGradesDefaultOrderIsAlphabeticalAndMigratesFromV100() {
        XCTAssertEqual(GradesConfig().orderBy, .subjectAscending)

        let suiteName = "szkolny.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Legacy v1.0.x stored 0 (.dateDescending) without migration marker
        defaults.set(GradesOrderMode.dateDescending.rawValue, forKey: "gradesOrderMode")
        let migrated = SettingsStore(defaults: defaults)
        XCTAssertEqual(migrated.gradesOrderMode, .subjectAscending)

        // Subsequent explicit user preference is respected
        migrated.gradesOrderMode = .dateDescending
        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.gradesOrderMode, .dateDescending)
    }

    func testGradesManagerSortsSubjectsAlphabeticallyByDefault() {
        let subjects = [
            SubjectRecord(profileId: 1, id: 1, longName: "Wychowanie fizyczne", shortName: "WF"),
            SubjectRecord(profileId: 1, id: 2, longName: "Chemia", shortName: "Chem"),
            SubjectRecord(profileId: 1, id: 3, longName: "Biologia", shortName: "Bio"),
            SubjectRecord(profileId: 1, id: 4, longName: "Matematyka", shortName: "Mat")
        ]
        let grades = [
            GradeFull(grade: GradeRecord(profileId: 1, id: 1, name: "5", type: GradeRecord.typeNormal, value: 5, weight: 1, color: 0, semester: 1, teacherId: 1, subjectId: 1, addedDate: 9000)),
            GradeFull(grade: GradeRecord(profileId: 1, id: 2, name: "4", type: GradeRecord.typeNormal, value: 4, weight: 1, color: 0, semester: 1, teacherId: 1, subjectId: 2, addedDate: 1000)),
            GradeFull(grade: GradeRecord(profileId: 1, id: 3, name: "6", type: GradeRecord.typeNormal, value: 6, weight: 1, color: 0, semester: 1, teacherId: 1, subjectId: 3, addedDate: 5000)),
            GradeFull(grade: GradeRecord(profileId: 1, id: 4, name: "3", type: GradeRecord.typeNormal, value: 3, weight: 1, color: 0, semester: 1, teacherId: 1, subjectId: 4, addedDate: 8000))
        ]

        let result = GradesManager().buildSummaries(grades: grades, subjects: subjects, config: GradesConfig())
        XCTAssertEqual(result.subjects.map(\.subject.longName), ["Biologia", "Chemia", "Matematyka", "Wychowanie fizyczne"])
    }

    func testRecommendedDisplayDateAutoAdvancesAfterLessonsAndWeekends() {
        let manager = TimetableManager()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = SchoolDate.warsawTimeZone
        // Monday 2026-12-07
        let monday = SchoolDate(year: 2026, month: 12, day: 7)
        let tuesday = monday.addingDays(1)
        let friday = monday.addingDays(4)
        let saturday = monday.addingDays(5)
        let nextMonday = monday.addingDays(7)

        func makeLesson(date: SchoolDate, startHour: Int, endHour: Int) -> LessonFull {
            let rec = LessonRecord(
                profileId: 1,
                id: Int64(date.value * 100 + startHour),
                type: LessonRecord.typeNormal,
                date: date.value,
                lessonNumber: 1,
                startTime: SchoolTime(hour: startHour, minute: 0).value,
                endTime: SchoolTime(hour: endHour, minute: 0).value
            )
            return LessonFull(lesson: rec, subjectName: "Matematyka")
        }

        let map: [SchoolDate: [LessonFull]] = [
            monday: [makeLesson(date: monday, startHour: 8, endHour: 14)],
            tuesday: [makeLesson(date: tuesday, startHour: 9, endHour: 13)],
            friday: [makeLesson(date: friday, startHour: 8, endHour: 12)],
            nextMonday: [makeLesson(date: nextMonday, startHour: 8, endHour: 14)]
        ]

        // During Monday lessons -> stays on Monday
        let midDayMon = cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 10, minute: 30))!
        let r1 = manager.recommendedDisplayDate(today: monday, lessonsForDate: { map[$0] ?? [] }, now: midDayMon)
        XCTAssertEqual(r1.date, monday)
        XCTAssertEqual(r1.reason, .today)

        // After Monday lessons -> switches to Tuesday
        let afterMon = cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 15, minute: 0))!
        let r2 = manager.recommendedDisplayDate(today: monday, lessonsForDate: { map[$0] ?? [] }, now: afterMon)
        XCTAssertEqual(r2.date, tuesday)
        XCTAssertEqual(r2.reason, .afterTodayLessons)

        // After Friday lessons -> skips weekend to next Monday
        let afterFri = cal.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 13, minute: 0))!
        let r3 = manager.recommendedDisplayDate(today: friday, lessonsForDate: { map[$0] ?? [] }, now: afterFri)
        XCTAssertEqual(r3.date, nextMonday)
        XCTAssertEqual(r3.reason, .afterTodayLessons)

        // Weekend with no lessons -> jumps to next Monday
        let satNoon = cal.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 12, minute: 0))!
        let r4 = manager.recommendedDisplayDate(today: saturday, lessonsForDate: { map[$0] ?? [] }, now: satNoon)
        XCTAssertEqual(r4.date, nextMonday)
        XCTAssertEqual(r4.reason, .weekendOrNoLessonsToday)
    }

    func testNoteAttachmentsStorageAndDatabasePersistence() throws {
        let db = try makeSeededDB()
        let repo = UserContentRepository(db: db)
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("SzkolnyNoteAttTest_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let sampleBytes = Data("Notatka PDF mock content".utf8)
        let attachment = try NoteAttachmentStorage.importData(
            sampleBytes,
            fileName: "sprawdzian zakres.pdf",
            mimeType: "application/pdf",
            profileId: 1,
            noteId: 501,
            rootURL: tempRoot
        )
        let fileURL = NoteAttachmentStorage.fileURL(for: attachment, rootURL: tempRoot)
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))

        let note = NoteRecord(
            profileId: 1,
            id: 501,
            topic: "Powtórka",
            body: "Załączony zakres",
            attachments: [attachment]
        )
        try repo.saveNote(note)

        let loaded = try repo.notes(profileId: 1)
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.attachments.count, 1)
        XCTAssertEqual(loaded.first?.attachments.first?.fileName, "sprawdzian zakres.pdf")

        NoteAttachmentStorage.deleteAttachments(note.attachments, rootURL: tempRoot)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
    }

    func testFriendsShareCodeCrudAndSharedFreeSlots() throws {
        let db = try makeSeededDB()
        let userRepo = UserContentRepository(db: db)
        let profileRepo = ProfileRepository(db: db)

        let payload = FriendSharePayload(
            name: "Kamil Nowak",
            cls: "3B",
            sch: "I LO",
            slots: [
                .init(w: 0, n: 1, s: 80000, e: 84500, j: "Polski", r: "12", t: nil),
                .init(w: 0, n: 3, s: 94000, e: 102500, j: "Fizyka", r: "24", t: nil)
            ]
        )
        let code = try XCTUnwrap(payload.encodeShareCode())
        XCTAssertTrue(code.hasPrefix("SZKOLNY1:"))

        let decoded = try XCTUnwrap(FriendSharePayload.decodeShareCode(code))
        XCTAssertEqual(decoded.name, "Kamil Nowak")
        XCTAssertEqual(decoded.slots.count, 2)

        let friend = FriendRecord(
            id: 901,
            profileId: 1,
            name: decoded.name,
            className: decoded.cls,
            schoolName: decoded.sch,
            timetable: decoded.lessonSlots
        )
        try userRepo.saveFriend(friend)
        let saved = try userRepo.friends(profileId: 1)
        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(saved.first?.timetable.count, 2)

        // Compare user gaps on weekday 0 (08:00-08:45 and 09:40-10:25 => free 08:45-09:40)
        let myLessons = [
            LessonFull(lesson: LessonRecord(profileId: 1, id: 1, type: LessonRecord.typeNormal, date: 20261207, lessonNumber: 1, startTime: 80000, endTime: 84500), subjectName: "Matematyka"),
            LessonFull(lesson: LessonRecord(profileId: 1, id: 2, type: LessonRecord.typeNormal, date: 20261207, lessonNumber: 3, startTime: 94000, endTime: 102500), subjectName: "Angielski")
        ]
        let shared = FriendTimetableHelper.sharedFreeSlots(
            myLessons: myLessons,
            friendSlots: decoded.lessonSlots,
            weekday: 0
        )
        XCTAssertEqual(shared.count, 1)
        XCTAssertEqual(shared.first?.startTime.formattedHM, "8:45")
        XCTAssertEqual(shared.first?.endTime.formattedHM, "9:40")
        XCTAssertEqual(shared.first?.durationMinutes, 55)

        // Cascade delete cleans up friends
        try profileRepo.deleteProfile(id: 1)
        XCTAssertTrue(try userRepo.friends(profileId: 1).isEmpty)
    }

    func testMarkAllSeenScopedByThingTypes() throws {
        let db = try makeSeededDB()
        let repo = UserContentRepository(db: db)

        try db.writer.write { rawDb in
            try MetadataRecord(profileId: 1, thingType: .grade, thingId: 1, seen: false).save(rawDb)
            try MetadataRecord(profileId: 1, thingType: .attendance, thingId: 2, seen: false).save(rawDb)
            try MetadataRecord(profileId: 1, thingType: .message, thingId: 3, seen: false).save(rawDb)
        }

        try repo.markAllSeen(profileId: 1, thingTypes: [.grade, .attendance])
        let counts = try repo.unseenCounts(profileId: 1)
        XCTAssertNil(counts[.grade])
        XCTAssertNil(counts[.attendance])
        XCTAssertEqual(counts[.message], 1)
    }
}
