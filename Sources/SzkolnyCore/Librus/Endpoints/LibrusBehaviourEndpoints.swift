// szkolny-ios/Sources/SzkolnyCore/Librus/Endpoints/LibrusBehaviourEndpoints.swift

import Foundation

public enum LibrusBehaviourEndpoints {
    public static func fetch(
        endpointId: LibrusEndpointID,
        session: LibrusSessionData,
        client: LibrusApiClient,
        db: AppDatabase
    ) async throws {
        let token = session.apiAccessToken
        switch endpointId {
        case .apiNoticeTypes:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiNoticeTypes", endpoint: "Notes/Categories", accessToken: token)
            try parseNoticeTypesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiNoticeTypes, syncInSeconds: 4 * LibrusConstants.daySeconds)

        case .apiNotices:
            session.preloadNoticeTypesIfNeeded(from: db)
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiNotices", endpoint: "Notes", accessToken: token)
            try parseNoticesJSON(data, session: session)
            session.setSyncNext(endpointId: .apiNotices, syncInSeconds: EndpointTimerRecord.syncAlways)

        case .apiAnnouncements:
            let (data, _, _) = try await client.apiGet(tag: "LibrusApiAnnouncements", endpoint: "SchoolNotices", accessToken: token)
            try parseAnnouncementsJSON(data, session: session)
            session.setSyncNext(endpointId: .apiAnnouncements, syncInSeconds: EndpointTimerRecord.syncAlways)

        default:
            break
        }
    }

    public static func parseNoticeTypesJSON(_ data: Data, session: LibrusSessionData) throws {
        let root = try LibrusJSON.decodeObject(data)
        guard let categories = LibrusJSON.array(root, "Categories") else { return }

        for item in categories {
            guard let id = LibrusJSON.int64(item, "Id") else { continue }
            let name = LibrusJSON.string(item, "CategoryName") ?? ""
            session.noticeTypes[id] = NoticeTypeRecord(
                profileId: session.profileId,
                id: id,
                name: name
            )
        }
    }

    @discardableResult
    public static func parseNoticesJSON(_ data: Data, session: LibrusSessionData) throws -> [NoticeRecord] {
        let root = try LibrusJSON.decodeObject(data)
        guard let notes = LibrusJSON.array(root, "Notes") else { return [] }

        let isProfileEmpty = session.profile?.empty ?? false
        var parsed: [NoticeRecord] = []

        for item in notes {
            guard let id = LibrusJSON.int64(item, "Id"),
                  let addedDate = SchoolDate.fromYMD(LibrusJSON.string(item, "Date")) else {
                continue
            }
            let text = LibrusJSON.string(item, "Text") ?? ""
            let categoryId = LibrusJSON.nestedID(item, "Category") ?? -1
            let teacherId = LibrusJSON.nestedID(item, "Teacher") ?? -1

            let positiveVal = LibrusJSON.int(item, "Positive")
            let type: Int
            switch positiveVal {
            case 0: type = NoticeRecord.typeNegative
            case 1: type = NoticeRecord.typePositive
            default: type = NoticeRecord.typeNeutral
            }

            let categoryText = session.noticeTypes[categoryId]?.name ?? ""
            let semester = session.profile?.semester(for: addedDate) ?? 1

            let record = NoticeRecord(
                profileId: session.profileId,
                id: id,
                type: type,
                semester: semester,
                text: text,
                category: categoryText,
                points: nil,
                teacherId: teacherId,
                addedDate: addedDate.millis
            )
            parsed.append(record)
            session.noticeList.append(record)
            session.metadataList.append(MetadataRecord(
                profileId: session.profileId,
                thingType: .notice,
                thingId: id,
                seen: isProfileEmpty,
                notified: isProfileEmpty
            ))
        }

        return parsed
    }

    @discardableResult
    public static func parseAnnouncementsJSON(_ data: Data, session: LibrusSessionData) throws -> [AnnouncementRecord] {
        let root = try LibrusJSON.decodeObject(data)
        guard let notices = LibrusJSON.array(root, "SchoolNotices") else { return [] }

        let isProfileEmpty = session.profile?.empty ?? false
        var parsed: [AnnouncementRecord] = []

        for item in notices {
            guard let longId = LibrusJSON.string(item, "Id") else { continue }
            let id = TextUtilities.crc32(longId)
            let subject = LibrusJSON.string(item, "Subject") ?? ""
            let text = LibrusJSON.string(item, "Content") ?? ""
            let startDate = SchoolDate.fromYMD(LibrusJSON.string(item, "StartDate"))
            let endDate = SchoolDate.fromYMD(LibrusJSON.string(item, "EndDate"))
            let teacherId = LibrusJSON.nestedID(item, "AddedBy") ?? -1
            let addedDate = SchoolDate.parseISOTimestampMillis(LibrusJSON.string(item, "CreationDate"))
            let wasRead = LibrusJSON.bool(item, "WasRead") ?? false

            let record = AnnouncementRecord(
                profileId: session.profileId,
                id: id,
                idString: longId,
                subject: subject,
                text: text,
                startDate: startDate,
                endDate: endDate,
                teacherId: teacherId,
                addedDate: addedDate
            )
            parsed.append(record)
            session.announcementList.append(record)
            session.setSeenMetadataList.append(MetadataRecord(
                profileId: session.profileId,
                thingType: .announcement,
                thingId: id,
                seen: wasRead,
                notified: isProfileEmpty || wasRead
            ))
        }

        return parsed
    }

    public static func markAnnouncementAsRead(
        session: LibrusSessionData,
        client: LibrusApiClient,
        announcement: AnnouncementFull
    ) async throws -> AnnouncementFull {
        if let idString = announcement.announcement.idString, !idString.isEmpty {
            _ = try await client.apiGet(
                tag: "LibrusApiAnnouncementMarkAsRead",
                endpoint: "SchoolNotices/MarkAsRead/\(idString)",
                method: .post,
                accessToken: session.apiAccessToken,
                ignoreErrors: [.librusApiInvalidRequestParams, .librusApiNoticeboardProblem]
            )
        }
        var updated = announcement
        updated.seen = true
        session.setSeenMetadataList.append(MetadataRecord(
            profileId: session.profileId,
            thingType: .announcement,
            thingId: updated.id,
            seen: true,
            notified: true
        ))
        return updated
    }
}
