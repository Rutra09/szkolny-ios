// szkolny-ios/Sources/SzkolnyCore/Managers/FriendTimetableHelper.swift

import Foundation

public enum FriendLiveStatus: Sendable {
    case inLesson(slot: FriendLessonSlot, remainingSeconds: Int, progress: Double)
    case onBreak(nextSlot: FriendLessonSlot, remainingSeconds: Int)
    case afterLessons
    case noSchedule
}

public struct SharedFreeSlot: Identifiable, Hashable, Sendable {
    public var id: String { "\(startTime.value)-\(endTime.value)" }
    public let startTime: SchoolTime
    public let endTime: SchoolTime
    public let durationMinutes: Int

    public init(startTime: SchoolTime, endTime: SchoolTime) {
        self.startTime = startTime
        self.endTime = endTime
        self.durationMinutes = max(0, (endTime.inSeconds - startTime.inSeconds) / 60)
    }
}

public enum FriendTimetableHelper {
    public static func buildSharePayload(
        profile: ProfileRecord,
        weekLessons: [LessonFull],
        schoolName: String? = nil
    ) -> FriendSharePayload {
        var seenKeys: Set<String> = []
        var slots: [FriendSharePayload.CompactSlot] = []

        let active = weekLessons
            .filter { !$0.lesson.isCancelled && $0.lesson.type != LessonRecord.typeNoLessons }
            .sorted { lhs, rhs in
                let lw = lhs.lesson.displayDate?.weekdayIndex ?? 0
                let rw = rhs.lesson.displayDate?.weekdayIndex ?? 0
                if lw != rw { return lw < rw }
                return (lhs.lesson.displayStartTimeValue ?? 0) < (rhs.lesson.displayStartTimeValue ?? 0)
            }

        for item in active {
            guard let date = item.lesson.displayDate,
                  let start = item.lesson.displayStartTimeValue,
                  let end = item.lesson.displayEndTime?.value,
                  end > start else {
                continue
            }
            let w = date.weekdayIndex
            let subj = item.subjectShortName.isEmpty
                ? (item.subjectName.isEmpty ? "Lekcja" : item.subjectName)
                : item.subjectName
            let dedupKey = "\(w)|\(start)|\(end)|\(subj)"
            guard seenKeys.insert(dedupKey).inserted else { continue }

            slots.append(FriendSharePayload.CompactSlot(
                w: w,
                n: item.lesson.displayLessonNumber,
                s: start,
                e: end,
                j: subj,
                r: item.lesson.displayClassroom,
                t: item.teacherName.isEmpty ? nil : item.teacherName
            ))
        }

        return FriendSharePayload(
            name: profile.studentNameShort.isEmpty ? profile.name : profile.studentNameShort,
            cls: profile.studentClassName,
            sch: schoolName,
            slots: slots
        )
    }

    public static func liveStatus(
        for slots: [FriendLessonSlot],
        weekday: Int = SchoolDate.today().weekdayIndex,
        bellSyncOffsetSeconds: Int = 0,
        now: Date = Date()
    ) -> FriendLiveStatus {
        let daySlots = slots
            .filter { $0.weekday == weekday && $0.endTime > $0.startTime }
            .sorted { $0.startTime < $1.startTime }
        guard !daySlots.isEmpty else { return .noSchedule }

        let nowSec = SchoolTime.now(date: now).addingSeconds(bellSyncOffsetSeconds).inSeconds

        for (idx, slot) in daySlots.enumerated() {
            let start = slot.startSchoolTime.inSeconds
            let end = slot.endSchoolTime.inSeconds
            guard end > start else { continue }

            if nowSec >= start && nowSec < end {
                let remaining = end - nowSec
                let progress = Double(nowSec - start) / Double(end - start)
                return .inLesson(slot: slot, remainingSeconds: remaining, progress: progress)
            }
            if nowSec < start {
                let prevEnd = idx > 0 ? daySlots[idx - 1].endSchoolTime.inSeconds : nowSec
                if nowSec >= prevEnd || idx == 0 {
                    return .onBreak(nextSlot: slot, remainingSeconds: start - nowSec)
                }
            }
        }
        return .afterLessons
    }

    /// Computes overlapping free breaks / gaps within the school day between the user's lessons and a friend's slots.
    public static func sharedFreeSlots(
        myLessons: [LessonFull],
        friendSlots: [FriendLessonSlot],
        weekday: Int,
        minimumMinutes: Int = 10
    ) -> [SharedFreeSlot] {
        let myIntervals: [(start: Int, end: Int)] = myLessons
            .filter { !$0.lesson.isCancelled }
            .compactMap { item in
                guard let s = item.lesson.displayStartTime?.inSeconds,
                      let e = item.lesson.displayEndTime?.inSeconds,
                      e > s else { return nil }
                return (s, e)
            }
            .sorted { $0.start < $1.start }

        let friendIntervals: [(start: Int, end: Int)] = friendSlots
            .filter { $0.weekday == weekday }
            .compactMap { slot in
                let s = slot.startSchoolTime.inSeconds
                let e = slot.endSchoolTime.inSeconds
                return e > s ? (s, e) : nil
            }
            .sorted { $0.start < $1.start }

        guard let myFirst = myIntervals.first?.start,
              let myLast = myIntervals.last?.end,
              let frFirst = friendIntervals.first?.start,
              let frLast = friendIntervals.last?.end else {
            return []
        }

        let windowStart = max(myFirst, frFirst)
        let windowEnd = min(myLast, frLast)
        guard windowEnd > windowStart else { return [] }

        let myFree = invertIntervals(myIntervals, withinStart: windowStart, end: windowEnd)
        let friendFree = invertIntervals(friendIntervals, withinStart: windowStart, end: windowEnd)

        var overlaps: [SharedFreeSlot] = []
        let minSec = minimumMinutes * 60
        for a in myFree {
            for b in friendFree {
                let overlapStart = max(a.start, b.start)
                let overlapEnd = min(a.end, b.end)
                if overlapEnd - overlapStart >= minSec {
                    overlaps.append(SharedFreeSlot(
                        startTime: SchoolTime.fromSeconds(overlapStart),
                        endTime: SchoolTime.fromSeconds(overlapEnd)
                    ))
                }
            }
        }
        return overlaps
    }

    private static func invertIntervals(
        _ busy: [(start: Int, end: Int)],
        withinStart windowStart: Int,
        end windowEnd: Int
    ) -> [(start: Int, end: Int)] {
        var result: [(start: Int, end: Int)] = []
        var cursor = windowStart
        for interval in busy {
            if interval.end <= cursor { continue }
            if interval.start >= windowEnd { break }
            if interval.start > cursor {
                result.append((cursor, min(interval.start, windowEnd)))
            }
            cursor = max(cursor, min(interval.end, windowEnd))
        }
        if cursor < windowEnd {
            result.append((cursor, windowEnd))
        }
        return result
    }
}
