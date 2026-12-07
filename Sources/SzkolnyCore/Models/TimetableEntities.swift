// szkolny-ios/Sources/SzkolnyCore/Models/TimetableEntities.swift

import Foundation
import GRDB

public struct LessonRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "timetable"

    public static let typeNoLessons = -1
    public static let typeNormal = 0
    public static let typeCancelled = 1
    public static let typeChange = 2
    public static let typeShiftedSource = 3
    public static let typeShiftedTarget = 4

    public var profileId: Int
    public var id: Int64
    public var type: Int
    public var date: Int?
    public var lessonNumber: Int?
    public var startTime: Int?
    public var endTime: Int?
    public var subjectId: Int64?
    public var teacherId: Int64?
    public var teamId: Int64?
    public var classroom: String?

    public var oldDate: Int?
    public var oldLessonNumber: Int?
    public var oldStartTime: Int?
    public var oldEndTime: Int?
    public var oldSubjectId: Int64?
    public var oldTeacherId: Int64?
    public var oldTeamId: Int64?
    public var oldClassroom: String?

    public var isExtra: Bool
    public var ownerId: Int64
    public var color: Int?
    public var keep: Bool

    public init(
        profileId: Int,
        id: Int64 = -1,
        type: Int = LessonRecord.typeNormal,
        date: Int? = nil,
        lessonNumber: Int? = nil,
        startTime: Int? = nil,
        endTime: Int? = nil,
        subjectId: Int64? = nil,
        teacherId: Int64? = nil,
        teamId: Int64? = nil,
        classroom: String? = nil,
        oldDate: Int? = nil,
        oldLessonNumber: Int? = nil,
        oldStartTime: Int? = nil,
        oldEndTime: Int? = nil,
        oldSubjectId: Int64? = nil,
        oldTeacherId: Int64? = nil,
        oldTeamId: Int64? = nil,
        oldClassroom: String? = nil,
        isExtra: Bool = false,
        ownerId: Int64 = -1,
        color: Int? = nil,
        keep: Bool = true
    ) {
        self.profileId = profileId
        self.id = id
        self.type = type
        self.date = date
        self.lessonNumber = lessonNumber
        self.startTime = startTime
        self.endTime = endTime
        self.subjectId = subjectId
        self.teacherId = teacherId
        self.teamId = teamId
        self.classroom = classroom
        self.oldDate = oldDate
        self.oldLessonNumber = oldLessonNumber
        self.oldStartTime = oldStartTime
        self.oldEndTime = oldEndTime
        self.oldSubjectId = oldSubjectId
        self.oldTeacherId = oldTeacherId
        self.oldTeamId = oldTeamId
        self.oldClassroom = oldClassroom
        self.isExtra = isExtra
        self.ownerId = ownerId
        self.color = color
        self.keep = keep
    }

    public var displayDateValue: Int? {
        if type == Self.typeShiftedSource { return oldDate }
        return date ?? oldDate
    }

    public var displayDate: SchoolDate? {
        displayDateValue.map { SchoolDate(value: $0) }
    }

    public var displayStartTimeValue: Int? {
        if type == Self.typeShiftedSource { return oldStartTime }
        return startTime ?? oldStartTime
    }

    public var displayStartTime: SchoolTime? {
        displayStartTimeValue.map { SchoolTime(value: $0) }
    }

    public var displayEndTime: SchoolTime? {
        if type == Self.typeShiftedSource { return oldEndTime.map { SchoolTime(value: $0) } }
        return (endTime ?? oldEndTime).map { SchoolTime(value: $0) }
    }

    public var displayLessonNumber: Int? {
        if type == Self.typeShiftedSource { return oldLessonNumber }
        return lessonNumber ?? oldLessonNumber
    }

    public var displaySubjectId: Int64? {
        if type == Self.typeShiftedSource { return oldSubjectId }
        return subjectId ?? oldSubjectId
    }

    public var displayTeacherId: Int64? {
        if type == Self.typeShiftedSource { return oldTeacherId }
        return teacherId ?? oldTeacherId
    }

    public var displayTeamId: Int64? {
        if type == Self.typeShiftedSource { return oldTeamId }
        return teamId ?? oldTeamId
    }

    public var displayClassroom: String? {
        if type == Self.typeShiftedSource { return oldClassroom }
        return classroom ?? oldClassroom
    }

    public var isCancelled: Bool {
        type == Self.typeCancelled || type == Self.typeShiftedSource
    }

    public var isChange: Bool {
        type == Self.typeChange || type == Self.typeShiftedTarget
    }

    public mutating func assignStableIDs() {
        let timestamp: Int64
        if let d = displayDate {
            timestamp = d.combine(with: displayStartTime) / 1000
        } else {
            timestamp = 0
        }
        var hasher = Hasher()
        hasher.combine(profileId)
        hasher.combine(type)
        hasher.combine(date)
        hasher.combine(startTime)
        hasher.combine(endTime)
        hasher.combine(subjectId)
        hasher.combine(teacherId)
        hasher.combine(teamId)
        hasher.combine(classroom)
        hasher.combine(oldDate)
        hasher.combine(oldStartTime)
        hasher.combine(oldSubjectId)
        let hashPart = Int64(abs(hasher.finalize()) & 0xFFFF)
        self.ownerId = timestamp
        self.id = (timestamp / 6) * 10 + hashPart
    }
}

public struct LessonFull: Identifiable, Hashable, Sendable {
    public var id: Int64 { lesson.id }
    public var lesson: LessonRecord
    public var subjectName: String
    public var subjectShortName: String
    public var teacherName: String
    public var teamName: String
    public var oldSubjectName: String?
    public var oldTeacherName: String?
    public var seen: Bool
    public var isManualOverride: Bool

    public init(
        lesson: LessonRecord,
        subjectName: String = "",
        subjectShortName: String = "",
        teacherName: String = "",
        teamName: String = "",
        oldSubjectName: String? = nil,
        oldTeacherName: String? = nil,
        seen: Bool = true,
        isManualOverride: Bool = false
    ) {
        self.lesson = lesson
        self.subjectName = subjectName
        self.subjectShortName = subjectShortName
        self.teacherName = teacherName
        self.teamName = teamName
        self.oldSubjectName = oldSubjectName
        self.oldTeacherName = oldTeacherName
        self.seen = seen
        self.isManualOverride = isManualOverride
    }

    public var annotationText: String? {
        switch lesson.type {
        case LessonRecord.typeCancelled:
            return "Odwołana"
        case LessonRecord.typeChange:
            if let oldSubject = oldSubjectName, !oldSubject.isEmpty, oldSubject != subjectName {
                return "Zastępstwo za: \(oldSubject)"
            }
            return "Zastępstwo"
        case LessonRecord.typeShiftedSource:
            if let newD = lesson.date.map({ SchoolDate(value: $0) }),
               lesson.date != lesson.oldDate {
                let timeStr = lesson.startTime.map { SchoolTime(value: $0).formattedHM } ?? ""
                return "Przeniesiona na \(newD.shortFormattedPL) \(timeStr)".trimmingCharacters(in: .whitespaces)
            } else if let newT = lesson.startTime.map({ SchoolTime(value: $0) }),
                      lesson.startTime != lesson.oldStartTime {
                return "Przeniesiona na \(newT.formattedHM)"
            }
            return "Przeniesiona"
        case LessonRecord.typeShiftedTarget:
            if let oldD = lesson.oldDate.map({ SchoolDate(value: $0) }),
               lesson.date != lesson.oldDate {
                let timeStr = lesson.oldStartTime.map { SchoolTime(value: $0).formattedHM } ?? ""
                return "Przeniesiona z \(oldD.shortFormattedPL) \(timeStr)".trimmingCharacters(in: .whitespaces)
            } else if let oldT = lesson.oldStartTime.map({ SchoolTime(value: $0) }),
                      lesson.startTime != lesson.oldStartTime {
                return "Przeniesiona z \(oldT.formattedHM)"
            }
            return "Przeniesiona lekcja"
        default:
            return nil
        }
    }
}

public struct TimetableManualRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "timetableManual"

    public static let typeNormal = 0
    public static let typeCancelled = 1
    public static let typeRemoved = 5

    public static let repeatWeekly = 0
    public static let repeatOnce = 1

    public var id: Int64?
    public var profileId: Int
    public var type: Int
    public var repeatBy: Int
    public var date: Int?
    public var weekDay: Int?
    public var lessonNumber: Int?
    public var startTime: Int?
    public var endTime: Int?
    public var subjectId: Int64?
    public var teacherId: Int64?
    public var teamId: Int64?
    public var classroom: String?

    public init(
        id: Int64? = nil,
        profileId: Int,
        type: Int = TimetableManualRecord.typeNormal,
        repeatBy: Int = TimetableManualRecord.repeatOnce,
        date: Int? = nil,
        weekDay: Int? = nil,
        lessonNumber: Int? = nil,
        startTime: Int? = nil,
        endTime: Int? = nil,
        subjectId: Int64? = nil,
        teacherId: Int64? = nil,
        teamId: Int64? = nil,
        classroom: String? = nil
    ) {
        self.id = id
        self.profileId = profileId
        self.type = type
        self.repeatBy = repeatBy
        self.date = date
        self.weekDay = weekDay
        self.lessonNumber = lessonNumber
        self.startTime = startTime
        self.endTime = endTime
        self.subjectId = subjectId
        self.teacherId = teacherId
        self.teamId = teamId
        self.classroom = classroom
    }
}
