// szkolny-ios/Sources/SzkolnyCore/Managers/EventManager.swift

import Foundation

public enum HomeworkCategory: String, CaseIterable, Identifiable, Sendable {
    case upcoming
    case overdue
    case done

    public var id: String { rawValue }

    public var titlePL: String {
        switch self {
        case .upcoming: return "Do zrobienia"
        case .overdue: return "Zaległe"
        case .done: return "Wykonane"
        }
    }
}

public struct AgendaDayGroup: Identifiable, Hashable, Sendable {
    public var id: Int { date.value }
    public let date: SchoolDate
    public let events: [EventFull]

    public init(date: SchoolDate, events: [EventFull]) {
        self.date = date
        self.events = events
    }
}

public struct HomeworkGroups: Hashable, Sendable {
    public let upcoming: [EventFull]
    public let overdue: [EventFull]
    public let done: [EventFull]

    public init(upcoming: [EventFull], overdue: [EventFull], done: [EventFull]) {
        self.upcoming = upcoming
        self.overdue = overdue
        self.done = done
    }
}

public struct EventManager: Sendable {
    public init() {}

    /// Groups non-homework (or all passed) events by `SchoolDate`, sorted ascending by date then time.
    public func groupEventsByDay(
        _ events: [EventFull],
        from startDate: SchoolDate? = nil,
        to endDate: SchoolDate? = nil,
        includeHomework: Bool = true
    ) -> [AgendaDayGroup] {
        let filtered = events.filter { item in
            if !includeHomework && item.event.isHomework {
                return false
            }
            let d = item.event.schoolDate
            if let startDate, d < startDate { return false }
            if let endDate, d > endDate { return false }
            return true
        }

        let grouped = Dictionary(grouping: filtered, by: { $0.event.date })
        return grouped.keys.sorted().map { dateVal in
            let dayEvents = sortEvents(grouped[dateVal] ?? [])
            return AgendaDayGroup(date: SchoolDate(value: dateVal), events: dayEvents)
        }
    }

    public func eventsForDay(
        _ date: SchoolDate,
        events: [EventFull],
        includeHomework: Bool = true
    ) -> [EventFull] {
        let dayValue = date.value
        let matching = events.filter { item in
            if !includeHomework && item.event.isHomework {
                return false
            }
            return item.event.date == dayValue
        }
        return sortEvents(matching)
    }

    public func upcomingEvents(
        _ events: [EventFull],
        from referenceDate: SchoolDate = .today(),
        limit: Int? = nil,
        includeHomework: Bool = true
    ) -> [EventFull] {
        let filtered = sortEvents(events.filter { item in
            if !includeHomework && item.event.isHomework {
                return false
            }
            return item.event.schoolDate >= referenceDate
        })
        if let limit {
            return Array(filtered.prefix(max(0, limit)))
        }
        return filtered
    }

    public func categorizeHomework(
        _ events: [EventFull],
        referenceDate: SchoolDate = .today()
    ) -> HomeworkGroups {
        let homeworkOnly = events.filter { $0.event.isHomework }
        var upcoming: [EventFull] = []
        var overdue: [EventFull] = []
        var done: [EventFull] = []

        for item in homeworkOnly {
            if item.event.isDone {
                done.append(item)
            } else if item.event.schoolDate < referenceDate {
                overdue.append(item)
            } else {
                upcoming.append(item)
            }
        }

        return HomeworkGroups(
            upcoming: sortEvents(upcoming),
            overdue: sortEvents(overdue, descending: true),
            done: sortEvents(done, descending: true)
        )
    }

    public func homework(
        for category: HomeworkCategory,
        events: [EventFull],
        referenceDate: SchoolDate = .today()
    ) -> [EventFull] {
        let groups = categorizeHomework(events, referenceDate: referenceDate)
        switch category {
        case .upcoming: return groups.upcoming
        case .overdue: return groups.overdue
        case .done: return groups.done
        }
    }

    public func sortEvents(_ events: [EventFull], descending: Bool = false) -> [EventFull] {
        events.sorted { lhs, rhs in
            if lhs.event.date != rhs.event.date {
                return descending ? (lhs.event.date > rhs.event.date) : (lhs.event.date < rhs.event.date)
            }
            let lt = lhs.event.time ?? Int.max
            let rt = rhs.event.time ?? Int.max
            if lt != rt {
                return descending ? (lt > rt) : (lt < rt)
            }
            if lhs.event.addedDate != rhs.event.addedDate {
                return lhs.event.addedDate > rhs.event.addedDate
            }
            return lhs.event.id < rhs.event.id
        }
    }
}
