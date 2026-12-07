// szkolny-ios/Sources/SzkolnyCore/Models/UserEntities.swift

import Foundation
import GRDB

public struct NoteAttachment: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var fileName: String
    public var relativePath: String
    public var mimeType: String
    public var fileSizeBytes: Int64
    public var addedDate: Int64

    public init(
        id: String = UUID().uuidString,
        fileName: String,
        relativePath: String,
        mimeType: String = "application/octet-stream",
        fileSizeBytes: Int64 = 0,
        addedDate: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.id = id
        self.fileName = fileName
        self.relativePath = relativePath
        self.mimeType = mimeType
        self.fileSizeBytes = fileSizeBytes
        self.addedDate = addedDate
    }

    public var isImage: Bool {
        mimeType.lowercased().hasPrefix("image/")
    }

    public var fileExtension: String {
        URL(fileURLWithPath: fileName).pathExtension.lowercased()
    }
}

public struct NoteRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "notes"

    public enum OwnerType: String, Codable, CaseIterable, Sendable {
        case none = "NONE"
        case event = "EVENT"
        case day = "DAY"
        case lesson = "LESSON"
        case message = "MESSAGE"
        case eventSubject = "EVENT_SUBJECT"
        case lessonSubject = "LESSON_SUBJECT"
        case grade = "GRADE"
        case attendance = "ATTENDANCE"
        case behavior = "BEHAVIOR"
        case announcement = "ANNOUNCEMENT"
    }

    public var profileId: Int
    public var id: Int64
    public var ownerType: OwnerType
    public var ownerId: Int64?
    public var replacesOriginal: Bool
    public var topic: String?
    public var body: String
    public var color: Int64?
    public var addedDate: Int64
    public var attachmentsJson: String

    public init(
        profileId: Int,
        id: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        ownerType: OwnerType = .none,
        ownerId: Int64? = nil,
        replacesOriginal: Bool = false,
        topic: String? = nil,
        body: String,
        color: Int64? = nil,
        addedDate: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        attachments: [NoteAttachment] = []
    ) {
        self.profileId = profileId
        self.id = id
        self.ownerType = ownerType
        self.ownerId = ownerId
        self.replacesOriginal = replacesOriginal
        self.topic = topic
        self.body = body
        self.color = color
        self.addedDate = addedDate
        self.attachmentsJson = Self.encodeAttachments(attachments)
    }

    public var attachments: [NoteAttachment] {
        get { Self.decodeAttachments(attachmentsJson) }
        set { attachmentsJson = Self.encodeAttachments(newValue) }
    }

    private static func encodeAttachments(_ items: [NoteAttachment]) -> String {
        guard !items.isEmpty,
              let data = try? JSONEncoder().encode(items),
              let str = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return str
    }

    private static func decodeAttachments(_ json: String) -> [NoteAttachment] {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([NoteAttachment].self, from: data) else {
            return []
        }
        return decoded
    }

    public static let palette: [(name: String, hex: Int64)] = [
        ("Czerwony", 0xFFFF1744),
        ("Pomarańczowy", 0xFFFF9100),
        ("Żółty", 0xFFFFEA00),
        ("Zielony", 0xFF00C853),
        ("Morski", 0xFF00BFA5),
        ("Niebieski", 0xFF0091EA),
        ("Fioletowy", 0xFF6200EA),
        ("Różowy", 0xFFD500F9),
        ("Brązowy", 0xFF795548),
        ("Szary", 0xFF9E9E9E)
    ]
}

public struct FriendLessonSlot: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    /// 0 = Monday ... 6 = Sunday
    public var weekday: Int
    public var lessonNumber: Int?
    /// Packed `HHMMSS` (e.g. `80000` for 08:00:00)
    public var startTime: Int
    /// Packed `HHMMSS`
    public var endTime: Int
    public var subject: String
    public var classroom: String?
    public var teacher: String?

    public init(
        id: String = UUID().uuidString,
        weekday: Int,
        lessonNumber: Int? = nil,
        startTime: Int,
        endTime: Int,
        subject: String,
        classroom: String? = nil,
        teacher: String? = nil
    ) {
        self.id = id
        self.weekday = weekday
        self.lessonNumber = lessonNumber
        self.startTime = startTime
        self.endTime = endTime
        self.subject = subject
        self.classroom = classroom
        self.teacher = teacher
    }

    public var startSchoolTime: SchoolTime { SchoolTime(value: startTime) }
    public var endSchoolTime: SchoolTime { SchoolTime(value: endTime) }
}

public struct FriendSharePayload: Codable, Hashable, Sendable {
    public struct CompactSlot: Codable, Hashable, Sendable {
        public var w: Int
        public var n: Int?
        public var s: Int
        public var e: Int
        public var j: String
        public var r: String?
        public var t: String?

        public init(w: Int, n: Int?, s: Int, e: Int, j: String, r: String?, t: String?) {
            self.w = w
            self.n = n
            self.s = s
            self.e = e
            self.j = j
            self.r = r
            self.t = t
        }
    }

    public static let sharePrefix = "SZKOLNY1:"

    public var v: Int
    public var name: String
    public var cls: String?
    public var sch: String?
    public var slots: [CompactSlot]

    public init(v: Int = 1, name: String, cls: String? = nil, sch: String? = nil, slots: [CompactSlot]) {
        self.v = v
        self.name = name
        self.cls = cls
        self.sch = sch
        self.slots = slots
    }

    public var lessonSlots: [FriendLessonSlot] {
        slots.enumerated().map { idx, item in
            FriendLessonSlot(
                id: "s_\(idx)_\(item.w)_\(item.s)",
                weekday: item.w,
                lessonNumber: item.n,
                startTime: item.s,
                endTime: item.e,
                subject: item.j,
                classroom: item.r,
                teacher: item.t
            )
        }
    }

    public func encodeShareCode() -> String? {
        guard let jsonData = try? JSONEncoder().encode(self) else { return nil }
        let base64 = jsonData.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return Self.sharePrefix + base64
    }

    public static func decodeShareCode(_ rawInput: String) -> FriendSharePayload? {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let payloadPart: String
        if let range = trimmed.range(of: sharePrefix) {
            payloadPart = String(trimmed[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            payloadPart = trimmed
        }
        guard !payloadPart.isEmpty else { return nil }
        var base64 = payloadPart
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }
        guard let data = Data(base64Encoded: base64),
              let decoded = try? JSONDecoder().decode(FriendSharePayload.self, from: data),
              !decoded.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return decoded
    }
}

public struct FriendRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "friends"

    public var id: Int64
    public var profileId: Int
    public var name: String
    public var nickname: String?
    public var className: String?
    public var schoolName: String?
    public var phone: String?
    public var email: String?
    public var avatarColorHex: Int64
    public var notes: String?
    public var timetableJson: String
    public var addedDate: Int64

    public init(
        id: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        profileId: Int,
        name: String,
        nickname: String? = nil,
        className: String? = nil,
        schoolName: String? = nil,
        phone: String? = nil,
        email: String? = nil,
        avatarColorHex: Int64 = 0xFF1976D2,
        notes: String? = nil,
        timetable: [FriendLessonSlot] = [],
        addedDate: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.id = id
        self.profileId = profileId
        self.name = name
        self.nickname = nickname
        self.className = className
        self.schoolName = schoolName
        self.phone = phone
        self.email = email
        self.avatarColorHex = avatarColorHex
        self.notes = notes
        self.timetableJson = Self.encodeTimetable(timetable)
        self.addedDate = addedDate
    }

    public var timetable: [FriendLessonSlot] {
        get { Self.decodeTimetable(timetableJson) }
        set { timetableJson = Self.encodeTimetable(newValue) }
    }

    public var displayName: String {
        if let nickname, !nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "\(name) (\(nickname))"
        }
        return name
    }

    private static func encodeTimetable(_ slots: [FriendLessonSlot]) -> String {
        guard !slots.isEmpty,
              let data = try? JSONEncoder().encode(slots),
              let str = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return str
    }

    private static func decodeTimetable(_ json: String) -> [FriendLessonSlot] {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([FriendLessonSlot].self, from: data) else {
            return []
        }
        return decoded
    }
}

public struct AppNotificationRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "notifications"

    public var id: Int64?
    public var title: String
    public var text: String
    public var textLong: String?
    public var typeRaw: Int
    public var profileId: Int?
    public var profileName: String?
    public var posted: Bool
    public var navTargetRaw: Int?
    public var extraEntityId: Int64?
    public var addedDate: Int64

    public init(
        id: Int64? = nil,
        title: String,
        text: String,
        textLong: String? = nil,
        type: NotificationType,
        profileId: Int?,
        profileName: String?,
        posted: Bool = true,
        navTarget: NavTarget? = nil,
        extraEntityId: Int64? = nil,
        addedDate: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.id = id
        self.title = title
        self.text = text
        self.textLong = textLong
        self.typeRaw = type.rawValue
        self.profileId = profileId
        self.profileName = profileName
        self.posted = posted
        self.navTargetRaw = navTarget?.rawValue
        self.extraEntityId = extraEntityId
        self.addedDate = addedDate
    }

    public var type: NotificationType {
        NotificationType(rawValue: typeRaw) ?? .general
    }

    public var navTarget: NavTarget? {
        navTargetRaw.flatMap { NavTarget(rawValue: $0) }
    }
}

public struct MetadataRecord: Codable, FetchableRecord, PersistableRecord, Hashable, Sendable {
    public static let databaseTableName = "metadata"

    public var profileId: Int
    public var thingType: MetadataType
    public var thingId: Int64
    public var seen: Bool
    public var notified: Bool

    public init(
        profileId: Int,
        thingType: MetadataType,
        thingId: Int64,
        seen: Bool = false,
        notified: Bool = false
    ) {
        self.profileId = profileId
        self.thingType = thingType
        self.thingId = thingId
        self.seen = seen
        self.notified = notified
    }
}
