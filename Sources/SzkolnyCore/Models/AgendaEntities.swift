// szkolny-ios/Sources/SzkolnyCore/Models/AgendaEntities.swift

import Foundation
import GRDB

public struct EventRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "events"

    public static let typeELearning: Int64 = -5
    public static let typeUndefined: Int64 = -2
    public static let typeHomework: Int64 = -1
    public static let typeDefault: Int64 = 0
    public static let typeExam: Int64 = 1
    public static let typeShortQuiz: Int64 = 2
    public static let typeEssay: Int64 = 3
    public static let typeProject: Int64 = 4
    public static let typePtMeeting: Int64 = 5
    public static let typeExcursion: Int64 = 6
    public static let typeReading: Int64 = 7
    public static let typeClassEvent: Int64 = 8
    public static let typeInformation: Int64 = 9

    public var profileId: Int
    public var id: Int64
    public var date: Int
    public var time: Int?
    public var topic: String
    public var color: Int?
    public var type: Int64
    public var teacherId: Int64
    public var subjectId: Int64
    public var teamId: Int64
    public var addedDate: Int64
    public var addedManually: Bool
    public var isDone: Bool
    public var isDownloaded: Bool
    public var homeworkBody: String?
    public var attachmentsJson: String
    public var keep: Bool

    public init(
        profileId: Int,
        id: Int64,
        date: SchoolDate,
        time: SchoolTime? = nil,
        topic: String,
        color: Int? = nil,
        type: Int64,
        teacherId: Int64 = -1,
        subjectId: Int64 = -1,
        teamId: Int64 = -1,
        addedDate: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        addedManually: Bool = false,
        isDone: Bool = false,
        isDownloaded: Bool = true,
        homeworkBody: String? = nil,
        attachments: [AttachmentInfo] = [],
        keep: Bool = true
    ) {
        self.profileId = profileId
        self.id = id
        self.date = date.value
        self.time = time?.value
        self.topic = topic
        self.color = color
        self.type = type
        self.teacherId = teacherId
        self.subjectId = subjectId
        self.teamId = teamId
        self.addedDate = addedDate
        self.addedManually = addedManually
        self.isDone = isDone
        self.isDownloaded = isDownloaded
        self.homeworkBody = homeworkBody
        self.attachmentsJson = AttachmentInfo.encodeList(attachments)
        self.keep = keep
    }

    public var schoolDate: SchoolDate { SchoolDate(value: date) }
    public var schoolTime: SchoolTime? { time.map { SchoolTime(value: $0) } }
    public var isHomework: Bool { type == Self.typeHomework }
    public var attachments: [AttachmentInfo] {
        get { AttachmentInfo.decodeList(attachmentsJson) }
        set { attachmentsJson = AttachmentInfo.encodeList(newValue) }
    }
}

public struct EventTypeRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "eventTypes"

    public static let sourceDefault = 0
    public static let sourceRegister = 1
    public static let sourceCustom = 2

    public var profileId: Int
    public var id: Int64
    public var name: String
    public var color: Int
    public var order: Int
    public var source: Int

    public init(
        profileId: Int,
        id: Int64,
        name: String,
        color: Int,
        order: Int? = nil,
        source: Int = EventTypeRecord.sourceRegister
    ) {
        self.profileId = profileId
        self.id = id
        self.name = name
        self.color = color
        self.order = order ?? Int(id)
        self.source = source
    }
}

public struct EventFull: Identifiable, Hashable, Sendable {
    public var id: Int64 { event.id }
    public var event: EventRecord
    public var typeName: String
    public var typeColor: Int
    public var subjectName: String
    public var teacherName: String
    public var teamName: String
    public var seen: Bool

    public init(
        event: EventRecord,
        typeName: String = "Wydarzenie",
        typeColor: Int = 0xFF039BE5,
        subjectName: String = "",
        teacherName: String = "",
        teamName: String = "",
        seen: Bool = true
    ) {
        self.event = event
        self.typeName = typeName
        self.typeColor = typeColor
        self.subjectName = subjectName
        self.teacherName = teacherName
        self.teamName = teamName
        self.seen = seen
    }
}
