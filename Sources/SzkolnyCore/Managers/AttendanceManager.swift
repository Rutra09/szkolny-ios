// szkolny-ios/Sources/SzkolnyCore/Managers/AttendanceManager.swift

import Foundation

public struct AttendanceManager: Sendable {
    public init() {}

    public func typeShort(for baseType: Int) -> String {
        switch baseType {
        case AttendanceRecord.typePresent: return "ob"
        case AttendanceRecord.typePresentCustom: return "ob+"
        case AttendanceRecord.typeAbsent: return "nb"
        case AttendanceRecord.typeAbsentExcused: return "u"
        case AttendanceRecord.typeReleased: return "zw"
        case AttendanceRecord.typeBelated: return "sp"
        case AttendanceRecord.typeBelatedExcused: return "su"
        case AttendanceRecord.typeDayFree: return "w"
        default: return "?"
        }
    }

    public func colorHex(for baseType: Int) -> Int {
        switch baseType {
        case AttendanceRecord.typePresent: return 0xFF009688
        case AttendanceRecord.typePresentCustom: return 0xFF64B5F6
        case AttendanceRecord.typeAbsent: return 0xFFFF3D00
        case AttendanceRecord.typeAbsentExcused: return 0xFF76FF03
        case AttendanceRecord.typeReleased: return 0xFF9E9E9E
        case AttendanceRecord.typeBelated: return 0xFFFFC107
        case AttendanceRecord.typeBelatedExcused: return 0xFFFFC107
        case AttendanceRecord.typeDayFree: return 0xFF43A047
        default: return 0xFF64B5F6
        }
    }

    public func displayColorHex(for record: AttendanceRecord, useRegisterColors: Bool) -> Int {
        if useRegisterColors, let custom = record.typeColor {
            return custom
        }
        if (record.baseType == AttendanceRecord.typePresentCustom || !record.isCounted), let custom = record.typeColor {
            return custom
        }
        return colorHex(for: record.baseType)
    }

    public func overallStats(records: [AttendanceFull], semester: Int? = nil) -> (percentage: Double, totalCounted: Int, buckets: [AttendanceStatBucket]) {
        let filtered = records.filter { item in
            let matchesSemester = semester == nil || item.attendance.semester == semester
            return matchesSemester && item.attendance.isCounted
        }

        let countedTypes: [(type: Int, title: String, short: String, color: Int)] = [
            (AttendanceRecord.typePresent, "Obecność", "ob", 0xFF009688),
            (AttendanceRecord.typeBelated, "Spóźnienie", "sp", 0xFFFFC107),
            (AttendanceRecord.typeBelatedExcused, "Spóźnienie uspr.", "su", 0xFFFFD54F),
            (AttendanceRecord.typeAbsentExcused, "Nieobecność uspr.", "u", 0xFF8BC34A),
            (AttendanceRecord.typeAbsent, "Nieobecność nieuspr.", "nb", 0xFFFF3D00),
            (AttendanceRecord.typeReleased, "Zwolnienie", "zw", 0xFF9E9E9E)
        ]

        var counts: [Int: Int] = [:]
        var presentUnits = 0
        var totalForPct = 0

        for item in filtered {
            let bt = item.attendance.baseType
            let bucketKey = bt == AttendanceRecord.typePresentCustom ? AttendanceRecord.typePresent : bt
            counts[bucketKey, default: 0] += 1

            switch bt {
            case AttendanceRecord.typePresent, AttendanceRecord.typePresentCustom, AttendanceRecord.typeBelated, AttendanceRecord.typeBelatedExcused:
                presentUnits += 1
                totalForPct += 1
            case AttendanceRecord.typeAbsent, AttendanceRecord.typeAbsentExcused:
                totalForPct += 1
            default:
                break
            }
        }

        let totalRecords = filtered.count
        let pct = totalForPct > 0 ? (Double(presentUnits) / Double(totalForPct)) * 100.0 : 100.0

        let buckets: [AttendanceStatBucket] = countedTypes.compactMap { entry in
            let count = counts[entry.type] ?? 0
            guard count > 0 else { return nil }
            let bucketPct = totalRecords > 0 ? (Double(count) / Double(totalRecords)) * 100.0 : 0
            return AttendanceStatBucket(
                baseType: entry.type,
                title: entry.title,
                shortLabel: entry.short,
                colorHex: entry.color,
                count: count,
                percentage: bucketPct
            )
        }

        return (pct, totalForPct, buckets)
    }

    public func subjectSummaries(records: [AttendanceFull], semester: Int? = nil) -> [SubjectAttendanceSummary] {
        let filtered = records.filter { item in
            let matchesSemester = semester == nil || item.attendance.semester == semester
            return matchesSemester && item.attendance.isCounted
        }
        let grouped = Dictionary(grouping: filtered, by: { $0.attendance.subjectId })

        return grouped.map { subjectId, items in
            let name = items.first?.subjectName ?? "Przedmiot"
            var present = 0
            var absent = 0
            var belated = 0
            var excused = 0
            var released = 0

            for item in items {
                switch item.attendance.baseType {
                case AttendanceRecord.typePresent, AttendanceRecord.typePresentCustom:
                    present += 1
                case AttendanceRecord.typeBelated, AttendanceRecord.typeBelatedExcused:
                    belated += 1
                case AttendanceRecord.typeAbsent:
                    absent += 1
                case AttendanceRecord.typeAbsentExcused:
                    excused += 1
                case AttendanceRecord.typeReleased:
                    released += 1
                default:
                    break
                }
            }

            let denom = present + belated + absent + excused
            let pct = denom > 0 ? (Double(present + belated) / Double(denom)) * 100.0 : 100.0
            return SubjectAttendanceSummary(
                subjectId: subjectId,
                subjectName: name,
                presentCount: present,
                absentCount: absent,
                belatedCount: belated,
                excusedCount: excused,
                releasedCount: released,
                totalCounted: denom,
                percentage: pct
            )
        }
        .sorted { $0.subjectName.localizedCaseInsensitiveCompare($1.subjectName) == .orderedAscending }
    }
}
