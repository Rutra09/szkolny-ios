// szkolny-ios/Sources/SzkolnyCore/Librus/Endpoints/LibrusAgendaEndpoints.swift

import Foundation

public enum LibrusAgendaEndpoints {
    public static func fetch(
        endpointId: LibrusEndpointID,
        session: LibrusSessionData,
        client: LibrusApiClient,
        db: AppDatabase
    ) async throws {
        let token = session.apiAccessToken
        switch endpointId {
        case .apiEventTypes:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiEventTypes", endpoint: "HomeWorks/Categories", accessToken: token)
            try parseEventTypesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiEventTypes, syncInSeconds: 4 * LibrusConstants.daySeconds)

        case .apiEvents:
            session.preloadEventTypesIfNeeded(from: db)
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiEvents", endpoint: "HomeWorks", accessToken: token)
            try parseEventsJSON(data, session: session)
            session.setSyncNext(endpointId: .apiEvents, syncInSeconds: EndpointTimerRecord.syncAlways)

        case .apiHomework:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiHomework", endpoint: "HomeWorkAssignments", accessToken: token)
            try parseHomeworkJSON(data, session: session)
            session.setSyncNext(endpointId: .apiHomework, syncInSeconds: EndpointTimerRecord.syncAlways)

        case .apiPtMeetings:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiPtMeetings", endpoint: "ParentTeacherConferences", accessToken: token)
            try parsePtMeetingsJSON(data, session: session)
            session.setSyncNext(endpointId: .apiPtMeetings, syncInSeconds: 12 * LibrusConstants.hourSeconds)

        case .apiTeacherFreeDays:
            session.preloadTeacherAbsenceTypesIfNeeded(from: db)
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiTeacherFreeDays", endpoint: "TeacherFreeDays", accessToken: token)
            try parseTeacherFreeDaysJSON(data, session: session)
            session.setSyncNext(endpointId: .apiTeacherFreeDays, syncInSeconds: 6 * LibrusConstants.hourSeconds, forceFeatureType: .agenda)

        default:
            break
        }
    }

    public static func parseEventTypesJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let categories = LibrusJSON.array(root, "Categories") else { return }

        for cat in categories {
            guard let id = LibrusJSON.int64(cat, "Id") else { continue }
            let name = LibrusJSON.string(cat, "Name") ?? ""
            let color = LibrusConstants.colorHex(for: LibrusJSON.nestedInt(cat, "Color"))
            session.eventTypes[id] = EventTypeRecord(
                profileId: session.profileId,
                id: id,
                name: name,
                color: color
            )
        }
    }

    @discardableResult
    public static func parseEventsJSON(_ data: Data, session: LibrusSessionData) throws -> [EventRecord] {
        let root = try LibrusJSON.decodeObject(data)
        guard let homeWorks = LibrusJSON.array(root, "HomeWorks") else { return [] }

        let isProfileEmpty = session.profile?.empty ?? false
        var parsed: [EventRecord] = []

        for event in homeWorks {
            guard let id = LibrusJSON.int64(event, "Id"),
                  let eventDate = SchoolDate.fromYMD(LibrusJSON.string(event, "Date")) else {
                continue
            }
            var topic = (LibrusJSON.string(event, "Content") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let type = LibrusJSON.nestedID(event, "Category") ?? -1
            let teacherId = LibrusJSON.nestedID(event, "CreatedBy") ?? -1
            let subjectId = LibrusJSON.nestedID(event, "Subject") ?? -1
            let teamId = LibrusJSON.nestedID(event, "Class") ?? -1

            let lessonNo = LibrusJSON.int(event, "LessonNo")
            let rangeStart = lessonNo.flatMap { session.lessonRanges[$0]?.start }
            let startTime = rangeStart ?? SchoolTime.fromHM(LibrusJSON.string(event, "TimeFrom"))
            let addedDate = SchoolDate.parseISOTimestampMillis(LibrusJSON.string(event, "AddDate"))

            if let onlineLesson = LibrusJSON.dict(event, "onlineLessonUrl") {
                let textPrefix = LibrusJSON.string(onlineLesson, "text").map { "\($0) - " } ?? ""
                let url = LibrusJSON.string(onlineLesson, "url") ?? ""
                if !url.isEmpty || !textPrefix.isEmpty {
                    topic += "\n\n\(textPrefix)\(url)"
                }
            }

            let record = EventRecord(
                profileId: session.profileId,
                id: id,
                date: eventDate,
                time: startTime,
                topic: topic,
                color: nil,
                type: type,
                teacherId: teacherId,
                subjectId: subjectId,
                teamId: teamId,
                addedDate: addedDate
            )
            parsed.append(record)
            session.eventList.append(record)
            session.metadataList.append(MetadataRecord(
                profileId: session.profileId,
                thingType: .event,
                thingId: id,
                seen: isProfileEmpty,
                notified: isProfileEmpty
            ))
        }

        session.toRemove.append(.events(exceptTypes: [EventRecord.typeHomework, EventRecord.typePtMeeting]))
        return parsed
    }

    @discardableResult
    public static func parseHomeworkJSON(_ data: Data, session: LibrusSessionData) throws -> [EventRecord] {
        let root = try LibrusJSON.decodeObject(data)
        guard let assignments = LibrusJSON.array(root, "HomeWorkAssignments") else { return [] }

        let isProfileEmpty = session.profile?.empty ?? false
        var parsed: [EventRecord] = []

        for hw in assignments {
            guard let id = LibrusJSON.int64(hw, "Id"),
                  let dueDate = SchoolDate.fromYMD(LibrusJSON.string(hw, "DueDate")) else {
                continue
            }
            let topicTitle = LibrusJSON.string(hw, "Topic") ?? ""
            let textBody = LibrusJSON.string(hw, "Text") ?? ""
            let topic = [topicTitle, textBody].filter { !$0.isEmpty }.joined(separator: "\n")
            let teacherId = LibrusJSON.nestedID(hw, "Teacher") ?? -1
            let addedDate = SchoolDate.fromYMD(LibrusJSON.string(hw, "Date"))?.millis ?? Int64(Date().timeIntervalSince1970 * 1000)

            let record = EventRecord(
                profileId: session.profileId,
                id: id,
                date: dueDate,
                time: nil,
                topic: topic,
                color: nil,
                type: EventRecord.typeHomework,
                teacherId: teacherId,
                subjectId: -1,
                teamId: -1,
                addedDate: addedDate
            )
            parsed.append(record)
            session.eventList.append(record)
            session.metadataList.append(MetadataRecord(
                profileId: session.profileId,
                thingType: .homework,
                thingId: id,
                seen: isProfileEmpty,
                notified: isProfileEmpty
            ))
        }

        session.toRemove.append(.events(type: EventRecord.typeHomework))
        return parsed
    }

    @discardableResult
    public static func parsePtMeetingsJSON(_ data: Data, session: LibrusSessionData) throws -> [EventRecord] {
        let root = try LibrusJSON.decodeObject(data)
        guard let meetings = LibrusJSON.array(root, "ParentTeacherConferences") else { return [] }

        let isProfileEmpty = session.profile?.empty ?? false
        var parsed: [EventRecord] = []

        for meeting in meetings {
            guard let id = LibrusJSON.int64(meeting, "Id"),
                  let eventDate = SchoolDate.fromYMD(LibrusJSON.string(meeting, "Date")) else {
                continue
            }
            let topic = LibrusJSON.string(meeting, "Topic") ?? ""
            let teacherId = LibrusJSON.nestedID(meeting, "Teacher") ?? -1
            let timeStr = LibrusJSON.string(meeting, "Time")
            let startTime: SchoolTime? = (timeStr == "00:00:00") ? nil : SchoolTime.fromHM(timeStr)

            let record = EventRecord(
                profileId: session.profileId,
                id: id,
                date: eventDate,
                time: startTime,
                topic: topic,
                color: nil,
                type: EventRecord.typePtMeeting,
                teacherId: teacherId,
                subjectId: -1,
                teamId: session.teamClass?.id ?? -1
            )
            parsed.append(record)
            session.eventList.append(record)
            session.metadataList.append(MetadataRecord(
                profileId: session.profileId,
                thingType: .event,
                thingId: id,
                seen: isProfileEmpty,
                notified: isProfileEmpty
            ))
        }

        session.toRemove.append(.events(type: EventRecord.typePtMeeting))
        return parsed
    }

    @discardableResult
    public static func parseTeacherFreeDaysJSON(_ data: Data, session: LibrusSessionData) throws -> [TeacherAbsenceRecord] {
        let root = try LibrusJSON.decodeObject(data)
        guard let freeDays = LibrusJSON.array(root, "TeacherFreeDays") else { return [] }

        let isProfileEmpty = session.profile?.empty ?? false
        var parsed: [TeacherAbsenceRecord] = []

        for item in freeDays {
            guard let id = LibrusJSON.int64(item, "Id"),
                  let teacherId = LibrusJSON.nestedID(item, "Teacher"),
                  let dateFrom = SchoolDate.fromYMD(LibrusJSON.string(item, "DateFrom")),
                  let dateTo = SchoolDate.fromYMD(LibrusJSON.string(item, "DateTo")) else {
                continue
            }
            let timeFrom = SchoolTime.fromHM(LibrusJSON.string(item, "TimeFrom"))
            let timeTo = SchoolTime.fromHM(LibrusJSON.string(item, "TimeTo"))

            let record = TeacherAbsenceRecord(
                profileId: session.profileId,
                id: id,
                type: -1,
                name: nil,
                dateFrom: dateFrom,
                dateTo: dateTo,
                timeFrom: timeFrom,
                timeTo: timeTo,
                teacherId: teacherId
            )
            parsed.append(record)
            session.teacherAbsenceList.append(record)
            session.metadataList.append(MetadataRecord(
                profileId: session.profileId,
                thingType: .teacherAbsence,
                thingId: id,
                seen: true,
                notified: isProfileEmpty
            ))
        }

        return parsed
    }
}
