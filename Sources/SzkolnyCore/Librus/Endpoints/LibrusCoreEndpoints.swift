// szkolny-ios/Sources/SzkolnyCore/Librus/Endpoints/LibrusCoreEndpoints.swift

import Foundation

public enum LibrusJSON {
    public static func decodeObject(_ data: Data) throws -> [String: Any] {
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ApiError(tag: "LibrusJSON", code: .responseEmpty)
        }
        return obj
    }

    public static func dict(_ obj: [String: Any]?, _ key: String) -> [String: Any]? {
        obj?[key] as? [String: Any]
    }

    public static func array(_ obj: [String: Any]?, _ key: String) -> [[String: Any]]? {
        obj?[key] as? [[String: Any]]
    }

    public static func string(_ obj: [String: Any]?, _ key: String) -> String? {
        guard let raw = obj?[key] else { return nil }
        if let s = raw as? String { return s }
        if let n = raw as? NSNumber, !(raw is Bool) { return n.stringValue }
        return nil
    }

    public static func int(_ obj: [String: Any]?, _ key: String) -> Int? {
        guard let raw = obj?[key] else { return nil }
        if let i = raw as? Int { return i }
        if let n = raw as? NSNumber, !(raw is Bool) { return n.intValue }
        if let s = raw as? String { return Int(s) }
        return nil
    }

    public static func int64(_ obj: [String: Any]?, _ key: String) -> Int64? {
        guard let raw = obj?[key] else { return nil }
        if let i = raw as? Int64 { return i }
        if let i = raw as? Int { return Int64(i) }
        if let n = raw as? NSNumber, !(raw is Bool) { return n.int64Value }
        if let s = raw as? String { return Int64(s) }
        return nil
    }

    public static func float(_ obj: [String: Any]?, _ key: String) -> Float? {
        guard let raw = obj?[key] else { return nil }
        if let f = raw as? Float { return f }
        if let d = raw as? Double { return Float(d) }
        if let n = raw as? NSNumber, !(raw is Bool) { return n.floatValue }
        if let s = raw as? String { return Float(s.replacingOccurrences(of: ",", with: ".")) }
        return nil
    }

    public static func bool(_ obj: [String: Any]?, _ key: String) -> Bool? {
        guard let raw = obj?[key] else { return nil }
        if let b = raw as? Bool { return b }
        if let i = raw as? Int { return i != 0 }
        if let s = raw as? String {
            switch s.lowercased() {
            case "true", "1": return true
            case "false", "0": return false
            default: return nil
            }
        }
        return nil
    }

    public static func nestedID(_ obj: [String: Any]?, _ key: String) -> Int64? {
        int64(dict(obj, key), "Id")
    }

    public static func nestedInt(_ obj: [String: Any]?, _ key: String) -> Int? {
        int(dict(obj, key), "Id")
    }
}

public enum LibrusCoreEndpoints {
    // MARK: - Sync Fetchers

    public static func fetch(
        endpointId: LibrusEndpointID,
        session: LibrusSessionData,
        client: LibrusApiClient,
        db: AppDatabase
    ) async throws {
        let token = session.apiAccessToken
        switch endpointId {
        case .apiMe:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiMe", endpoint: "Me", accessToken: token)
            try parseMeJSON(data, session: session)
            session.setSyncNext(endpointId: .apiMe, syncInSeconds: 2 * LibrusConstants.daySeconds)

        case .apiSchools:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiSchools", endpoint: "Schools", accessToken: token)
            try parseSchoolsJSON(data, session: session)
            session.setSyncNext(endpointId: .apiSchools, syncInSeconds: 4 * LibrusConstants.daySeconds)

        case .apiUnits:
            if session.unitId == 0 {
                session.setSyncNext(endpointId: .apiUnits, syncInSeconds: 12 * LibrusConstants.daySeconds)
                return
            }
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiUnits", endpoint: "Units", accessToken: token)
            try parseUnitsJSON(data, session: session)
            session.setSyncNext(endpointId: .apiUnits, syncInSeconds: 7 * LibrusConstants.daySeconds)

        case .apiClasses:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiClasses", endpoint: "Classes", accessToken: token)
            try parseClassesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiClasses, syncInSeconds: 4 * LibrusConstants.daySeconds)

        case .apiVirtualClasses:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiVirtualClasses", endpoint: "VirtualClasses", accessToken: token)
            try parseVirtualClassesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiVirtualClasses, syncInSeconds: 4 * LibrusConstants.daySeconds)

        case .apiUsers:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiUsers", endpoint: "Users", accessToken: token)
            try parseUsersJSON(data, session: session)
            session.setSyncNext(endpointId: .apiUsers, syncInSeconds: 4 * LibrusConstants.daySeconds)

        case .apiSubjects:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiSubjects", endpoint: "Subjects", accessToken: token)
            try parseSubjectsJSON(data, session: session)
            session.setSyncNext(endpointId: .apiSubjects, syncInSeconds: 4 * LibrusConstants.daySeconds)

        case .apiClassrooms:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiClassrooms", endpoint: "Classrooms", accessToken: token)
            try parseClassroomsJSON(data, session: session)
            session.setSyncNext(endpointId: .apiClassrooms, syncInSeconds: 4 * LibrusConstants.daySeconds)

        case .apiLessons:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiLessons", endpoint: "Lessons", accessToken: token)
            try parseLessonsJSON(data, session: session)
            session.setSyncNext(endpointId: .apiLessons, syncInSeconds: 4 * LibrusConstants.daySeconds)

        case .apiLuckyNumber:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiLuckyNumber", endpoint: "LuckyNumbers", accessToken: token)
            let nextSync = try parseLuckyNumberJSON(data, session: session)
            session.setSyncNext(endpointId: .apiLuckyNumber, syncAtMillis: nextSync)

        default:
            break
        }
    }

    // MARK: - Public Pure Parsers

    public static func parseMeJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        let me = LibrusJSON.dict(root, "Me")
        let account = LibrusJSON.dict(me, "Account")
        let user = LibrusJSON.dict(me, "User")

        let isPremium = (LibrusJSON.bool(account, "IsPremium") == true)
            || (LibrusJSON.bool(account, "IsPremiumDemo") == true)
        session.isPremium = isPremium

        let groupId = LibrusJSON.int(account, "GroupId")
        let isParent = groupId == 5 || groupId == 6
        let accountName = isParent
            ? TextUtilities.buildFullName(
                first: LibrusJSON.string(account, "FirstName"),
                last: LibrusJSON.string(account, "LastName")
            )
            : nil
        let studentNameLong = TextUtilities.buildFullName(
            first: LibrusJSON.string(user, "FirstName"),
            last: LibrusJSON.string(user, "LastName")
        )

        if var profile = session.profile {
            profile.accountName = (accountName?.isEmpty == true) ? nil : accountName
            if !studentNameLong.isEmpty {
                profile.studentNameLong = studentNameLong
                profile.studentNameShort = TextUtilities.shortName(from: studentNameLong)
                profile.name = studentNameLong
            }
            session.profile = profile
        }
    }

    public static func parseSchoolsJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let school = LibrusJSON.dict(root, "School") else { return }

        let schoolId = LibrusJSON.int(school, "Id")
        let schoolNameLong = LibrusJSON.string(school, "Name") ?? ""
        let schoolNameShort = TextUtilities.firstLetters(schoolNameLong)
        let schoolTown = (LibrusJSON.string(school, "Town") ?? "").lowercased()
        let idStr = schoolId.map(String.init) ?? ""
        session.schoolName = "\(idStr)\(schoolNameShort)_\(schoolTown)"

        if let ranges = LibrusJSON.array(school, "LessonsRange") {
            session.lessonRanges.removeAll()
            for (index, range) in ranges.enumerated() {
                guard let fromStr = LibrusJSON.string(range, "From"),
                      let toStr = LibrusJSON.string(range, "To"),
                      let fromTime = SchoolTime.fromHM(fromStr),
                      let toTime = SchoolTime.fromHM(toStr) else {
                    continue
                }
                session.lessonRanges[index] = LessonRangeRecord(
                    profileId: session.profileId,
                    lessonNumber: index,
                    startTime: fromTime,
                    endTime: toTime
                )
            }
        }
    }

    public static func parseUnitsJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let units = LibrusJSON.array(root, "Units") else { return }
        guard let unit = units.first(where: { LibrusJSON.int64($0, "Id") == session.unitId }) else { return }

        if let behaviourSettings = LibrusJSON.dict(unit, "BehaviourGradesSettings"),
           let startPoints = LibrusJSON.dict(behaviourSettings, "StartPoints") {
            let s1 = LibrusJSON.int(startPoints, "Semester1") ?? 0
            let s2 = LibrusJSON.int(startPoints, "Semester2") ?? s1
            session.startPointsSemester1 = s1
            session.startPointsSemester2 = s2
        }

        if let gradesSettings = LibrusJSON.dict(unit, "GradesSettings") {
            session.enablePointGrades = LibrusJSON.bool(gradesSettings, "PointGradesEnabled") ?? true
            session.enableDescriptiveGrades = LibrusJSON.bool(gradesSettings, "DescriptiveGradesEnabled") ?? true
        }
    }

    public static func parseClassesJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let studentClass = LibrusJSON.dict(root, "Class"),
              let id = LibrusJSON.int64(studentClass, "Id") else {
            return
        }

        let number = LibrusJSON.string(studentClass, "Number") ?? ""
        let symbol = LibrusJSON.string(studentClass, "Symbol") ?? ""
        let name = number + symbol
        let code = "\(session.schoolName ?? ""):\(name)"
        let teacherId = LibrusJSON.nestedID(studentClass, "ClassTutor") ?? -1

        let team = TeamRecord(
            profileId: session.profileId,
            id: id,
            name: name,
            type: TeamRecord.typeClass,
            code: code,
            teacherId: teacherId
        )
        session.teamList[id] = team

        if let unitId = LibrusJSON.nestedID(studentClass, "Unit") {
            session.unitId = unitId
        }

        if var profile = session.profile {
            profile.studentClassName = name
            if let begin = SchoolDate.fromYMD(LibrusJSON.string(studentClass, "BeginSchoolYear")) {
                profile.dateSemester1Start = begin.value
                profile.studentSchoolYearStart = begin.year
            }
            if let sem2 = SchoolDate.fromYMD(LibrusJSON.string(studentClass, "EndFirstSemester")) {
                profile.dateSemester2Start = sem2.value
            }
            if let end = SchoolDate.fromYMD(LibrusJSON.string(studentClass, "EndSchoolYear")) {
                profile.dateYearEnd = end.value
            }
            session.profile = profile
        }
    }

    public static func parseVirtualClassesJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let virtualClasses = LibrusJSON.array(root, "VirtualClasses") else { return }

        for vc in virtualClasses {
            guard let id = LibrusJSON.int64(vc, "Id") else { continue }
            let name = LibrusJSON.string(vc, "Name") ?? ""
            let teacherId = LibrusJSON.nestedID(vc, "Teacher") ?? -1
            let code = "\(session.schoolName ?? ""):\(name)"
            session.teamList[id] = TeamRecord(
                profileId: session.profileId,
                id: id,
                name: name,
                type: TeamRecord.typeVirtual,
                code: code,
                teacherId: teacherId
            )
        }
    }

    public static func parseUsersJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let users = LibrusJSON.array(root, "Users") else { return }

        for user in users {
            guard let id = LibrusJSON.int64(user, "Id") else { continue }
            let firstName = TextUtilities.fixName(LibrusJSON.string(user, "FirstName"))
            let lastName = TextUtilities.fixName(LibrusJSON.string(user, "LastName"))
            var teacher = TeacherRecord(
                profileId: session.profileId,
                id: id,
                name: firstName,
                surname: lastName
            )
            if LibrusJSON.bool(user, "IsSchoolAdministrator") == true {
                teacher.setTeacherType(TeacherRecord.typeSchoolAdmin)
            }
            if LibrusJSON.bool(user, "IsPedagogue") == true {
                teacher.setTeacherType(TeacherRecord.typePedagogue)
            }
            session.teacherList[id] = teacher
        }
    }

    public static func parseSubjectsJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let subjects = LibrusJSON.array(root, "Subjects") else { return }

        for subj in subjects {
            guard let id = LibrusJSON.int64(subj, "Id") else { continue }
            let longName = LibrusJSON.string(subj, "Name") ?? ""
            let shortName = LibrusJSON.string(subj, "Short") ?? ""
            session.subjectList[id] = SubjectRecord(
                profileId: session.profileId,
                id: id,
                longName: longName,
                shortName: shortName
            )
        }
        session.subjectList[1] = SubjectRecord(
            profileId: session.profileId,
            id: 1,
            longName: "Zachowanie",
            shortName: "zach"
        )
    }

    public static func parseClassroomsJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let classrooms = LibrusJSON.array(root, "Classrooms") else { return }

        for room in classrooms {
            guard let id = LibrusJSON.int64(room, "Id") else { continue }
            let rawName = LibrusJSON.string(room, "Name") ?? ""
            let rawSymbol = LibrusJSON.string(room, "Symbol") ?? ""
            let nameLower = rawName.lowercased()
            let symbolLower = rawSymbol.lowercased()

            let nameWords = TextUtilities.fixName(nameLower).split(separator: " ")
            let nameShort = nameWords.compactMap { $0.first.map(String.init) }.joined()
            let symbolParts = TextUtilities.fixName(symbolLower).split(separator: " ").map(String.init)
            let containsAllParts = !symbolParts.isEmpty && symbolParts.allSatisfy { nameLower.contains($0) }

            let friendlyName: String
            if !rawSymbol.isEmpty && nameLower != symbolLower && !nameLower.contains(symbolLower) && !containsAllParts && !nameShort.contains(symbolLower) {
                friendlyName = "\(rawSymbol) \(rawName)".trimmingCharacters(in: .whitespaces)
            } else {
                friendlyName = rawName
            }

            session.classrooms[id] = ClassroomRecord(
                profileId: session.profileId,
                id: id,
                name: friendlyName
            )
        }
    }

    public static func parseLessonsJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let lessons = LibrusJSON.array(root, "Lessons") else { return }

        for lesson in lessons {
            guard let id = LibrusJSON.int64(lesson, "Id"),
                  let teacherId = LibrusJSON.nestedID(lesson, "Teacher"),
                  let subjectId = LibrusJSON.nestedID(lesson, "Subject") else {
                continue
            }
            let teamId = LibrusJSON.nestedID(lesson, "Class")
            session.librusLessons[id] = LibrusLessonRecord(
                profileId: session.profileId,
                lessonId: id,
                teacherId: teacherId,
                subjectId: subjectId,
                teamId: teamId
            )
        }
    }

    @discardableResult
    public static func parseLuckyNumberJSON(
        _ data: Data,
        session: LibrusSessionData,
        referenceToday: SchoolDate = .today()
    ) throws -> Int64 {
        let root = try LibrusJSON.decodeObject(data)
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        var nextSync = nowMs + 2 * LibrusConstants.daySeconds * 1000

        if let ln = LibrusJSON.dict(root, "LuckyNumber") {
            let luckyDate = SchoolDate.fromYMD(LibrusJSON.string(ln, "LuckyNumberDay")) ?? referenceToday
            let number = LibrusJSON.int(ln, "LuckyNumber") ?? -1
            let record = LuckyNumberRecord(
                profileId: session.profileId,
                date: luckyDate,
                number: number
            )
            if luckyDate >= referenceToday {
                nextSync = luckyDate.combine(with: SchoolTime(hour: 15, minute: 0, second: 0))
            } else {
                nextSync = nowMs + 6 * LibrusConstants.hourSeconds * 1000
            }

            session.luckyNumberList.append(record)
            session.metadataList.append(MetadataRecord(
                profileId: session.profileId,
                thingType: .luckyNumber,
                thingId: Int64(record.date),
                seen: true,
                notified: session.profile?.empty ?? false
            ))
        }

        return nextSync
    }
}
