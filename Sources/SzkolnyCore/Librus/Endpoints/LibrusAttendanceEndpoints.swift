// szkolny-ios/Sources/SzkolnyCore/Librus/Endpoints/LibrusAttendanceEndpoints.swift

import Foundation

public enum LibrusAttendanceEndpoints {
    public static func fetch(
        endpointId: LibrusEndpointID,
        session: LibrusSessionData,
        client: LibrusApiClient,
        db: AppDatabase
    ) async throws {
        let token = session.apiAccessToken
        switch endpointId {
        case .apiAttendanceTypes:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiAttendanceTypes", endpoint: "Attendances/Types", accessToken: token)
            try parseAttendanceTypesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiAttendanceTypes, syncInSeconds: 2 * LibrusConstants.daySeconds)

        case .apiAttendances:
            session.preloadAttendanceTypesIfNeeded(from: db)
            session.preloadLibrusLessonsIfNeeded(from: db)
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiAttendances", endpoint: "Attendances", accessToken: token)
            try parseAttendanceJSON(data, session: session)
            session.setSyncNext(endpointId: .apiAttendances, syncInSeconds: EndpointTimerRecord.syncAlways)

        default:
            break
        }
    }

    public static func parseAttendanceTypesJSON(
        _ data: Data,
        session: LibrusSessionData,
        attendanceManager: AttendanceManager = AttendanceManager()
    ) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let types = LibrusJSON.array(root, "Types") else { return }

        for item in types {
            guard let id = LibrusJSON.int64(item, "Id") else { continue }
            let typeName = LibrusJSON.string(item, "Name") ?? ""
            let typeSymbol = LibrusJSON.string(item, "Short") ?? ""
            let typeColor = parseHexColor(LibrusJSON.string(item, "ColorRGB"))
            let isStandard = LibrusJSON.bool(item, "Standard") ?? false

            let standardId = LibrusJSON.nestedID(item, "StandardType") ?? id
            let baseType: Int
            switch standardId {
            case 1: baseType = AttendanceRecord.typeAbsent
            case 2: baseType = AttendanceRecord.typeBelated
            case 3: baseType = AttendanceRecord.typeAbsentExcused
            case 4: baseType = AttendanceRecord.typeReleased
            default:
                baseType = isStandard ? AttendanceRecord.typePresent : AttendanceRecord.typePresentCustom
            }

            let typeShort = isStandard ? attendanceManager.typeShort(for: baseType) : typeSymbol
            session.attendanceTypes[id] = AttendanceTypeRecord(
                profileId: session.profileId,
                id: id,
                baseType: baseType,
                typeName: typeName,
                typeShort: typeShort,
                typeSymbol: typeSymbol,
                typeColor: typeColor
            )
        }
    }

    @discardableResult
    public static func parseAttendanceJSON(_ data: Data, session: LibrusSessionData) throws -> [AttendanceRecord] {
        let root = try LibrusJSON.decodeObject(data)
        guard let attendances = LibrusJSON.array(root, "Attendances") else { return [] }

        let isProfileEmpty = session.profile?.empty ?? false
        var parsed: [AttendanceRecord] = []

        for item in attendances {
            guard let rawId = LibrusJSON.string(item, "Id") else { continue }
            let digitsOnly = rawId.replacingOccurrences(of: "[^0-9]", with: "", options: .regularExpression)
            guard let id = Int64(digitsOnly),
                  let lessonNo = LibrusJSON.int(item, "LessonNo"),
                  let lessonDate = SchoolDate.fromYMD(LibrusJSON.string(item, "Date")),
                  let semester = LibrusJSON.int(item, "Semester"),
                  let typeId = LibrusJSON.nestedID(item, "Type"),
                  let addDateStr = LibrusJSON.string(item, "AddDate") else {
                continue
            }

            let lessonId = LibrusJSON.nestedID(item, "Lesson") ?? -1
            let teacherId = LibrusJSON.nestedID(item, "AddedBy")
            let attType = session.attendanceTypes[typeId]
            let startTime = session.lessonRanges[lessonNo]?.start
            let librusLesson = lessonId != -1 ? session.librusLessons[lessonId] : nil
            let addedDate = SchoolDate.parseISOTimestampMillis(addDateStr)

            let record = AttendanceRecord(
                profileId: session.profileId,
                id: id,
                baseType: attType?.baseType ?? AttendanceRecord.typeUnknown,
                typeName: attType?.typeName ?? "nieznany rodzaj",
                typeShort: attType?.typeShort ?? "?",
                typeSymbol: attType?.typeSymbol ?? "?",
                typeColor: attType?.typeColor,
                date: lessonDate,
                startTime: startTime,
                semester: semester,
                teacherId: teacherId ?? librusLesson?.teacherId ?? -1,
                subjectId: librusLesson?.subjectId ?? -1,
                addedDate: addedDate,
                lessonNumber: lessonNo
            )

            parsed.append(record)
            session.attendanceList.append(record)

            if attType?.baseType != AttendanceRecord.typePresent {
                let autoAck = isProfileEmpty
                    || attType?.baseType == AttendanceRecord.typePresentCustom
                    || (attType?.baseType ?? AttendanceRecord.typeUnknown) == AttendanceRecord.typeUnknown
                session.metadataList.append(MetadataRecord(
                    profileId: session.profileId,
                    thingType: .attendance,
                    thingId: id,
                    seen: autoAck,
                    notified: autoAck
                ))
            }
        }

        return parsed
    }

    private static func parseHexColor(_ raw: String?) -> Int? {
        guard let raw else { return nil }
        let clean = raw.trimmingCharacters(in: CharacterSet(charactersIn: "# \t\n\r"))
        guard !clean.isEmpty, let rgb = Int(clean, radix: 16) else { return nil }
        return 0xFF000000 | rgb
    }
}
