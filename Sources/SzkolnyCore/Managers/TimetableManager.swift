// szkolny-ios/Sources/SzkolnyCore/Managers/TimetableManager.swift

import Foundation

public enum LiveLessonStatus: Sendable {
    case activeLesson(lesson: LessonFull, remainingSeconds: Int, progress: Double)
    case breakBeforeLesson(nextLesson: LessonFull, remainingSeconds: Int)
    case afterLessons
    case noLessonsToday
}

public enum RecommendedDateReason: Equatable, Sendable {
    case today
    case afterTodayLessons
    case weekendOrNoLessonsToday
}

public struct TimetableManager: Sendable {
    public init() {}

    public func lessonsForDay(
        date: SchoolDate,
        lessons: [LessonFull],
        manualEntries: [TimetableManualRecord],
        subjects: [Int64: SubjectRecord],
        teachers: [Int64: TeacherRecord],
        teams: [Int64: TeamRecord]
    ) -> [LessonFull] {
        let dayValue = date.value
        let weekDay = date.weekdayIndex

        var filtered = lessons.filter {
            $0.lesson.type != LessonRecord.typeNoLessons &&
            $0.lesson.displayDateValue == dayValue
        }

        // Apply manual entries (once for date, or weekly for weekday)
        let matchingManual = manualEntries.filter { entry in
            (entry.repeatBy == TimetableManualRecord.repeatOnce && entry.date == dayValue) ||
            (entry.repeatBy == TimetableManualRecord.repeatWeekly && entry.weekDay == weekDay)
        }

        for entry in matchingManual {
            if entry.type == TimetableManualRecord.typeRemoved {
                filtered.removeAll { item in
                    item.lesson.displayStartTimeValue == entry.startTime ||
                    (entry.lessonNumber != nil && item.lesson.displayLessonNumber == entry.lessonNumber)
                }
            } else {
                let subj = entry.subjectId.flatMap { subjects[$0] }
                let teacher = entry.teacherId.flatMap { teachers[$0] }
                let team = entry.teamId.flatMap { teams[$0] }
                let manualId = -1_000_000 - (entry.id ?? Int64(dayValue))
                let rec = LessonRecord(
                    profileId: entry.profileId,
                    id: manualId,
                    type: entry.type,
                    date: dayValue,
                    lessonNumber: entry.lessonNumber,
                    startTime: entry.startTime,
                    endTime: entry.endTime,
                    subjectId: entry.subjectId,
                    teacherId: entry.teacherId,
                    teamId: entry.teamId,
                    classroom: entry.classroom,
                    isExtra: true,
                    ownerId: manualId
                )
                filtered.append(LessonFull(
                    lesson: rec,
                    subjectName: subj?.longName ?? "Własna lekcja",
                    subjectShortName: subj?.shortName ?? "",
                    teacherName: teacher?.fullName ?? "",
                    teamName: team?.name ?? "",
                    seen: true,
                    isManualOverride: true
                ))
            }
        }

        return filtered.sorted { lhs, rhs in
            let lt = lhs.lesson.displayStartTimeValue ?? Int.max
            let rt = rhs.lesson.displayStartTimeValue ?? Int.max
            if lt != rt { return lt < rt }
            let ln = lhs.lesson.displayLessonNumber ?? Int.max
            let rn = rhs.lesson.displayLessonNumber ?? Int.max
            return ln < rn
        }
    }

    public func liveStatus(
        todayLessons: [LessonFull],
        bellSyncOffsetSeconds: Int,
        now: Date = Date()
    ) -> LiveLessonStatus {
        let activeLessons = todayLessons.filter { !$0.lesson.isCancelled }
        guard !activeLessons.isEmpty else { return .noLessonsToday }

        let currentTime = SchoolTime.now(date: now).addingSeconds(bellSyncOffsetSeconds)
        let nowSec = currentTime.inSeconds

        for (idx, item) in activeLessons.enumerated() {
            guard let start = item.lesson.displayStartTime?.inSeconds,
                  let end = item.lesson.displayEndTime?.inSeconds,
                  end > start else { continue }

            if nowSec >= start && nowSec < end {
                let remaining = end - nowSec
                let progress = Double(nowSec - start) / Double(end - start)
                return .activeLesson(lesson: item, remainingSeconds: remaining, progress: progress)
            }
            if nowSec < start {
                let prevEnd = idx > 0 ? (activeLessons[idx - 1].lesson.displayEndTime?.inSeconds ?? nowSec) : nowSec
                if nowSec >= prevEnd || idx == 0 {
                    return .breakBeforeLesson(nextLesson: item, remainingSeconds: start - nowSec)
                }
            }
        }
        return .afterLessons
    }

    public func recommendedDisplayDate(
        today: SchoolDate = .today(),
        lessonsForDate: (SchoolDate) -> [LessonFull],
        bellSyncOffsetSeconds: Int = 0,
        now: Date = Date()
    ) -> (date: SchoolDate, reason: RecommendedDateReason) {
        let todayLessons = lessonsForDate(today)
        let status = liveStatus(
            todayLessons: todayLessons,
            bellSyncOffsetSeconds: bellSyncOffsetSeconds,
            now: now
        )

        let reason: RecommendedDateReason
        switch status {
        case .afterLessons:
            reason = .afterTodayLessons
        case .noLessonsToday where today.weekdayIndex >= 5:
            reason = .weekendOrNoLessonsToday
        default:
            return (today, .today)
        }

        for offset in 1...7 {
            let candidate = today.addingDays(offset)
            if lessonsForDate(candidate).contains(where: { !$0.lesson.isCancelled }) {
                return (candidate, reason)
            }
        }

        // Fallback if future week lessons are not synced yet: tomorrow on Mon-Thu, or next Monday on Fri-Sun
        let fallbackOffset = today.weekdayIndex < 4 ? 1 : (7 - today.weekdayIndex)
        return (today.addingDays(fallbackOffset), reason)
    }

    public static func formatCountdown(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        let h = clamped / 3600
        let m = (clamped % 3600) / 60
        let s = clamped % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
}
