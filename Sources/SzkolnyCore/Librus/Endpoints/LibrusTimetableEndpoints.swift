// szkolny-ios/Sources/SzkolnyCore/Librus/Endpoints/LibrusTimetableEndpoints.swift

import Foundation

public enum LibrusTimetableEndpoints {
    public static func defaultWeekStart(referenceToday: SchoolDate = .today()) -> SchoolDate {
        var weekStart = referenceToday.mondayOfWeek()
        if referenceToday.weekdayIndex > 4 {
            weekStart = weekStart.addingDays(7)
        }
        return weekStart
    }

    public static func fetch(
        session: LibrusSessionData,
        client: LibrusApiClient,
        db: AppDatabase
    ) async throws {
        session.preloadClassroomsIfNeeded(from: db)
        let weekStart = session.weekStart ?? defaultWeekStart()
        let (data, _, _) = try await client.apiGet(
            tag: "LibrusApiTimetables",
            endpoint: "Timetables?weekStart=\(weekStart.isoDateString)",
            accessToken: session.apiAccessToken
        )
        try parseTimetableJSON(data, session: session, weekStart: weekStart)
        session.setSyncNext(endpointId: .apiTimetables, syncInSeconds: EndpointTimerRecord.syncAlways)
    }

    @discardableResult
    public static func parseTimetableJSON(
        _ data: Data,
        session: LibrusSessionData,
        weekStart: SchoolDate? = nil,
        referenceToday: SchoolDate = .today()
    ) throws -> [LessonRecord] {
        let root = try LibrusJSON.decodeObject(data)
        let days = LibrusJSON.dict(root, "Timetable") ?? [:]
        var parsed: [LessonRecord] = []

        var parsedDates: [SchoolDate] = []

        for dateString in days.keys.sorted() {
            guard let lessonDate = SchoolDate.fromYMD(dateString) else { continue }
            parsedDates.append(lessonDate)

            guard let daySlots = days[dateString] as? [Any], !daySlots.isEmpty else {
                let noLessons = LessonRecord(
                    profileId: session.profileId,
                    id: Int64(lessonDate.value),
                    type: LessonRecord.typeNoLessons,
                    date: lessonDate.value
                )
                parsed.append(noLessons)
                session.lessonList.append(noLessons)
                continue
            }

            var lessonsFound = false
            for slot in daySlots {
                guard let slotArray = slot as? [[String: Any]], !slotArray.isEmpty else {
                    continue
                }
                lessonsFound = true
                for lessonDict in slotArray {
                    if let record = parseLessonDict(lessonDict, lessonDate: lessonDate, session: session, referenceToday: referenceToday) {
                        parsed.append(record)
                    }
                }
            }

            if !lessonsFound {
                let noLessons = LessonRecord(
                    profileId: session.profileId,
                    id: Int64(lessonDate.value),
                    type: LessonRecord.typeNoLessons,
                    date: lessonDate.value
                )
                parsed.append(noLessons)
                session.lessonList.append(noLessons)
            }
        }

        let resolvedStart = weekStart ?? parsedDates.min() ?? defaultWeekStart(referenceToday: referenceToday)
        let resolvedEnd = resolvedStart.addingDays(6)

        if session.timetableNotPublic {
            session.timetableNotPublic = false
        }
        session.toRemove.append(.timetable(dateFrom: resolvedStart, dateTo: resolvedEnd))
        return parsed
    }

    private static func parseLessonDict(
        _ lesson: [String: Any],
        lessonDate: SchoolDate,
        session: LibrusSessionData,
        referenceToday: SchoolDate
    ) -> LessonRecord? {
        let isSubstitution = LibrusJSON.bool(lesson, "IsSubstitutionClass") ?? false
        let isCancelled = LibrusJSON.bool(lesson, "IsCanceled") ?? false

        guard let lessonNo = LibrusJSON.int(lesson, "LessonNo"),
              let startTime = SchoolTime.fromHM(LibrusJSON.string(lesson, "HourFrom")),
              let endTime = SchoolTime.fromHM(LibrusJSON.string(lesson, "HourTo")) else {
            return nil
        }

        let subjectId = LibrusJSON.nestedID(lesson, "Subject")
        let teacherId = LibrusJSON.nestedID(lesson, "Teacher")
        let classroomId = LibrusJSON.nestedID(lesson, "Classroom") ?? -1
        let virtualClassId = LibrusJSON.nestedID(lesson, "VirtualClass")
        let teamId = LibrusJSON.nestedID(lesson, "Class") ?? virtualClassId
        let classroomName = session.classrooms[classroomId]?.name

        var record = LessonRecord(profileId: session.profileId, id: -1)

        if isSubstitution && isCancelled {
            guard let newDate = SchoolDate.fromYMD(LibrusJSON.string(lesson, "NewDate")),
                  let newLessonNo = LibrusJSON.int(lesson, "NewLessonNo"),
                  let newStart = SchoolTime.fromHM(LibrusJSON.string(lesson, "NewHourFrom")),
                  let newEnd = SchoolTime.fromHM(LibrusJSON.string(lesson, "NewHourTo")) else {
                return nil
            }
            let newSubjectId = LibrusJSON.nestedID(lesson, "NewSubject")
            let newTeacherId = LibrusJSON.nestedID(lesson, "NewTeacher")
            let newClassroomId = LibrusJSON.nestedID(lesson, "NewClassroom") ?? -1
            let newVirtualClassId = LibrusJSON.nestedID(lesson, "NewVirtualClass")
            let newTeamId = LibrusJSON.nestedID(lesson, "NewClass") ?? newVirtualClassId

            record.type = LessonRecord.typeShiftedSource
            record.oldDate = lessonDate.value
            record.oldLessonNumber = lessonNo
            record.oldStartTime = startTime.value
            record.oldEndTime = endTime.value
            record.oldSubjectId = subjectId
            record.oldTeacherId = teacherId
            record.oldTeamId = teamId
            record.oldClassroom = classroomName

            record.date = newDate.value
            record.lessonNumber = newLessonNo
            record.startTime = newStart.value
            record.endTime = newEnd.value
            record.subjectId = newSubjectId
            record.teacherId = newTeacherId
            record.teamId = newTeamId
            record.classroom = session.classrooms[newClassroomId]?.name
        } else if isSubstitution {
            guard let oldDate = SchoolDate.fromYMD(LibrusJSON.string(lesson, "OrgDate")),
                  let oldLessonNo = LibrusJSON.int(lesson, "OrgLessonNo"),
                  let oldStart = SchoolTime.fromHM(LibrusJSON.string(lesson, "OrgHourFrom")),
                  let oldEnd = SchoolTime.fromHM(LibrusJSON.string(lesson, "OrgHourTo")) else {
                return nil
            }
            let oldSubjectId = LibrusJSON.nestedID(lesson, "OrgSubject")
            let oldTeacherId = LibrusJSON.nestedID(lesson, "OrgTeacher")
            let oldClassroomId = LibrusJSON.nestedID(lesson, "OrgClassroom") ?? -1
            let oldVirtualClassId = LibrusJSON.nestedID(lesson, "OrgVirtualClass")
            let oldTeamId = LibrusJSON.nestedID(lesson, "OrgClass") ?? oldVirtualClassId

            record.type = (lessonDate == oldDate && lessonNo == oldLessonNo)
                ? LessonRecord.typeChange
                : LessonRecord.typeShiftedTarget
            record.oldDate = oldDate.value
            record.oldLessonNumber = oldLessonNo
            record.oldStartTime = oldStart.value
            record.oldEndTime = oldEnd.value
            record.oldSubjectId = oldSubjectId
            record.oldTeacherId = oldTeacherId
            record.oldTeamId = oldTeamId
            record.oldClassroom = session.classrooms[oldClassroomId]?.name

            record.date = lessonDate.value
            record.lessonNumber = lessonNo
            record.startTime = startTime.value
            record.endTime = endTime.value
            record.subjectId = subjectId
            record.teacherId = teacherId
            record.teamId = teamId
            record.classroom = classroomName
        } else if isCancelled {
            record.type = LessonRecord.typeCancelled
            record.oldDate = lessonDate.value
            record.oldLessonNumber = lessonNo
            record.oldStartTime = startTime.value
            record.oldEndTime = endTime.value
            record.oldSubjectId = subjectId
            record.oldTeacherId = teacherId
            record.oldTeamId = teamId
            record.oldClassroom = classroomName
        } else {
            record.type = LessonRecord.typeNormal
            record.date = lessonDate.value
            record.lessonNumber = lessonNo
            record.startTime = startTime.value
            record.endTime = endTime.value
            record.subjectId = subjectId
            record.teacherId = teacherId
            record.teamId = teamId
            record.classroom = classroomName
        }

        record.assignStableIDs()

        let isSeen = (session.profile?.empty ?? false) || lessonDate < referenceToday
        if record.type != LessonRecord.typeNormal {
            session.metadataList.append(MetadataRecord(
                profileId: session.profileId,
                thingType: .lessonChange,
                thingId: record.id,
                seen: isSeen,
                notified: isSeen
            ))
        }

        session.lessonList.append(record)
        return record
    }
}
