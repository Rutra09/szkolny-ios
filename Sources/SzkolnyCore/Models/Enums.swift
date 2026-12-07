// szkolny-ios/Sources/SzkolnyCore/Models/Enums.swift

import Foundation

public enum LoginType: Int, Codable, CaseIterable, Sendable {
    case librus = 2

    public var displayName: String {
        switch self {
        case .librus: return "Librus Synergia"
        }
    }

    public var registerKey: String {
        switch self {
        case .librus: return "librus"
        }
    }

    public var isUniversity: Bool { false }
}

public enum LoginMode: Int, Codable, CaseIterable, Sendable {
    case librusEmail = 20
    case librusSynergia = 21
    case librusJst = 22

    public var loginType: LoginType { .librus }

    public var displayName: String {
        switch self {
        case .librusEmail: return "Konto Librus (e-mail)"
        case .librusSynergia: return "Login Synergia"
        case .librusJst: return "Kod i PIN (JST)"
        }
    }
}

public enum LoginMethod: Int, Codable, CaseIterable, Hashable, Sendable {
    case librusPortal = 2100
    case librusApi = 2200
    case librusSynergia = 2300
    case librusMessages = 2400

    public var requiredMethod: LoginMethod? {
        switch self {
        case .librusPortal: return nil
        case .librusApi: return nil // portal required only in .librusEmail mode
        case .librusSynergia: return .librusApi
        case .librusMessages: return .librusSynergia
        }
    }

    public func isPossible(mode: LoginMode, fakeLogin: Bool) -> Bool {
        switch self {
        case .librusPortal: return mode == .librusEmail
        case .librusApi: return true
        case .librusSynergia: return !fakeLogin
        case .librusMessages: return !fakeLogin
        }
    }
}

public enum FeatureType: Int, Codable, CaseIterable, Hashable, Sendable {
    case timetable = 1
    case agenda = 2
    case grades = 3
    case homework = 4
    case behaviour = 5
    case attendance = 6
    case messagesInbox = 7
    case messagesSent = 8
    case announcements = 9

    case alwaysNeeded = 100
    case studentInfo = 101
    case schoolInfo = 102
    case classInfo = 103
    case teamInfo = 104
    case luckyNumber = 105
    case teachers = 106
    case subjects = 107
    case classrooms = 108
    case studentNumber = 109

    public var isAlwaysNeeded: Bool {
        rawValue >= 100
    }

    public var displayName: String {
        switch self {
        case .timetable: return "Plan lekcji"
        case .agenda: return "Terminarz"
        case .grades: return "Oceny"
        case .homework: return "Zadania domowe"
        case .behaviour: return "Uwagi"
        case .attendance: return "Frekwencja"
        case .messagesInbox: return "Wiadomości odebrane"
        case .messagesSent: return "Wiadomości wysłane"
        case .announcements: return "Ogłoszenia"
        case .alwaysNeeded: return "Podstawowe dane"
        case .studentInfo: return "Dane ucznia"
        case .schoolInfo: return "Dane szkoły"
        case .classInfo: return "Dane klasy"
        case .teamInfo: return "Grupy"
        case .luckyNumber: return "Szczęśliwy numerek"
        case .teachers: return "Nauczyciele"
        case .subjects: return "Przedmioty"
        case .classrooms: return "Sale lekcyjne"
        case .studentNumber: return "Numer w dzienniku"
        }
    }

    public static var userSelectableFeatures: [FeatureType] {
        [
            .timetable, .agenda, .grades, .homework,
            .behaviour, .attendance, .messagesInbox, .messagesSent, .announcements
        ]
    }

    public static var necessaryFeatures: Set<FeatureType> {
        Set(allCases.filter { $0.isAlwaysNeeded })
    }
}

public enum MetadataType: Int, Codable, CaseIterable, Hashable, Sendable {
    case grade = 1
    case notice = 2
    case attendance = 3
    case event = 4
    case homework = 5
    case lessonChange = 6
    case message = 7
    case luckyNumber = 8
    case announcement = 9
    case teacherAbsence = 10
}

public enum NotificationType: Int, Codable, CaseIterable, Hashable, Sendable {
    case general = 0
    case update = 1
    case error = 2
    case timetableChanged = 3
    case timetableLessonChange = 4
    case grade = 5
    case event = 6
    case message = 8
    case notice = 9
    case homework = 10
    case attendance = 13
    case luckyNumber = 14
    case announcement = 15
    case teacherAbsence = 19

    public var displayTitle: String {
        switch self {
        case .general: return "Ogólne"
        case .update: return "Aktualizacja"
        case .error: return "Błąd"
        case .timetableChanged: return "Zmiana planu"
        case .timetableLessonChange: return "Zastępstwo / odwołanie"
        case .grade: return "Nowa ocena"
        case .event: return "Nowe wydarzenie"
        case .message: return "Nowa wiadomość"
        case .notice: return "Nowa uwaga"
        case .homework: return "Nowe zadanie domowe"
        case .attendance: return "Frekwencja"
        case .luckyNumber: return "Szczęśliwy numerek"
        case .announcement: return "Nowe ogłoszenie"
        case .teacherAbsence: return "Nieobecność nauczyciela"
        }
    }
}

public enum NavTarget: Int, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case home = 1
    case timetable = 11
    case agenda = 12
    case grades = 13
    case homework = 14
    case behaviour = 15
    case attendance = 16
    case messages = 17
    case announcements = 18
    case notifications = 20
    case teachers = 22
    case notes = 23
    case friends = 24
    case settings = 101
    case profileManager = 203
    case gradesCalculator = 501
    case search = 502

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .home: return "Start"
        case .timetable: return "Plan lekcji"
        case .agenda: return "Terminarz"
        case .grades: return "Oceny"
        case .homework: return "Zadania domowe"
        case .behaviour: return "Uwagi"
        case .attendance: return "Frekwencja"
        case .messages: return "Wiadomości"
        case .announcements: return "Ogłoszenia"
        case .notifications: return "Powiadomienia"
        case .teachers: return "Nauczyciele"
        case .notes: return "Notatki"
        case .friends: return "Znajomi"
        case .settings: return "Ustawienia"
        case .profileManager: return "Profile"
        case .gradesCalculator: return "Kalkulator średniej"
        case .search: return "Szukaj"
        }
    }

    public var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .timetable: return "calendar.day.timeline.left"
        case .agenda: return "calendar"
        case .grades: return "graduationcap.fill"
        case .homework: return "book.closed.fill"
        case .behaviour: return "star.bubble.fill"
        case .attendance: return "checkmark.circle.fill"
        case .messages: return "envelope.fill"
        case .announcements: return "megaphone.fill"
        case .notifications: return "bell.fill"
        case .teachers: return "person.2.fill"
        case .notes: return "note.text"
        case .friends: return "person.2.wave.2.fill"
        case .settings: return "gearshape.fill"
        case .profileManager: return "person.crop.circle.badge.checkmark"
        case .gradesCalculator: return "function"
        case .search: return "magnifyingglass"
        }
    }
}

public enum AverageMode: Int, Codable, CaseIterable, Sendable {
    case weighted = 0
    case arithmetic = 1
}

public enum YearAverageMode: Int, Codable, CaseIterable, Sendable {
    case allSemestersAvg = 0       // (sem1 avg + sem2 avg) / 2
    case sem1FinalSem2Avg = 1      // (sem1 final + sem2 avg) / 2
    case sem1AvgSem2Final = 2      // (sem1 avg + sem2 final) / 2
    case sem1FinalSem2Final = 3    // (sem1 final + sem2 final) / 2
    case allGradesCombined = 4     // all grades from both semesters pooled

    public var displayName: String {
        switch self {
        case .allSemestersAvg: return "Średnia ze średnich obu okresów"
        case .sem1FinalSem2Avg: return "Ocena za 1. okres + średnia za 2."
        case .sem1AvgSem2Final: return "Średnia za 1. okres + ocena za 2."
        case .sem1FinalSem2Final: return "Średnia z ocen za 1. i 2. okres"
        case .allGradesCombined: return "Średnia ze wszystkich ocen z roku"
        }
    }
}

public enum GradesOrderMode: Int, Codable, CaseIterable, Sendable {
    case dateDescending = 0
    case subjectAscending = 1
    case dateAscending = 2
    case subjectDescending = 3

    public var displayName: String {
        switch self {
        case .dateDescending: return "Najnowsze przedmioty"
        case .subjectAscending: return "Alfabetycznie A–Z"
        case .dateAscending: return "Najstarsze przedmioty"
        case .subjectDescending: return "Alfabetycznie Z–A"
        }
    }
}

public enum GradeColorMode: Int, Codable, CaseIterable, Sendable {
    case registerDefault = 0
    case gradeValue = 1

    public var displayName: String {
        switch self {
        case .registerDefault: return "Kolory z dziennika"
        case .gradeValue: return "Kolor zależny od wartości"
        }
    }
}

public enum AppColorTheme: String, Codable, CaseIterable, Sendable {
    case blue
    case teal
    case green
    case purple
    case red
    case orange

    public var displayName: String {
        switch self {
        case .blue: return "Niebieski (Szkolny)"
        case .teal: return "Morski"
        case .green: return "Zielony"
        case .purple: return "Fioletowy"
        case .red: return "Czerwony"
        case .orange: return "Pomarańczowy"
        }
    }
}

public enum HomeCardType: Int, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case luckyNumber = 1
    case timetable = 2
    case grades = 3
    case events = 4
    case notes = 5
    case attendance = 6

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .luckyNumber: return "Szczęśliwy numerek"
        case .timetable: return "Plan lekcji"
        case .grades: return "Ostatnie oceny"
        case .events: return "Nadchodzące wydarzenia i zadania"
        case .notes: return "Notatki"
        case .attendance: return "Frekwencja"
        }
    }
}
