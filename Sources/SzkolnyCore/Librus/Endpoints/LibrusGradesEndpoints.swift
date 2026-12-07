// szkolny-ios/Sources/SzkolnyCore/Librus/Endpoints/LibrusGradesEndpoints.swift

import Foundation

public enum LibrusGradesEndpoints {
    private static let behaviourTypeMap: [Int: (short: String, full: String)] = [
        1: ("wz", "wzorowe"),
        2: ("bdb", "bardzo dobre"),
        3: ("db", "dobre"),
        4: ("popr", "poprawne"),
        5: ("ndp", "nieodpowiednie"),
        6: ("ng", "naganne")
    ]

    public static func fetch(
        endpointId: LibrusEndpointID,
        session: LibrusSessionData,
        client: LibrusApiClient
    ) async throws {
        let token = session.apiAccessToken
        switch endpointId {
        case .apiNormalGradeCategories:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiGradeCategories", endpoint: "Grades/Categories", accessToken: token)
            try parseNormalGradeCategoriesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiNormalGradeCategories, syncInSeconds: EndpointTimerRecord.syncAlways)

        case .apiPointGradeCategories:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiPointGradeCategories", endpoint: "PointGrades/Categories", accessToken: token)
            try parsePointGradeCategoriesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiPointGradeCategories, syncInSeconds: LibrusConstants.daySeconds)

        case .apiDescriptiveGradeCategories:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiDescriptiveGradeCategories", endpoint: "DescriptiveTextGrades/Skills", accessToken: token)
            try parseDescriptiveGradeCategoriesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiDescriptiveGradeCategories, syncInSeconds: LibrusConstants.daySeconds)

        case .apiTextGradeCategories:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiTextGradeCategories", endpoint: "TextGrades/Categories", accessToken: token)
            try parseTextGradeCategoriesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiTextGradeCategories, syncInSeconds: LibrusConstants.daySeconds)

        case .apiBehaviourGradeCategories:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiBehaviourGradeCategories", endpoint: "BehaviourGrades/Points/Categories", accessToken: token)
            try parseBehaviourGradeCategoriesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiBehaviourGradeCategories, syncInSeconds: LibrusConstants.weekSeconds)

        case .apiNormalGradeComments:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiGradeComments", endpoint: "Grades/Comments", accessToken: token)
            try parseNormalGradeCommentsJSON(data, session: session)
            session.setSyncNext(endpointId: .apiNormalGradeComments, syncInSeconds: EndpointTimerRecord.syncAlways)

        case .apiBehaviourGradeComments:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiBehaviourGradeComments", endpoint: "BehaviourGrades/Points/Comments", accessToken: token)
            try parseBehaviourGradeCommentsJSON(data, session: session)
            session.setSyncNext(endpointId: .apiBehaviourGradeComments, syncInSeconds: EndpointTimerRecord.syncAlways)

        case .apiNormalGrades:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiGrades", endpoint: "Grades", accessToken: token)
            try parseGradesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiNormalGrades, syncInSeconds: EndpointTimerRecord.syncAlways)

        case .apiPointGrades:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiPointGrades", endpoint: "PointGrades", accessToken: token)
            try parsePointGradesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiPointGrades, syncInSeconds: EndpointTimerRecord.syncAlways)

        case .apiDescriptiveGrades:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiDescriptiveGrades", endpoint: "BaseTextGrades", accessToken: token)
            try parseDescriptiveGradesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiDescriptiveGrades, syncInSeconds: EndpointTimerRecord.syncAlways)

        case .apiTextGrades:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiTextGrades", endpoint: "DescriptiveGrades", accessToken: token)
            try parseTextGradesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiTextGrades, syncInSeconds: EndpointTimerRecord.syncAlways)

        case .apiBehaviourGrades:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiBehaviourGrades", endpoint: "BehaviourGrades/Points", accessToken: token)
            try parseBehaviourGradesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiBehaviourGrades, syncInSeconds: EndpointTimerRecord.syncAlways)

        default:
            break
        }
    }

    // MARK: - Categories & Comments Parsers

    public static func parseNormalGradeCategoriesJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let categories = LibrusJSON.array(root, "Categories") else { return }

        for cat in categories {
            guard let id = LibrusJSON.int64(cat, "Id") else { continue }
            let name = TextUtilities.fixName(LibrusJSON.string(cat, "Name"))
            let countToAvg = LibrusJSON.bool(cat, "CountToTheAverage") ?? false
            let weight: Float = countToAvg ? (LibrusJSON.float(cat, "Weight") ?? 0) : 0
            let color = LibrusConstants.colorHex(for: LibrusJSON.nestedInt(cat, "Color"))
            session.setGradeCategory(GradeCategoryRecord(
                profileId: session.profileId,
                categoryId: id,
                type: GradeCategoryRecord.typeNormal,
                weight: weight,
                color: color,
                text: name
            ))
        }
    }

    public static func parsePointGradeCategoriesJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let categories = LibrusJSON.array(root, "Categories") else { return }

        for cat in categories {
            guard let id = LibrusJSON.int64(cat, "Id") else { continue }
            let name = LibrusJSON.string(cat, "Name") ?? ""
            let color = LibrusConstants.colorHex(for: LibrusJSON.nestedInt(cat, "Color"))
            let countToAvg = LibrusJSON.bool(cat, "CountToTheAverage") ?? true
            let weight: Float = countToAvg ? (LibrusJSON.float(cat, "Weight") ?? 0) : 0
            let valueFrom = LibrusJSON.float(cat, "ValueFrom") ?? 0
            let valueTo = LibrusJSON.float(cat, "ValueTo") ?? 0
            session.setGradeCategory(GradeCategoryRecord(
                profileId: session.profileId,
                categoryId: id,
                type: GradeCategoryRecord.typePoint,
                weight: weight,
                color: color,
                text: name,
                valueFrom: valueFrom,
                valueTo: valueTo
            ))
        }
    }

    public static func parseDescriptiveGradeCategoriesJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let skills = LibrusJSON.array(root, "Skills") else { return }

        for skill in skills {
            guard let id = LibrusJSON.int64(skill, "Id") else { continue }
            let name = LibrusJSON.string(skill, "Name") ?? ""
            let color = LibrusConstants.colorHex(for: LibrusJSON.nestedInt(skill, "Color"))
            session.setGradeCategory(GradeCategoryRecord(
                profileId: session.profileId,
                categoryId: id,
                type: GradeCategoryRecord.typeDescriptive,
                weight: -1,
                color: color,
                text: name
            ))
        }
    }

    public static func parseTextGradeCategoriesJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let categories = LibrusJSON.array(root, "Categories") else { return }

        for cat in categories {
            guard let id = LibrusJSON.int64(cat, "Id") else { continue }
            let name = LibrusJSON.string(cat, "Name") ?? ""
            let color = LibrusConstants.colorHex(for: LibrusJSON.nestedInt(cat, "Color"))
            session.setGradeCategory(GradeCategoryRecord(
                profileId: session.profileId,
                categoryId: id,
                type: GradeCategoryRecord.typeText,
                weight: -1,
                color: color,
                text: name
            ))
        }
    }

    public static func parseBehaviourGradeCategoriesJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let categories = LibrusJSON.array(root, "Categories") else { return }

        for cat in categories {
            guard let id = LibrusJSON.int64(cat, "Id") else { continue }
            let name = LibrusJSON.string(cat, "Name") ?? ""
            let valueFrom = LibrusJSON.float(cat, "ValueFrom") ?? 0
            let valueTo = LibrusJSON.float(cat, "ValueTo") ?? 0
            session.setGradeCategory(GradeCategoryRecord(
                profileId: session.profileId,
                categoryId: id,
                type: GradeCategoryRecord.typeBehaviour,
                weight: -1,
                color: 0xFF2196F3,
                text: name,
                valueFrom: valueFrom,
                valueTo: valueTo
            ))
        }
    }

    public static func parseNormalGradeCommentsJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let comments = LibrusJSON.array(root, "Comments") else { return }

        for comment in comments {
            guard let id = LibrusJSON.int64(comment, "Id"),
                  let text = LibrusJSON.string(comment, "Text") else { continue }
            session.setGradeCategory(GradeCategoryRecord(
                profileId: session.profileId,
                categoryId: id,
                type: GradeCategoryRecord.typeNormalComment,
                weight: -1,
                color: -1,
                text: TextUtilities.fixName(text)
            ))
        }
    }

    public static func parseBehaviourGradeCommentsJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let comments = LibrusJSON.array(root, "Comments") else { return }

        for comment in comments {
            guard let id = LibrusJSON.int64(comment, "Id"),
                  let text = LibrusJSON.string(comment, "Text") else { continue }
            session.setGradeCategory(GradeCategoryRecord(
                profileId: session.profileId,
                categoryId: id,
                type: GradeCategoryRecord.typeBehaviourComment,
                weight: -1,
                color: -1,
                text: TextUtilities.fixName(text)
            ))
        }
    }

    // MARK: - Grades Parsers

    @discardableResult
    public static func parseGradesJSON(
        _ data: Data,
        session: LibrusSessionData,
        gradesManager: GradesManager = GradesManager()
    ) throws -> [GradeRecord] {
        let root = try LibrusJSON.decodeObject(data)
        guard let grades = LibrusJSON.array(root, "Grades") else { return [] }

        let currentSemester = session.profile?.currentSemester ?? 1
        let isProfileEmpty = session.profile?.empty ?? false
        var parsed: [GradeRecord] = []

        for grade in grades {
            guard let id = LibrusJSON.int64(grade, "Id"),
                  let semester = LibrusJSON.int(grade, "Semester") else {
                continue
            }
            let categoryId = LibrusJSON.nestedID(grade, "Category") ?? -1
            let name = LibrusJSON.string(grade, "Grade") ?? ""
            let teacherId = LibrusJSON.nestedID(grade, "AddedBy") ?? -1
            let subjectId = LibrusJSON.nestedID(grade, "Subject") ?? -1
            let addedDate = SchoolDate.parseISOTimestampMillis(LibrusJSON.string(grade, "AddDate"))

            let category = session.gradeCategory(id: categoryId, type: GradeCategoryRecord.typeNormal)
            let value = gradesManager.getGradeValue(forName: name)
            let lowerName = name.lowercased()
            let weight: Float
            if name == "-" || name == "+" || lowerName == "np" || lowerName == "bz" {
                weight = 0
            } else {
                weight = category?.weight ?? 0
            }

            var description = ""
            if let comments = LibrusJSON.array(grade, "Comments"),
               let first = comments.first,
               let commentId = LibrusJSON.int64(first, "Id") {
                description = session.gradeCategory(id: commentId, type: GradeCategoryRecord.typeNormalComment)?.text ?? ""
            }

            let gradeType: Int
            if LibrusJSON.bool(grade, "IsConstituent") == true {
                gradeType = GradeRecord.typeNormal
            } else if LibrusJSON.bool(grade, "IsSemester") == true {
                gradeType = (semester == 1) ? GradeRecord.typeSemester1Final : GradeRecord.typeSemester2Final
            } else if LibrusJSON.bool(grade, "IsSemesterProposition") == true {
                gradeType = (semester == 1) ? GradeRecord.typeSemester1Proposed : GradeRecord.typeSemester2Proposed
            } else if LibrusJSON.bool(grade, "IsFinal") == true {
                gradeType = GradeRecord.typeYearFinal
            } else if LibrusJSON.bool(grade, "IsFinalProposition") == true {
                gradeType = GradeRecord.typeYearProposed
            } else {
                gradeType = GradeRecord.typeNormal
            }

            var isImprovement = false
            if let improvement = LibrusJSON.dict(grade, "Improvement"),
               let historicalId = LibrusJSON.int64(improvement, "Id") {
                if let idx = session.gradeList.firstIndex(where: { $0.id == historicalId }) {
                    session.gradeList[idx].parentId = id
                    if session.gradeList[idx].name == "nb" {
                        session.gradeList[idx].weight = 0
                    }
                }
                if let idx = parsed.firstIndex(where: { $0.id == historicalId }) {
                    parsed[idx].parentId = id
                    if parsed[idx].name == "nb" {
                        parsed[idx].weight = 0
                    }
                }
                isImprovement = true
            }

            let record = GradeRecord(
                profileId: session.profileId,
                id: id,
                name: name,
                type: gradeType,
                value: value,
                weight: weight,
                color: category?.color ?? -1,
                category: category?.text ?? "",
                description: description,
                comment: nil,
                semester: semester,
                teacherId: teacherId,
                subjectId: subjectId,
                addedDate: addedDate,
                isImprovement: isImprovement
            )

            parsed.append(record)
            session.gradeList.append(record)
            session.metadataList.append(MetadataRecord(
                profileId: session.profileId,
                thingType: .grade,
                thingId: id,
                seen: isProfileEmpty,
                notified: isProfileEmpty
            ))
        }

        let typesToClean = [
            GradeRecord.typeNormal,
            GradeRecord.typeSemester1Final,
            GradeRecord.typeSemester2Final,
            GradeRecord.typeSemester1Proposed,
            GradeRecord.typeSemester2Proposed,
            GradeRecord.typeYearFinal,
            GradeRecord.typeYearProposed
        ]
        for t in typesToClean {
            session.toRemove.append(.grades(semester: currentSemester, type: t))
        }

        return parsed
    }

    @discardableResult
    public static func parsePointGradesJSON(_ data: Data, session: LibrusSessionData) throws -> [GradeRecord] {
        let root = try LibrusJSON.decodeObject(data)
        guard let grades = LibrusJSON.array(root, "Grades") else { return [] }

        let currentSemester = session.profile?.currentSemester ?? 1
        let isProfileEmpty = session.profile?.empty ?? false
        var parsed: [GradeRecord] = []

        for grade in grades {
            guard let id = LibrusJSON.int64(grade, "Id"),
                  let teacherId = LibrusJSON.nestedID(grade, "AddedBy"),
                  let semester = LibrusJSON.int(grade, "Semester"),
                  let subjectId = LibrusJSON.nestedID(grade, "Subject"),
                  let name = LibrusJSON.string(grade, "Grade"),
                  let categoryId = LibrusJSON.nestedID(grade, "Category"),
                  let addDateStr = LibrusJSON.string(grade, "AddDate") else {
                continue
            }
            let value = LibrusJSON.float(grade, "GradeValue") ?? 0
            let category = session.gradeCategory(id: categoryId, type: GradeCategoryRecord.typePoint)
            let addedDate = SchoolDate.parseISOTimestampMillis(addDateStr)

            let record = GradeRecord(
                profileId: session.profileId,
                id: id,
                name: name,
                type: GradeRecord.typePointAvg,
                value: value,
                weight: category?.weight ?? 0,
                color: category?.color ?? -1,
                category: category?.text ?? "",
                description: nil,
                comment: nil,
                semester: semester,
                teacherId: teacherId,
                subjectId: subjectId,
                addedDate: addedDate,
                valueMax: category?.valueTo ?? 0
            )
            parsed.append(record)
            session.gradeList.append(record)
            session.metadataList.append(MetadataRecord(
                profileId: session.profileId,
                thingType: .grade,
                thingId: id,
                seen: isProfileEmpty,
                notified: isProfileEmpty
            ))
        }

        session.toRemove.append(.grades(semester: currentSemester, type: GradeRecord.typePointAvg))
        return parsed
    }

    @discardableResult
    public static func parseDescriptiveGradesJSON(_ data: Data, session: LibrusSessionData) throws -> [GradeRecord] {
        let root = try LibrusJSON.decodeObject(data)
        guard let grades = LibrusJSON.array(root, "Grades") else { return [] }

        let currentSemester = session.profile?.currentSemester ?? 1
        let isProfileEmpty = session.profile?.empty ?? false
        var parsed: [GradeRecord] = []

        for grade in grades {
            guard let id = LibrusJSON.int64(grade, "Id"),
                  let teacherId = LibrusJSON.nestedID(grade, "AddedBy"),
                  let semester = LibrusJSON.int(grade, "Semester"),
                  let subjectId = LibrusJSON.nestedID(grade, "Subject"),
                  let addDateStr = LibrusJSON.string(grade, "AddDate") else {
                continue
            }
            let skillId = LibrusJSON.nestedID(grade, "Skill")
            let catId = LibrusJSON.nestedID(grade, "Category")
            guard let categoryId = skillId ?? catId else { continue }

            let type = (catId == nil) ? GradeRecord.typeDescriptiveText : GradeRecord.typeText
            let category = session.gradeCategory(
                id: categoryId,
                type: type == GradeRecord.typeDescriptiveText ? GradeCategoryRecord.typeDescriptive : GradeCategoryRecord.typeNormal
            )

            let record = GradeRecord(
                profileId: session.profileId,
                id: id,
                name: " ",
                type: type,
                value: 0,
                weight: 0,
                color: category?.color ?? -1,
                category: category?.text,
                description: LibrusJSON.string(grade, "Grade"),
                comment: nil,
                semester: semester,
                teacherId: teacherId,
                subjectId: subjectId,
                addedDate: SchoolDate.parseISOTimestampMillis(addDateStr)
            )
            parsed.append(record)
            session.gradeList.append(record)
            session.metadataList.append(MetadataRecord(
                profileId: session.profileId,
                thingType: .grade,
                thingId: id,
                seen: isProfileEmpty,
                notified: isProfileEmpty
            ))
        }

        session.toRemove.append(.grades(semester: currentSemester, type: GradeRecord.typeDescriptiveText))
        session.toRemove.append(.grades(semester: currentSemester, type: GradeRecord.typeText))
        return parsed
    }

    @discardableResult
    public static func parseTextGradesJSON(_ data: Data, session: LibrusSessionData) throws -> [GradeRecord] {
        let root = try LibrusJSON.decodeObject(data)
        guard let grades = LibrusJSON.array(root, "Grades") else { return [] }

        let currentSemester = session.profile?.currentSemester ?? 1
        let isProfileEmpty = session.profile?.empty ?? false
        var parsed: [GradeRecord] = []

        for grade in grades {
            guard let id = LibrusJSON.int64(grade, "Id"),
                  let teacherId = LibrusJSON.nestedID(grade, "AddedBy"),
                  let semester = LibrusJSON.int(grade, "Semester"),
                  let subjectId = LibrusJSON.nestedID(grade, "Subject"),
                  let categoryId = LibrusJSON.nestedID(grade, "Skill"),
                  let addDateStr = LibrusJSON.string(grade, "AddDate") else {
                continue
            }
            let map = LibrusJSON.string(grade, "Map")
            let realValue = LibrusJSON.string(grade, "RealGradeValue")
            guard let name = map ?? realValue else { continue }
            let description = (map != nil && map != realValue) ? (realValue ?? "") : ""
            let category = session.gradeCategory(id: categoryId, type: GradeCategoryRecord.typeDescriptive)

            let record = GradeRecord(
                profileId: session.profileId,
                id: id,
                name: name,
                type: GradeRecord.typeDescriptive,
                value: 0,
                weight: 0,
                color: category?.color ?? -1,
                category: category?.text ?? "",
                description: description,
                comment: LibrusJSON.string(grade, "Phrase"),
                semester: semester,
                teacherId: teacherId,
                subjectId: subjectId,
                addedDate: SchoolDate.parseISOTimestampMillis(addDateStr)
            )
            parsed.append(record)
            session.gradeList.append(record)
            session.metadataList.append(MetadataRecord(
                profileId: session.profileId,
                thingType: .grade,
                thingId: id,
                seen: isProfileEmpty,
                notified: isProfileEmpty
            ))
        }

        session.toRemove.append(.grades(semester: currentSemester, type: GradeRecord.typeDescriptive))
        return parsed
    }

    @discardableResult
    public static func parseBehaviourGradesJSON(_ data: Data, session: LibrusSessionData) throws -> [GradeRecord] {
        let root = try LibrusJSON.decodeObject(data)
        let currentSemester = session.profile?.currentSemester ?? 1
        let isProfileEmpty = session.profile?.empty ?? false
        var parsed: [GradeRecord] = []

        if session.startPointsSemester1 > 0 {
            let sem1Start = GradeRecord(
                profileId: session.profileId,
                id: -101,
                name: formatDecimal(Float(session.startPointsSemester1)),
                type: GradeRecord.typePointSum,
                value: Float(session.startPointsSemester1),
                weight: 0,
                color: 0xFFBDBDBD,
                category: "Punkty początkowe",
                description: "Punkty na start (1. okres)",
                semester: 1,
                teacherId: -1,
                subjectId: 1,
                addedDate: session.profile?.semester1Start.millis ?? 0
            )
            parsed.append(sem1Start)
            session.gradeList.append(sem1Start)
            session.metadataList.append(MetadataRecord(profileId: session.profileId, thingType: .grade, thingId: -101, seen: true, notified: true))
        }

        if session.startPointsSemester2 > 0 {
            let sem2Start = GradeRecord(
                profileId: session.profileId,
                id: -102,
                name: formatDecimal(Float(session.startPointsSemester2)),
                type: GradeRecord.typePointSum,
                value: Float(session.startPointsSemester2),
                weight: -1,
                color: 0xFFBDBDBD,
                category: "Punkty początkowe",
                description: "Punkty na start (2. okres)",
                semester: 2,
                teacherId: -1,
                subjectId: 1,
                addedDate: session.profile?.semester2Start.millis ?? 0
            )
            parsed.append(sem2Start)
            session.gradeList.append(sem2Start)
            session.metadataList.append(MetadataRecord(profileId: session.profileId, thingType: .grade, thingId: -102, seen: true, notified: true))
        }

        if let grades = LibrusJSON.array(root, "Grades") {
            for grade in grades {
                guard let id = LibrusJSON.int64(grade, "Id") else { continue }
                let value = LibrusJSON.float(grade, "Value")
                let shortName = LibrusJSON.string(grade, "ShortName")
                let semester = LibrusJSON.int(grade, "Semester") ?? currentSemester
                let teacherId = LibrusJSON.nestedID(grade, "AddedBy") ?? -1
                let addedDate = SchoolDate.parseISOTimestampMillis(LibrusJSON.string(grade, "AddDate"))
                let text = LibrusJSON.string(grade, "Text")
                let typeTuple = LibrusJSON.nestedInt(grade, "BehaviourGrade").flatMap { behaviourTypeMap[$0] }

                let name: String
                if let typeTuple {
                    name = typeTuple.short
                } else if let value {
                    name = (value > 0 ? "+" : "") + formatDecimal(value)
                } else if let shortName {
                    name = shortName
                } else {
                    continue
                }

                let colorId: Int
                if let value, value > 0 {
                    colorId = 16
                } else if let value, value < 0 {
                    colorId = 26
                } else {
                    colorId = 12
                }
                let color = LibrusConstants.colorHex(for: colorId)

                let categoryId = LibrusJSON.nestedID(grade, "Category") ?? -1
                let category = session.gradeCategory(id: categoryId, type: GradeCategoryRecord.typeBehaviour)
                let comments: [String] = LibrusJSON.array(grade, "Comments")?.compactMap { item in
                    guard let cId = LibrusJSON.int64(item, "Id") else { return nil }
                    return session.gradeCategory(id: cId, type: GradeCategoryRecord.typeBehaviourComment)?.text
                } ?? []
                let descParts = ([typeTuple?.full].compactMap { $0 }) + comments
                let joinedDesc = descParts.joined(separator: " - ")

                let record = GradeRecord(
                    profileId: session.profileId,
                    id: id,
                    name: name,
                    type: GradeRecord.typePointSum,
                    value: value ?? category?.valueFrom ?? 0,
                    weight: -1,
                    color: color,
                    category: category?.text ?? "",
                    description: text ?? joinedDesc,
                    comment: text != nil ? joinedDesc : nil,
                    semester: semester,
                    teacherId: teacherId,
                    subjectId: 1,
                    addedDate: addedDate,
                    valueMax: category?.valueTo ?? 0
                )
                parsed.append(record)
                session.gradeList.append(record)
                session.metadataList.append(MetadataRecord(
                    profileId: session.profileId,
                    thingType: .grade,
                    thingId: id,
                    seen: isProfileEmpty,
                    notified: isProfileEmpty
                ))
            }
        }

        session.toRemove.append(.grades(semester: currentSemester, type: GradeRecord.typePointSum))
        return parsed
    }

    private static func formatDecimal(_ value: Float) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}
