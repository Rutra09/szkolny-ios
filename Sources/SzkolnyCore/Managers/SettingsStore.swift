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

        self.gradesOrderMode = GradesOrderMode(rawValue: defaults.integer(forKey: "gradesOrderMode")) ?? .dateDescending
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

        if let rawOrder = defaults.array(forKey: "homeCardsOrder") as? [Int] {
            let decoded = rawOrder.compactMap { HomeCardType(rawValue: $0) }
            self.homeCardsOrder = decoded.isEmpty ? HomeCardType.allCases : decoded
        } else {
            self.homeCardsOrder = HomeCardType.allCases
        }

        if let rawEnabled = defaults.array(forKey: "enabledHomeCards") as? [Int] {
            self.enabledHomeCards = Set(rawEnabled.compactMap { HomeCardType(rawValue: $0) })
        } else {
            self.enabledHomeCards = Set(HomeCardType.allCases)
        }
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
