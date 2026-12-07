// szkolny-ios/Sources/SzkolnyCore/Managers/SettingsStore.swift

import Foundation
import Observation

@Observable
public final class SettingsStore: @unchecked Sendable {
    private let defaults: UserDefaults

    public var activeProfileId: Int {
        didSet { defaults.set(activeProfileId, forKey: "activeProfileId") }
    }

    public var colorTheme: AppColorTheme {
        didSet { defaults.set(colorTheme.rawValue, forKey: "colorTheme") }
    }

    public var useDarkAppearance: Bool? {
        didSet {
            if let useDarkAppearance {
                defaults.set(useDarkAppearance ? 1 : 0, forKey: "appearanceMode")
            } else {
                defaults.set(-1, forKey: "appearanceMode")
            }
        }
    }

    public var gradesOrderMode: GradesOrderMode {
        didSet { defaults.set(gradesOrderMode.rawValue, forKey: "gradesOrderMode") }
    }

    public var yearAverageMode: YearAverageMode {
        didSet { defaults.set(yearAverageMode.rawValue, forKey: "yearAverageMode") }
    }

    public var averageMode: AverageMode {
        didSet { defaults.set(averageMode.rawValue, forKey: "averageMode") }
    }

    public var gradeColorMode: GradeColorMode {
        didSet { defaults.set(gradeColorMode.rawValue, forKey: "gradeColorMode") }
    }

    public var plusValue: Double {
        didSet { defaults.set(plusValue, forKey: "plusValue") }
    }

    public var minusValue: Double {
        didSet { defaults.set(minusValue, forKey: "minusValue") }
    }

    public var hideImprovedGrades: Bool {
        didSet { defaults.set(hideImprovedGrades, forKey: "hideImprovedGrades") }
    }

    public var useRegisterAttendanceColors: Bool {
        didSet { defaults.set(useRegisterAttendanceColors, forKey: "useRegisterAttendanceColors") }
    }

    public var bellSyncOffsetSeconds: Int {
        didSet { defaults.set(bellSyncOffsetSeconds, forKey: "bellSyncOffsetSeconds") }
    }

    public var notificationsEnabled: Bool {
        didSet { defaults.set(notificationsEnabled, forKey: "notificationsEnabled") }
    }

    public var syncIntervalMinutes: Int {
        didSet { defaults.set(syncIntervalMinutes, forKey: "syncIntervalMinutes") }
    }

    public var homeCardsOrder: [HomeCardType] {
        didSet {
            defaults.set(homeCardsOrder.map(\.rawValue), forKey: "homeCardsOrder")
        }
    }

    public var enabledHomeCards: Set<HomeCardType> {
        didSet {
            defaults.set(enabledHomeCards.map(\.rawValue), forKey: "enabledHomeCards")
        }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.activeProfileId = defaults.integer(forKey: "activeProfileId")

        let themeRaw = defaults.string(forKey: "colorTheme") ?? AppColorTheme.blue.rawValue
        self.colorTheme = AppColorTheme(rawValue: themeRaw) ?? .blue

        let appMode = defaults.object(forKey: "appearanceMode") as? Int ?? -1
        self.useDarkAppearance = appMode == -1 ? nil : (appMode == 1)

        let orderMigrationKey = "gradesOrderDefaultMigratedV110"
        let rawOrderMode = defaults.object(forKey: "gradesOrderMode") as? Int
        if !defaults.bool(forKey: orderMigrationKey) {
            if rawOrderMode == nil || rawOrderMode == GradesOrderMode.dateDescending.rawValue {
                self.gradesOrderMode = .subjectAscending
                defaults.set(GradesOrderMode.subjectAscending.rawValue, forKey: "gradesOrderMode")
            } else {
                self.gradesOrderMode = rawOrderMode.flatMap { GradesOrderMode(rawValue: $0) } ?? .subjectAscending
            }
            defaults.set(true, forKey: orderMigrationKey)
        } else {
            self.gradesOrderMode = rawOrderMode.flatMap { GradesOrderMode(rawValue: $0) } ?? .subjectAscending
        }

        self.yearAverageMode = YearAverageMode(rawValue: defaults.integer(forKey: "yearAverageMode")) ?? .allSemestersAvg
        self.averageMode = AverageMode(rawValue: defaults.integer(forKey: "averageMode")) ?? .weighted
        self.gradeColorMode = GradeColorMode(rawValue: defaults.integer(forKey: "gradeColorMode")) ?? .registerDefault

        self.plusValue = defaults.object(forKey: "plusValue") as? Double ?? 0.5
        self.minusValue = defaults.object(forKey: "minusValue") as? Double ?? 0.25
        self.hideImprovedGrades = defaults.bool(forKey: "hideImprovedGrades")
        self.useRegisterAttendanceColors = defaults.object(forKey: "useRegisterAttendanceColors") as? Bool ?? true
        self.bellSyncOffsetSeconds = defaults.integer(forKey: "bellSyncOffsetSeconds")
        self.notificationsEnabled = defaults.object(forKey: "notificationsEnabled") as? Bool ?? true
        self.syncIntervalMinutes = defaults.object(forKey: "syncIntervalMinutes") as? Int ?? 60

        var decodedOrder: [HomeCardType]
        if let rawOrder = defaults.array(forKey: "homeCardsOrder") as? [Int] {
            let decoded = rawOrder.compactMap { HomeCardType(rawValue: $0) }
            decodedOrder = decoded.isEmpty ? HomeCardType.allCases : decoded
        } else {
            decodedOrder = HomeCardType.allCases
        }

        var decodedEnabled: Set<HomeCardType>
        if let rawEnabled = defaults.array(forKey: "enabledHomeCards") as? [Int] {
            decodedEnabled = Set(rawEnabled.compactMap { HomeCardType(rawValue: $0) })
        } else {
            decodedEnabled = Set(HomeCardType.allCases)
        }

        let attendanceMigrationKey = "homeCardsMigratedAttendanceV110"
        if !defaults.bool(forKey: attendanceMigrationKey) {
            if !decodedOrder.contains(.attendance) {
                decodedOrder.insert(.attendance, at: min(2, decodedOrder.count))
                defaults.set(decodedOrder.map(\.rawValue), forKey: "homeCardsOrder")
            }
            if defaults.array(forKey: "enabledHomeCards") != nil && !decodedEnabled.contains(.attendance) {
                decodedEnabled.insert(.attendance)
                defaults.set(decodedEnabled.map(\.rawValue), forKey: "enabledHomeCards")
            }
            defaults.set(true, forKey: attendanceMigrationKey)
        }

        self.homeCardsOrder = decodedOrder
        self.enabledHomeCards = decodedEnabled
    }

    public var gradesConfig: GradesConfig {
        GradesConfig(
            averageMode: averageMode,
            yearAverageMode: yearAverageMode,
            orderBy: gradesOrderMode,
            colorMode: gradeColorMode,
            plusValue: Float(plusValue),
            minusValue: Float(minusValue),
            dontCountEnabled: true,
            hideImproved: hideImprovedGrades,
            averageWithoutWeight: true
        )
    }
}
