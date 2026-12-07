// szkolny-ios/Sources/SzkolnyCore/Models/BehaviourEntities.swift

import Foundation
import GRDB

public struct NoticeRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "notices"

    public static let typeNeutral = 0
    public static let typePositive = 1
    public static let typeNegative = 2

    public var profileId: Int
    public var id: Int64
    public var type: Int
    public var semester: Int
    public var text: String
    public var category: String?
    public var points: Float?
    public var teacherId: Int64
    public var addedDate: Int64
    public var keep: Bool

    public init(
        profileId: Int,
        id: Int64,
        type: Int,
        semester: Int,
        text: String,
        category: String? = nil,
        points: Float? = nil,
        teacherId: Int64,
        addedDate: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        keep: Bool = true
    ) {
        self.profileId = profileId
        self.id = id
        self.type = type
        self.semester = semester
        self.text = text
        self.category = category
        self.points = points
        self.teacherId = teacherId
        self.addedDate = addedDate
        self.keep = keep
    }
}

public struct NoticeTypeRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "noticeTypes"

    public var profileId: Int
    public var id: Int64
    public var name: String

    public init(profileId: Int, id: Int64, name: String) {
        self.profileId = profileId
        self.id = id
        self.name = name
    }
}

public struct NoticeFull: Identifiable, Hashable, Sendable {
    public var id: Int64 { notice.id }
    public var notice: NoticeRecord
    public var teacherName: String
    public var seen: Bool

    public init(notice: NoticeRecord, teacherName: String = "", seen: Bool = true) {
        self.notice = notice
        self.teacherName = teacherName
        self.seen = seen
    }
}

public struct AnnouncementRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "announcements"

    public var profileId: Int
    public var id: Int64
    public var idString: String?
    public var subject: String
    public var text: String?
    public var startDate: Int?
    public var endDate: Int?
    public var teacherId: Int64
    public var addedDate: Int64
    public var keep: Bool

    public init(
        profileId: Int,
        id: Int64,
        idString: String? = nil,
        subject: String,
        text: String?,
        startDate: SchoolDate?,
        endDate: SchoolDate?,
        teacherId: Int64,
        addedDate: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        keep: Bool = true
    ) {
        self.profileId = profileId
        self.id = id
        self.idString = idString
        self.subject = subject
        self.text = text
        self.startDate = startDate?.value
        self.endDate = endDate?.value
        self.teacherId = teacherId
        self.addedDate = addedDate
        self.keep = keep
    }

    public var startSchoolDate: SchoolDate? { startDate.map { SchoolDate(value: $0) } }
    public var endSchoolDate: SchoolDate? { endDate.map { SchoolDate(value: $0) } }
}

public struct AnnouncementFull: Identifiable, Hashable, Sendable {
    public var id: Int64 { announcement.id }
    public var announcement: AnnouncementRecord
    public var teacherName: String
    public var seen: Bool

    public init(announcement: AnnouncementRecord, teacherName: String = "", seen: Bool = true) {
        self.announcement = announcement
        self.teacherName = teacherName
        self.seen = seen
    }
}
