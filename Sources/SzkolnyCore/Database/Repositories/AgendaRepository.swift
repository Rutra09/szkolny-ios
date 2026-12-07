// szkolny-ios/Sources/SzkolnyCore/Database/Repositories/AgendaRepository.swift

import Foundation
import GRDB

public struct AgendaRepository: Sendable {
    private let db: AppDatabase

    public init(db: AppDatabase) {
        self.db = db
    }

    public func events(profileId: Int, onlyHomework: Bool? = nil) throws -> [EventFull] {
        try db.writer.read { db in
            var request = EventRecord.filter(Column("profileId") == profileId)
            if let onlyHomework {
                if onlyHomework {
                    request = request.filter(Column("type") == EventRecord.typeHomework)
                } else {
                    request = request.filter(Column("type") != EventRecord.typeHomework)
                }
            }
            let records = try request
                .order(Column("date").asc, Column("time").asc)
                .fetchAll(db)

            let eventTypes = Dictionary(uniqueKeysWithValues: try EventTypeRecord
                .filter(Column("profileId") == profileId).fetchAll(db).map { ($0.id, $0) })
            let subjects = Dictionary(uniqueKeysWithValues: try SubjectRecord
                .filter(Column("profileId") == profileId).fetchAll(db).map { ($0.id, $0) })
            let teachers = Dictionary(uniqueKeysWithValues: try TeacherRecord
                .filter(Column("profileId") == profileId).fetchAll(db).map { ($0.id, $0) })
            let teams = Dictionary(uniqueKeysWithValues: try TeamRecord
                .filter(Column("profileId") == profileId).fetchAll(db).map { ($0.id, $0) })

            let metaEvents = try MetadataRecord
                .filter(Column("profileId") == profileId && Column("thingType") == MetadataType.event.rawValue)
                .fetchAll(db)
            let metaHomework = try MetadataRecord
                .filter(Column("profileId") == profileId && Column("thingType") == MetadataType.homework.rawValue)
                .fetchAll(db)
            let eventSeen = Dictionary(uniqueKeysWithValues: metaEvents.map { ($0.thingId, $0.seen) })
            let hwSeen = Dictionary(uniqueKeysWithValues: metaHomework.map { ($0.thingId, $0.seen) })

            return records.map { ev in
                let typeRec = eventTypes[ev.type]
                let defaultMeta = Self.defaultEventTypeMeta(ev.type)
                let isSeen = ev.isHomework ? (hwSeen[ev.id] ?? true) : (eventSeen[ev.id] ?? true)
                return EventFull(
                    event: ev,
                    typeName: typeRec?.name ?? defaultMeta.name,
                    typeColor: ev.color ?? typeRec?.color ?? defaultMeta.color,
                    subjectName: subjects[ev.subjectId]?.longName ?? "",
                    teacherName: teachers[ev.teacherId]?.fullName ?? "",
                    teamName: teams[ev.teamId]?.name ?? "",
                    seen: isSeen
                )
            }
        }
    }

    public func eventTypes(profileId: Int) throws -> [EventTypeRecord] {
        try db.writer.read { db in
            try EventTypeRecord
                .filter(Column("profileId") == profileId)
                .order(Column("order").asc)
                .fetchAll(db)
        }
    }

    public func saveEvent(_ event: EventRecord) throws {
        try db.writer.write { db in
            try event.save(db)
        }
    }

    public func setHomeworkDone(profileId: Int, eventId: Int64, done: Bool) throws {
        try db.writer.write { db in
            try db.execute(
                sql: "UPDATE events SET isDone = ? WHERE profileId = ? AND id = ?",
                arguments: [done, profileId, eventId]
            )
        }
    }

    public func deleteManualEvent(profileId: Int, eventId: Int64) throws {
        try db.writer.write { db in
            try db.execute(
                sql: "DELETE FROM events WHERE profileId = ? AND id = ? AND addedManually = 1",
                arguments: [profileId, eventId]
            )
        }
    }

    public func markSeen(profileId: Int, eventId: Int64, isHomework: Bool) throws {
        let metaType = isHomework ? MetadataType.homework : MetadataType.event
        try db.writer.write { db in
            try db.execute(
                sql: "UPDATE metadata SET seen = 1 WHERE profileId = ? AND thingType = ? AND thingId = ?",
                arguments: [profileId, metaType.rawValue, eventId]
            )
        }
    }

    public static func defaultEventTypeMeta(_ type: Int64) -> (name: String, color: Int) {
        switch type {
        case EventRecord.typeHomework: return ("Zadanie domowe", 0xFF795548)
        case EventRecord.typeExam: return ("Sprawdzian", 0xFFF44336)
        case EventRecord.typeShortQuiz: return ("Kartkówka", 0xFF8BC34A)
        case EventRecord.typeEssay: return ("Wypracowanie", 0xFF3F51B5)
        case EventRecord.typeProject: return ("Projekt", 0xFF673AB7)
        case EventRecord.typePtMeeting: return ("Zebranie", 0xFF90CAF9)
        case EventRecord.typeExcursion: return ("Wycieczka", 0xFF4CAF50)
        case EventRecord.typeReading: return ("Lektura", 0xFFFFEB3B)
        case EventRecord.typeClassEvent: return ("Wydarzenie klasowe", 0xFF388E3C)
        case EventRecord.typeInformation: return ("Informacja", 0xFF039BE5)
        default: return ("Wydarzenie", 0xFFFFC107)
        }
    }
}
