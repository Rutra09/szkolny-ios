// szkolny-ios/Sources/SzkolnyCore/Database/AppDatabase.swift

import Foundation
import GRDB

public final class AppDatabase: Sendable {
    public let writer: any DatabaseWriter

    public init(writer: any DatabaseWriter) throws {
        self.writer = writer
        try Self.migrator.migrate(writer)
    }

    public static func inMemory() throws -> AppDatabase {
        let queue = try DatabaseQueue(configuration: makeConfiguration())
        return try AppDatabase(writer: queue)
    }

    public static func openOnDisk(directoryURL: URL? = nil) throws -> AppDatabase {
        let fm = FileManager.default
        let baseDir: URL
        if let directoryURL {
            baseDir = directoryURL
        } else {
            let appSupport = try fm.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            baseDir = appSupport.appendingPathComponent("Szkolny", isDirectory: true)
        }
        try fm.createDirectory(at: baseDir, withIntermediateDirectories: true)
        let dbURL = baseDir.appendingPathComponent("szkolny.sqlite")
        let pool = try DatabasePool(path: dbURL.path, configuration: makeConfiguration())
        return try AppDatabase(writer: pool)
    }

    private static func makeConfiguration() -> Configuration {
        var config = Configuration()
        config.prepareDatabase { db in
            try db.execute(sql: "PRAGMA foreign_keys = OFF")
        }
        return config
    }

    public static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("v1_initial") { db in
            try db.create(table: "loginStores") { t in
                t.column("id", .integer).primaryKey()
                t.column("type", .integer).notNull()
                t.column("mode", .integer).notNull()
                t.column("metadataJson", .text).notNull().defaults(to: "{}")
            }

            try db.create(table: "profiles") { t in
                t.column("id", .integer).primaryKey()
                t.column("loginStoreId", .integer).notNull()
                t.column("loginStoreType", .integer).notNull()
                t.column("name", .text).notNull()
                t.column("subname", .text)
                t.column("studentNameLong", .text).notNull()
                t.column("studentNameShort", .text).notNull()
                t.column("accountName", .text)
                t.column("empty", .boolean).notNull().defaults(to: true)
                t.column("archived", .boolean).notNull().defaults(to: false)
                t.column("syncEnabled", .boolean).notNull().defaults(to: true)
                t.column("userCode", .text).notNull().defaults(to: "")
                t.column("studentNumber", .integer).notNull().defaults(to: -1)
                t.column("studentClassName", .text)
                t.column("studentSchoolYearStart", .integer).notNull()
                t.column("dateSemester1Start", .integer).notNull()
                t.column("dateSemester2Start", .integer).notNull()
                t.column("dateYearEnd", .integer).notNull()
                t.column("lastReceiversSync", .integer).notNull().defaults(to: 0)
                t.column("studentDataJson", .text).notNull().defaults(to: "{}")
            }

            try db.create(table: "endpointTimers") { t in
                t.column("profileId", .integer).notNull()
                t.column("endpointId", .integer).notNull()
                t.column("lastSync", .integer)
                t.column("nextSync", .integer).notNull().defaults(to: 1)
                t.column("featureTypeRaw", .integer)
                t.primaryKey(["profileId", "endpointId"])
            }

            try db.create(table: "config") { t in
                t.column("profileId", .integer).notNull()
                t.column("key", .text).notNull()
                t.column("value", .text)
                t.primaryKey(["profileId", "key"])
            }

            try db.create(table: "subjects") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("longName", .text).notNull()
                t.column("shortName", .text).notNull()
                t.column("color", .integer).notNull()
                t.primaryKey(["profileId", "id"])
            }

            try db.create(table: "teachers") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("loginId", .text)
                t.column("name", .text).notNull()
                t.column("surname", .text).notNull()
                t.column("type", .integer).notNull().defaults(to: 0)
                t.column("typeDescription", .text)
                t.column("subjectsJson", .text).notNull().defaults(to: "[]")
                t.primaryKey(["profileId", "id"])
            }

            try db.create(table: "teacherAbsenceTypes") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("name", .text).notNull()
                t.primaryKey(["profileId", "id"])
            }

            try db.create(table: "teacherAbsence") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("type", .integer).notNull()
                t.column("name", .text)
                t.column("dateFrom", .integer).notNull()
                t.column("dateTo", .integer).notNull()
                t.column("timeFrom", .integer)
                t.column("timeTo", .integer)
                t.column("teacherId", .integer).notNull()
                t.column("addedDate", .integer).notNull()
                t.column("keep", .boolean).notNull().defaults(to: true)
                t.primaryKey(["profileId", "id"])
            }
            try db.create(index: "idx_teacherAbsence_profile", on: "teacherAbsence", columns: ["profileId"])

            try db.create(table: "teams") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("type", .integer).notNull()
                t.column("name", .text).notNull()
                t.column("code", .text).notNull()
                t.column("teacherId", .integer).notNull()
                t.primaryKey(["profileId", "id"])
            }

            try db.create(table: "classrooms") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("name", .text).notNull()
                t.primaryKey(["profileId", "id"])
            }

            try db.create(table: "lessonRanges") { t in
                t.column("profileId", .integer).notNull()
                t.column("lessonNumber", .integer).notNull()
                t.column("startTime", .integer).notNull()
                t.column("endTime", .integer).notNull()
                t.primaryKey(["profileId", "lessonNumber"])
            }

            try db.create(table: "librusLessons") { t in
                t.column("profileId", .integer).notNull()
                t.column("lessonId", .integer).notNull()
                t.column("teacherId", .integer).notNull()
                t.column("subjectId", .integer).notNull()
                t.column("teamId", .integer)
                t.primaryKey(["profileId", "lessonId"])
            }
            try db.create(index: "idx_librusLessons_profile", on: "librusLessons", columns: ["profileId"])

            try db.create(table: "luckyNumbers") { t in
                t.column("profileId", .integer).notNull()
                t.column("date", .integer).notNull()
                t.column("number", .integer).notNull()
                t.column("keep", .boolean).notNull().defaults(to: true)
                t.primaryKey(["profileId", "date"])
            }

            try db.create(table: "gradeCategories") { t in
                t.column("profileId", .integer).notNull()
                t.column("categoryId", .integer).notNull()
                t.column("type", .integer).notNull()
                t.column("weight", .double).notNull()
                t.column("color", .integer).notNull()
                t.column("text", .text).notNull()
                t.column("valueFrom", .double).notNull().defaults(to: 0)
                t.column("valueTo", .double).notNull().defaults(to: 0)
                t.column("columnsJson", .text).notNull().defaults(to: "[]")
                t.primaryKey(["profileId", "categoryId", "type"])
            }

            try db.create(table: "grades") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("name", .text).notNull()
                t.column("type", .integer).notNull()
                t.column("value", .double).notNull()
                t.column("weight", .double).notNull()
                t.column("color", .integer).notNull()
                t.column("category", .text)
                t.column("description", .text)
                t.column("comment", .text)
                t.column("semester", .integer).notNull()
                t.column("teacherId", .integer).notNull()
                t.column("subjectId", .integer).notNull()
                t.column("addedDate", .integer).notNull()
                t.column("valueMax", .double)
                t.column("classAverage", .double)
                t.column("parentId", .integer)
                t.column("isImprovement", .boolean).notNull().defaults(to: false)
                t.column("keep", .boolean).notNull().defaults(to: true)
                t.primaryKey(["profileId", "id"])
            }
            try db.create(index: "idx_grades_profile", on: "grades", columns: ["profileId"])

            try db.create(table: "timetable") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("type", .integer).notNull()
                t.column("date", .integer)
                t.column("lessonNumber", .integer)
                t.column("startTime", .integer)
                t.column("endTime", .integer)
                t.column("subjectId", .integer)
                t.column("teacherId", .integer)
                t.column("teamId", .integer)
                t.column("classroom", .text)
                t.column("oldDate", .integer)
                t.column("oldLessonNumber", .integer)
                t.column("oldStartTime", .integer)
                t.column("oldEndTime", .integer)
                t.column("oldSubjectId", .integer)
                t.column("oldTeacherId", .integer)
                t.column("oldTeamId", .integer)
                t.column("oldClassroom", .text)
                t.column("isExtra", .boolean).notNull().defaults(to: false)
                t.column("ownerId", .integer).notNull()
                t.column("color", .integer)
                t.column("keep", .boolean).notNull().defaults(to: true)
                t.primaryKey(["profileId", "id"])
            }
            try db.create(index: "idx_timetable_date", on: "timetable", columns: ["profileId", "type", "date"])
            try db.create(index: "idx_timetable_oldDate", on: "timetable", columns: ["profileId", "type", "oldDate"])

            try db.create(table: "timetableManual") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("profileId", .integer).notNull()
                t.column("type", .integer).notNull()
                t.column("repeatBy", .integer).notNull()
                t.column("date", .integer)
                t.column("weekDay", .integer)
                t.column("lessonNumber", .integer)
                t.column("startTime", .integer)
                t.column("endTime", .integer)
                t.column("subjectId", .integer)
                t.column("teacherId", .integer)
                t.column("teamId", .integer)
                t.column("classroom", .text)
            }
            try db.create(index: "idx_timetableManual_date", on: "timetableManual", columns: ["profileId", "date"])
            try db.create(index: "idx_timetableManual_weekDay", on: "timetableManual", columns: ["profileId", "weekDay"])

            try db.create(table: "eventTypes") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("name", .text).notNull()
                t.column("color", .integer).notNull()
                t.column("order", .integer).notNull()
                t.column("source", .integer).notNull()
                t.primaryKey(["profileId", "id"])
            }

            try db.create(table: "events") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("date", .integer).notNull()
                t.column("time", .integer)
                t.column("topic", .text).notNull()
                t.column("color", .integer)
                t.column("type", .integer).notNull()
                t.column("teacherId", .integer).notNull()
                t.column("subjectId", .integer).notNull()
                t.column("teamId", .integer).notNull()
                t.column("addedDate", .integer).notNull()
                t.column("addedManually", .boolean).notNull().defaults(to: false)
                t.column("isDone", .boolean).notNull().defaults(to: false)
                t.column("isDownloaded", .boolean).notNull().defaults(to: true)
                t.column("homeworkBody", .text)
                t.column("attachmentsJson", .text).notNull().defaults(to: "[]")
                t.column("keep", .boolean).notNull().defaults(to: true)
                t.primaryKey(["profileId", "id"])
            }
            try db.create(index: "idx_events_date", on: "events", columns: ["profileId", "date", "time"])
            try db.create(index: "idx_events_type", on: "events", columns: ["profileId", "type"])

            try db.create(table: "attendanceTypes") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("baseType", .integer).notNull()
                t.column("typeName", .text).notNull()
                t.column("typeShort", .text).notNull()
                t.column("typeSymbol", .text).notNull()
                t.column("typeColor", .integer)
                t.primaryKey(["profileId", "id"])
            }

            try db.create(table: "attendances") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("baseType", .integer).notNull()
                t.column("typeName", .text).notNull()
                t.column("typeShort", .text).notNull()
                t.column("typeSymbol", .text).notNull()
                t.column("typeColor", .integer)
                t.column("date", .integer).notNull()
                t.column("startTime", .integer)
                t.column("semester", .integer).notNull()
                t.column("teacherId", .integer).notNull()
                t.column("subjectId", .integer).notNull()
                t.column("addedDate", .integer).notNull()
                t.column("lessonTopic", .text)
                t.column("lessonNumber", .integer)
                t.column("isCounted", .boolean).notNull().defaults(to: true)
                t.column("keep", .boolean).notNull().defaults(to: true)
                t.primaryKey(["profileId", "id"])
            }
            try db.create(index: "idx_attendances_profile", on: "attendances", columns: ["profileId"])

            try db.create(table: "noticeTypes") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("name", .text).notNull()
                t.primaryKey(["profileId", "id"])
            }

            try db.create(table: "notices") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("type", .integer).notNull()
                t.column("semester", .integer).notNull()
                t.column("text", .text).notNull()
                t.column("category", .text)
                t.column("points", .double)
                t.column("teacherId", .integer).notNull()
                t.column("addedDate", .integer).notNull()
                t.column("keep", .boolean).notNull().defaults(to: true)
                t.primaryKey(["profileId", "id"])
            }
            try db.create(index: "idx_notices_profile", on: "notices", columns: ["profileId"])

            try db.create(table: "announcements") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("idString", .text)
                t.column("subject", .text).notNull()
                t.column("text", .text)
                t.column("startDate", .integer)
                t.column("endDate", .integer)
                t.column("teacherId", .integer).notNull()
                t.column("addedDate", .integer).notNull()
                t.column("keep", .boolean).notNull().defaults(to: true)
                t.primaryKey(["profileId", "id"])
            }
            try db.create(index: "idx_announcements_profile", on: "announcements", columns: ["profileId"])

            try db.create(table: "messages") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("type", .integer).notNull()
                t.column("subject", .text).notNull()
                t.column("body", .text)
                t.column("senderId", .integer)
                t.column("addedDate", .integer).notNull()
                t.column("isStarred", .boolean).notNull().defaults(to: false)
                t.column("hasAttachments", .boolean).notNull().defaults(to: false)
                t.column("attachmentsJson", .text).notNull().defaults(to: "[]")
                t.column("keep", .boolean).notNull().defaults(to: true)
                t.primaryKey(["profileId", "id"])
            }
            try db.create(index: "idx_messages_type", on: "messages", columns: ["profileId", "type"])

            try db.create(table: "messageRecipients") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).notNull()
                t.column("replyId", .integer).notNull()
                t.column("readDate", .integer).notNull()
                t.column("messageId", .integer).notNull()
                t.column("fullName", .text)
                t.primaryKey(["profileId", "id", "messageId"])
            }

            try db.create(table: "notes") { t in
                t.column("profileId", .integer).notNull()
                t.column("id", .integer).primaryKey()
                t.column("ownerType", .text).notNull()
                t.column("ownerId", .integer)
                t.column("replacesOriginal", .boolean).notNull().defaults(to: false)
                t.column("topic", .text)
                t.column("body", .text).notNull()
                t.column("color", .integer)
                t.column("addedDate", .integer).notNull()
            }
            try db.create(index: "idx_notes_owner", on: "notes", columns: ["profileId", "ownerType", "ownerId"])

            try db.create(table: "notifications") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("title", .text).notNull()
                t.column("text", .text).notNull()
                t.column("textLong", .text)
                t.column("typeRaw", .integer).notNull()
                t.column("profileId", .integer)
                t.column("profileName", .text)
                t.column("posted", .boolean).notNull().defaults(to: true)
                t.column("navTargetRaw", .integer)
                t.column("extraEntityId", .integer)
                t.column("addedDate", .integer).notNull()
            }

            try db.create(table: "metadata") { t in
                t.column("profileId", .integer).notNull()
                t.column("thingType", .integer).notNull()
                t.column("thingId", .integer).notNull()
                t.column("seen", .boolean).notNull().defaults(to: false)
                t.column("notified", .boolean).notNull().defaults(to: false)
                t.primaryKey(["profileId", "thingType", "thingId"])
            }
        }

        migrator.registerMigration("v2_note_attachments_and_friends") { db in
            try db.alter(table: "notes") { t in
                t.add(column: "attachmentsJson", .text).notNull().defaults(to: "[]")
            }

            try db.create(table: "friends") { t in
                t.column("id", .integer).primaryKey()
                t.column("profileId", .integer).notNull()
                t.column("name", .text).notNull()
                t.column("nickname", .text)
                t.column("className", .text)
                t.column("schoolName", .text)
                t.column("phone", .text)
                t.column("email", .text)
                t.column("avatarColorHex", .integer).notNull().defaults(to: 0xFF1976D2)
                t.column("notes", .text)
                t.column("timetableJson", .text).notNull().defaults(to: "[]")
                t.column("addedDate", .integer).notNull()
            }
            try db.create(index: "idx_friends_profile", on: "friends", columns: ["profileId"])
        }

        return migrator
    }
}
