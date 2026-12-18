// szkolny-ios/Sources/SzkolnyApp/Theme/AppTheme.swift

import SwiftUI
import UIKit
import SzkolnyCore

public extension Color {
    /// Initializes a `Color` from a signed 32-bit ARGB integer (Android format: `0xAARRGGBB`).
    init(argbHex: Int) {
        let unsigned = UInt32(truncatingIfNeeded: argbHex)
        let alphaByte = (unsigned >> 24) & 0xFF
        let redByte = (unsigned >> 16) & 0xFF
        let greenByte = (unsigned >> 8) & 0xFF
        let blueByte = unsigned & 0xFF

        let alpha = (alphaByte == 0 && unsigned != 0) ? 1.0 : Double(alphaByte) / 255.0
        let red = Double(redByte) / 255.0
        let green = Double(greenByte) / 255.0
        let blue = Double(blueByte) / 255.0

        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    /// Initializes a `Color` from a 64-bit ARGB integer (`0xAARRGGBB`).
    init(argbHex64: Int64) {
        self.init(argbHex: Int(truncatingIfNeeded: argbHex64))
    }

    /// Computes relative luminance (WCAG) matching Android `ColorUtils.calculateLuminance`.
    static func luminance(argbHex: Int) -> Double {
        let unsigned = UInt32(truncatingIfNeeded: argbHex)
        let r = Double((unsigned >> 16) & 0xFF) / 255.0
        let g = Double((unsigned >> 8) & 0xFF) / 255.0
        let b = Double(unsigned & 0xFF) / 255.0

        func linearize(_ c: Double) -> Double {
            c <= 0.03928 ? (c / 12.92) : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(r) + 0.7152 * linearize(g) + 0.0722 * linearize(b)
    }

    /// Returns high-contrast foreground color on top of a colored badge (matches Szkolny `GradeView.kt`).
    static func gradeTextColor(onBackgroundHex hex: Int) -> Color {
        if luminance(argbHex: hex) > 0.30 {
            return Color(argbHex: 0xAA000000)
        }
        return Color(argbHex: 0xE6FFFFFF)
    }
}

/// Exact Material 3 color token palette ported from `szkolny-android/res/values/colors_m3.xml`
/// and `res/values-night/colors_m3.xml`.
public struct SzkolnyPalette: Sendable {
    public let primary: Color
    public let onPrimary: Color
    public let primaryContainer: Color
    public let onPrimaryContainer: Color

    public let secondary: Color
    public let onSecondary: Color
    public let secondaryContainer: Color
    public let onSecondaryContainer: Color

    public let tertiary: Color
    public let onTertiary: Color

    public let error: Color
    public let onError: Color
    public let errorContainer: Color
    public let onErrorContainer: Color

    public let background: Color
    public let onBackground: Color
    public let surface: Color
    public let onSurface: Color
    public let surfaceVariant: Color
    public let onSurfaceVariant: Color

    public let outline: Color
    public let outlineVariant: Color

    public let surfaceContainerLowest: Color
    public let surfaceContainerLow: Color
    public let surfaceContainer: Color
    public let surfaceContainerHigh: Color
    public let surfaceContainerHighest: Color

    public let drawerHeaderStart: Color
    public let drawerHeaderEnd: Color

    public static func resolve(theme: AppColorTheme, colorScheme: ColorScheme) -> SzkolnyPalette {
        let isDark = (colorScheme == .dark)
        switch theme {
        case .blue:
            return isDark ? blueDark : blueLight
        case .red:
            return isDark ? redDark : redLight
        case .green:
            return isDark ? greenDark : greenLight
        case .purple:
            return isDark ? purpleDark : purpleLight
        case .teal:
            return isDark ? tealDark : tealLight
        case .orange:
            return isDark ? orangeDark : orangeLight
        }
    }

    // MARK: - BLUE (Szkolny.eu Default, seed #0080D4)

    private static let blueLight = SzkolnyPalette(
        primary: Color(argbHex: 0xFF00538C),
        onPrimary: Color(argbHex: 0xFFFFFFFF),
        primaryContainer: Color(argbHex: 0xFF0078C7),
        onPrimaryContainer: Color(argbHex: 0xFFFFFFFF),
        secondary: Color(argbHex: 0xFF446081),
        onSecondary: Color(argbHex: 0xFFFFFFFF),
        secondaryContainer: Color(argbHex: 0xFFC3DDFF),
        onSecondaryContainer: Color(argbHex: 0xFF274565),
        tertiary: Color(argbHex: 0xFF743190),
        onTertiary: Color(argbHex: 0xFFFFFFFF),
        error: Color(argbHex: 0xFFBA1A1A),
        onError: Color(argbHex: 0xFFFFFFFF),
        errorContainer: Color(argbHex: 0xFFFFDAD6),
        onErrorContainer: Color(argbHex: 0xFF410002),
        background: Color(argbHex: 0xFFF8F9FF),
        onBackground: Color(argbHex: 0xFF181C21),
        surface: Color(argbHex: 0xFFF8F9FF),
        onSurface: Color(argbHex: 0xFF181C21),
        surfaceVariant: Color(argbHex: 0xFFDCE3F0),
        onSurfaceVariant: Color(argbHex: 0xFF404752),
        outline: Color(argbHex: 0xFF707883),
        outlineVariant: Color(argbHex: 0xFFC0C7D3),
        surfaceContainerLowest: Color(argbHex: 0xFFFFFFFF),
        surfaceContainerLow: Color(argbHex: 0xFFF1F3FB),
        surfaceContainer: Color(argbHex: 0xFFEBEEF5),
        surfaceContainerHigh: Color(argbHex: 0xFFE5E8F0),
        surfaceContainerHighest: Color(argbHex: 0xFFE0E2EA),
        drawerHeaderStart: Color(argbHex: 0xFF00538C),
        drawerHeaderEnd: Color(argbHex: 0xFF0078C7)
    )

    private static let blueDark = SzkolnyPalette(
        primary: Color(argbHex: 0xFF9ECAFF),
        onPrimary: Color(argbHex: 0xFF003258),
        primaryContainer: Color(argbHex: 0xFF0076C4),
        onPrimaryContainer: Color(argbHex: 0xFFFFFFFF),
        secondary: Color(argbHex: 0xFFABC9EF),
        onSecondary: Color(argbHex: 0xFF113251),
        secondaryContainer: Color(argbHex: 0xFF234161),
        onSecondaryContainer: Color(argbHex: 0xFFB9D7FD),
        tertiary: Color(argbHex: 0xFFEBB2FF),
        onTertiary: Color(argbHex: 0xFF51066E),
        error: Color(argbHex: 0xFFFFB4AB),
        onError: Color(argbHex: 0xFF690005),
        errorContainer: Color(argbHex: 0xFF93000A),
        onErrorContainer: Color(argbHex: 0xFFFFDAD6),
        background: Color(argbHex: 0xFF101419),
        onBackground: Color(argbHex: 0xFFE0E2EA),
        surface: Color(argbHex: 0xFF101419),
        onSurface: Color(argbHex: 0xFFE0E2EA),
        surfaceVariant: Color(argbHex: 0xFF404752),
        onSurfaceVariant: Color(argbHex: 0xFFC0C7D3),
        outline: Color(argbHex: 0xFF8A919D),
        outlineVariant: Color(argbHex: 0xFF404752),
        surfaceContainerLowest: Color(argbHex: 0xFF0B0E13),
        surfaceContainerLow: Color(argbHex: 0xFF181C21),
        surfaceContainer: Color(argbHex: 0xFF1C2025),
        surfaceContainerHigh: Color(argbHex: 0xFF262A30),
        surfaceContainerHighest: Color(argbHex: 0xFF31353B),
        drawerHeaderStart: Color(argbHex: 0xFF0A2E52),
        drawerHeaderEnd: Color(argbHex: 0xFF005B9A)
    )

    // MARK: - RED (seed #FF0000)

    private static let redLight = SzkolnyPalette(
        primary: Color(argbHex: 0xFFA50100),
        onPrimary: Color(argbHex: 0xFFFFFFFF),
        primaryContainer: Color(argbHex: 0xFFEB0000),
        onPrimaryContainer: Color(argbHex: 0xFFFFFFFF),
        secondary: Color(argbHex: 0xFFB72114),
        onSecondary: Color(argbHex: 0xFFFFFFFF),
        secondaryContainer: Color(argbHex: 0xFFFFDAD4),
        onSecondaryContainer: Color(argbHex: 0xFF410000),
        tertiary: Color(argbHex: 0xFF704800),
        onTertiary: Color(argbHex: 0xFFFFFFFF),
        error: Color(argbHex: 0xFFBA1A1A),
        onError: Color(argbHex: 0xFFFFFFFF),
        errorContainer: Color(argbHex: 0xFFFFDAD6),
        onErrorContainer: Color(argbHex: 0xFF410002),
        background: Color(argbHex: 0xFFFFF8F6),
        onBackground: Color(argbHex: 0xFF2B1613),
        surface: Color(argbHex: 0xFFFFF8F6),
        onSurface: Color(argbHex: 0xFF2B1613),
        surfaceVariant: Color(argbHex: 0xFFFFDAD4),
        onSurfaceVariant: Color(argbHex: 0xFF603E39),
        outline: Color(argbHex: 0xFF956D67),
        outlineVariant: Color(argbHex: 0xFFEBBBB4),
        surfaceContainerLowest: Color(argbHex: 0xFFFFFFFF),
        surfaceContainerLow: Color(argbHex: 0xFFFFF0EE),
        surfaceContainer: Color(argbHex: 0xFFFFE9E6),
        surfaceContainerHigh: Color(argbHex: 0xFFFFE2DD),
        surfaceContainerHighest: Color(argbHex: 0xFFFFDAD4),
        drawerHeaderStart: Color(argbHex: 0xFF8C0000),
        drawerHeaderEnd: Color(argbHex: 0xFFD32F2F)
    )

    private static let redDark = SzkolnyPalette(
        primary: Color(argbHex: 0xFFFFB4A8),
        onPrimary: Color(argbHex: 0xFF690100),
        primaryContainer: Color(argbHex: 0xFFEB0000),
        onPrimaryContainer: Color(argbHex: 0xFFFFFFFF),
        secondary: Color(argbHex: 0xFFFFB4A8),
        onSecondary: Color(argbHex: 0xFF690100),
        secondaryContainer: Color(argbHex: 0xFF860100),
        onSecondaryContainer: Color(argbHex: 0xFFFFC8BF),
        tertiary: Color(argbHex: 0xFFFFB956),
        onTertiary: Color(argbHex: 0xFF462B00),
        error: Color(argbHex: 0xFFFFB4AB),
        onError: Color(argbHex: 0xFF690005),
        errorContainer: Color(argbHex: 0xFF93000A),
        onErrorContainer: Color(argbHex: 0xFFFFDAD6),
        background: Color(argbHex: 0xFF210E0B),
        onBackground: Color(argbHex: 0xFFFFDAD4),
        surface: Color(argbHex: 0xFF210E0B),
        onSurface: Color(argbHex: 0xFFFFDAD4),
        surfaceVariant: Color(argbHex: 0xFF603E39),
        onSurfaceVariant: Color(argbHex: 0xFFEBBBB4),
        outline: Color(argbHex: 0xFFB18780),
        outlineVariant: Color(argbHex: 0xFF603E39),
        surfaceContainerLowest: Color(argbHex: 0xFF1B0907),
        surfaceContainerLow: Color(argbHex: 0xFF2B1613),
        surfaceContainer: Color(argbHex: 0xFF2F1A17),
        surfaceContainerHigh: Color(argbHex: 0xFF3B2420),
        surfaceContainerHighest: Color(argbHex: 0xFF472F2B),
        drawerHeaderStart: Color(argbHex: 0xFF5A0A08),
        drawerHeaderEnd: Color(argbHex: 0xFF9C1612)
    )

    // MARK: - GREEN (seed #63A002)

    private static let greenLight = SzkolnyPalette(
        primary: Color(argbHex: 0xFF3F6900),
        onPrimary: Color(argbHex: 0xFFFFFFFF),
        primaryContainer: Color(argbHex: 0xFF6FAE19),
        onPrimaryContainer: Color(argbHex: 0xFF071200),
        secondary: Color(argbHex: 0xFF4B662A),
        onSecondary: Color(argbHex: 0xFFFFFFFF),
        secondaryContainer: Color(argbHex: 0xFFD0F2A5),
        onSecondaryContainer: Color(argbHex: 0xFF385217),
        tertiary: Color(argbHex: 0xFF006C50),
        onTertiary: Color(argbHex: 0xFFFFFFFF),
        error: Color(argbHex: 0xFFBA1A1A),
        onError: Color(argbHex: 0xFFFFFFFF),
        errorContainer: Color(argbHex: 0xFFFFDAD6),
        onErrorContainer: Color(argbHex: 0xFF410002),
        background: Color(argbHex: 0xFFF7FBEA),
        onBackground: Color(argbHex: 0xFF191D13),
        surface: Color(argbHex: 0xFFF7FBEA),
        onSurface: Color(argbHex: 0xFF191D13),
        surfaceVariant: Color(argbHex: 0xFFDEE6CD),
        onSurfaceVariant: Color(argbHex: 0xFF424937),
        outline: Color(argbHex: 0xFF727A66),
        outlineVariant: Color(argbHex: 0xFFC2CAB2),
        surfaceContainerLowest: Color(argbHex: 0xFFFFFFFF),
        surfaceContainerLow: Color(argbHex: 0xFFF2F5E5),
        surfaceContainer: Color(argbHex: 0xFFECF0DF),
        surfaceContainerHigh: Color(argbHex: 0xFFE6EADA),
        surfaceContainerHighest: Color(argbHex: 0xFFE0E4D4),
        drawerHeaderStart: Color(argbHex: 0xFF2F4F00),
        drawerHeaderEnd: Color(argbHex: 0xFF5A8D11)
    )

    private static let greenDark = SzkolnyPalette(
        primary: Color(argbHex: 0xFF97D945),
        onPrimary: Color(argbHex: 0xFF1F3700),
        primaryContainer: Color(argbHex: 0xFF4F8200),
        onPrimaryContainer: Color(argbHex: 0xFFFFFFFF),
        secondary: Color(argbHex: 0xFFB1D188),
        onSecondary: Color(argbHex: 0xFF1F3700),
        secondaryContainer: Color(argbHex: 0xFF2C460C),
        onSecondaryContainer: Color(argbHex: 0xFFBDDE94),
        tertiary: Color(argbHex: 0xFF5DDCB0),
        onTertiary: Color(argbHex: 0xFF003828),
        error: Color(argbHex: 0xFFFFB4AB),
        onError: Color(argbHex: 0xFF690005),
        errorContainer: Color(argbHex: 0xFF93000A),
        onErrorContainer: Color(argbHex: 0xFFFFDAD6),
        background: Color(argbHex: 0xFF11150B),
        onBackground: Color(argbHex: 0xFFE0E4D4),
        surface: Color(argbHex: 0xFF11150B),
        onSurface: Color(argbHex: 0xFFE0E4D4),
        surfaceVariant: Color(argbHex: 0xFF424937),
        onSurfaceVariant: Color(argbHex: 0xFFC2CAB2),
        outline: Color(argbHex: 0xFF8C947E),
        outlineVariant: Color(argbHex: 0xFF424937),
        surfaceContainerLowest: Color(argbHex: 0xFF0B0F07),
        surfaceContainerLow: Color(argbHex: 0xFF191D13),
        surfaceContainer: Color(argbHex: 0xFF1D2117),
        surfaceContainerHigh: Color(argbHex: 0xFF272B21),
        surfaceContainerHighest: Color(argbHex: 0xFF32362B),
        drawerHeaderStart: Color(argbHex: 0xFF1E3600),
        drawerHeaderEnd: Color(argbHex: 0xFF3F6900)
    )

    // MARK: - PURPLE (seed #A900A9)

    private static let purpleLight = SzkolnyPalette(
        primary: Color(argbHex: 0xFF840084),
        onPrimary: Color(argbHex: 0xFFFFFFFF),
        primaryContainer: Color(argbHex: 0xFFBB22B9),
        onPrimaryContainer: Color(argbHex: 0xFFFFFFFF),
        secondary: Color(argbHex: 0xFF8D4188),
        onSecondary: Color(argbHex: 0xFFFFFFFF),
        secondaryContainer: Color(argbHex: 0xFFFFAEF3),
        onSecondaryContainer: Color(argbHex: 0xFF60175E),
        tertiary: Color(argbHex: 0xFF95003B),
        onTertiary: Color(argbHex: 0xFFFFFFFF),
        error: Color(argbHex: 0xFFBA1A1A),
        onError: Color(argbHex: 0xFFFFFFFF),
        errorContainer: Color(argbHex: 0xFFFFDAD6),
        onErrorContainer: Color(argbHex: 0xFF410002),
        background: Color(argbHex: 0xFFFFF7F9),
        onBackground: Color(argbHex: 0xFF231821),
        surface: Color(argbHex: 0xFFFFF7F9),
        onSurface: Color(argbHex: 0xFF231821),
        surfaceVariant: Color(argbHex: 0xFFF5DBED),
        onSurfaceVariant: Color(argbHex: 0xFF53414F),
        outline: Color(argbHex: 0xFF867181),
        outlineVariant: Color(argbHex: 0xFFD8BFD1),
        surfaceContainerLowest: Color(argbHex: 0xFFFFFFFF),
        surfaceContainerLow: Color(argbHex: 0xFFFFEFF8),
        surfaceContainer: Color(argbHex: 0xFFFCE8F5),
        surfaceContainerHigh: Color(argbHex: 0xFFF6E3EF),
        surfaceContainerHighest: Color(argbHex: 0xFFF1DDE9),
        drawerHeaderStart: Color(argbHex: 0xFF6A006A),
        drawerHeaderEnd: Color(argbHex: 0xFFAA1EAA)
    )

    private static let purpleDark = SzkolnyPalette(
        primary: Color(argbHex: 0xFFFFAAF3),
        onPrimary: Color(argbHex: 0xFF5B005B),
        primaryContainer: Color(argbHex: 0xFF9B009B),
        onPrimaryContainer: Color(argbHex: 0xFFFFF9FA),
        secondary: Color(argbHex: 0xFFFFAAF3),
        onSecondary: Color(argbHex: 0xFF570D56),
        secondaryContainer: Color(argbHex: 0xFF6A2167),
        onSecondaryContainer: Color(argbHex: 0xFFFFC2F4),
        tertiary: Color(argbHex: 0xFFFFB2BE),
        onTertiary: Color(argbHex: 0xFF660026),
        error: Color(argbHex: 0xFFFFB4AB),
        onError: Color(argbHex: 0xFF690005),
        errorContainer: Color(argbHex: 0xFF93000A),
        onErrorContainer: Color(argbHex: 0xFFFFDAD6),
        background: Color(argbHex: 0xFF1A1018),
        onBackground: Color(argbHex: 0xFFF1DDE9),
        surface: Color(argbHex: 0xFF1A1018),
        onSurface: Color(argbHex: 0xFFF1DDE9),
        surfaceVariant: Color(argbHex: 0xFF53414F),
        onSurfaceVariant: Color(argbHex: 0xFFD8BFD1),
        outline: Color(argbHex: 0xFFA18A9B),
        outlineVariant: Color(argbHex: 0xFF53414F),
        surfaceContainerLowest: Color(argbHex: 0xFF150B13),
        surfaceContainerLow: Color(argbHex: 0xFF231821),
        surfaceContainer: Color(argbHex: 0xFF271C25),
        surfaceContainerHigh: Color(argbHex: 0xFF32272F),
        surfaceContainerHighest: Color(argbHex: 0xFF3D313A),
        drawerHeaderStart: Color(argbHex: 0xFF470047),
        drawerHeaderEnd: Color(argbHex: 0xFF840084)
    )

    // MARK: - TEAL (seed #00CCCC)

    private static let tealLight = SzkolnyPalette(
        primary: Color(argbHex: 0xFF006A6A),
        onPrimary: Color(argbHex: 0xFFFFFFFF),
        primaryContainer: Color(argbHex: 0xFF25D6D6),
        onPrimaryContainer: Color(argbHex: 0xFF003939),
        secondary: Color(argbHex: 0xFF336666),
        onSecondary: Color(argbHex: 0xFFFFFFFF),
        secondaryContainer: Color(argbHex: 0xFFBBF0EF),
        onSecondaryContainer: Color(argbHex: 0xFF1C5252),
        tertiary: Color(argbHex: 0xFF754B9E),
        onTertiary: Color(argbHex: 0xFFFFFFFF),
        error: Color(argbHex: 0xFFBA1A1A),
        onError: Color(argbHex: 0xFFFFFFFF),
        errorContainer: Color(argbHex: 0xFFFFDAD6),
        onErrorContainer: Color(argbHex: 0xFF410002),
        background: Color(argbHex: 0xFFF4FBFA),
        onBackground: Color(argbHex: 0xFF161D1D),
        surface: Color(argbHex: 0xFFF4FBFA),
        onSurface: Color(argbHex: 0xFF161D1D),
        surfaceVariant: Color(argbHex: 0xFFD6E6E5),
        onSurfaceVariant: Color(argbHex: 0xFF3B4949),
        outline: Color(argbHex: 0xFF6B7A79),
        outlineVariant: Color(argbHex: 0xFFBAC9C9),
        surfaceContainerLowest: Color(argbHex: 0xFFFFFFFF),
        surfaceContainerLow: Color(argbHex: 0xFFEEF5F4),
        surfaceContainer: Color(argbHex: 0xFFE8EFEE),
        surfaceContainerHigh: Color(argbHex: 0xFFE2EAE9),
        surfaceContainerHighest: Color(argbHex: 0xFFDDE4E3),
        drawerHeaderStart: Color(argbHex: 0xFF004F4F),
        drawerHeaderEnd: Color(argbHex: 0xFF008989)
    )

    private static let tealDark = SzkolnyPalette(
        primary: Color(argbHex: 0xFF50F0EF),
        onPrimary: Color(argbHex: 0xFF003737),
        primaryContainer: Color(argbHex: 0xFF00C5C5),
        onPrimaryContainer: Color(argbHex: 0xFF002B2B),
        secondary: Color(argbHex: 0xFF9CD0CF),
        onSecondary: Color(argbHex: 0xFF003737),
        secondaryContainer: Color(argbHex: 0xFF0D4747),
        onSecondaryContainer: Color(argbHex: 0xFFAADEDE),
        tertiary: Color(argbHex: 0xFFECD2FF),
        onTertiary: Color(argbHex: 0xFF44196C),
        error: Color(argbHex: 0xFFFFB4AB),
        onError: Color(argbHex: 0xFF690005),
        errorContainer: Color(argbHex: 0xFF93000A),
        onErrorContainer: Color(argbHex: 0xFFFFDAD6),
        background: Color(argbHex: 0xFF0E1514),
        onBackground: Color(argbHex: 0xFFDDE4E3),
        surface: Color(argbHex: 0xFF0E1514),
        onSurface: Color(argbHex: 0xFFDDE4E3),
        surfaceVariant: Color(argbHex: 0xFF3B4949),
        onSurfaceVariant: Color(argbHex: 0xFFBAC9C9),
        outline: Color(argbHex: 0xFF859493),
        outlineVariant: Color(argbHex: 0xFF3B4949),
        surfaceContainerLowest: Color(argbHex: 0xFF090F0F),
        surfaceContainerLow: Color(argbHex: 0xFF161D1D),
        surfaceContainer: Color(argbHex: 0xFF1A2121),
        surfaceContainerHigh: Color(argbHex: 0xFF242B2B),
        surfaceContainerHighest: Color(argbHex: 0xFF2F3636),
        drawerHeaderStart: Color(argbHex: 0xFF003333),
        drawerHeaderEnd: Color(argbHex: 0xFF006A6A)
    )

    // MARK: - ORANGE (Material 3 Amber/Orange harmony)

    private static let orangeLight = SzkolnyPalette(
        primary: Color(argbHex: 0xFF9A4500),
        onPrimary: Color(argbHex: 0xFFFFFFFF),
        primaryContainer: Color(argbHex: 0xFFEF6C00),
        onPrimaryContainer: Color(argbHex: 0xFFFFFFFF),
        secondary: Color(argbHex: 0xFF765848),
        onSecondary: Color(argbHex: 0xFFFFFFFF),
        secondaryContainer: Color(argbHex: 0xFFFFDBCA),
        onSecondaryContainer: Color(argbHex: 0xFF5B4032),
        tertiary: Color(argbHex: 0xFF635F31),
        onTertiary: Color(argbHex: 0xFFFFFFFF),
        error: Color(argbHex: 0xFFBA1A1A),
        onError: Color(argbHex: 0xFFFFFFFF),
        errorContainer: Color(argbHex: 0xFFFFDAD6),
        onErrorContainer: Color(argbHex: 0xFF410002),
        background: Color(argbHex: 0xFFFFF8F5),
        onBackground: Color(argbHex: 0xFF221A15),
        surface: Color(argbHex: 0xFFFFF8F5),
        onSurface: Color(argbHex: 0xFF221A15),
        surfaceVariant: Color(argbHex: 0xFFF4DED4),
        onSurfaceVariant: Color(argbHex: 0xFF52443C),
        outline: Color(argbHex: 0xFF85736B),
        outlineVariant: Color(argbHex: 0xFFD7C2B8),
        surfaceContainerLowest: Color(argbHex: 0xFFFFFFFF),
        surfaceContainerLow: Color(argbHex: 0xFFFFF1EB),
        surfaceContainer: Color(argbHex: 0xFFFBEAE2),
        surfaceContainerHigh: Color(argbHex: 0xFFF5E4DC),
        surfaceContainerHighest: Color(argbHex: 0xFFEEDFD7),
        drawerHeaderStart: Color(argbHex: 0xFF8C3B00),
        drawerHeaderEnd: Color(argbHex: 0xFFEF6C00)
    )

    private static let orangeDark = SzkolnyPalette(
        primary: Color(argbHex: 0xFFFFB68D),
        onPrimary: Color(argbHex: 0xFF532200),
        primaryContainer: Color(argbHex: 0xFFC75800),
        onPrimaryContainer: Color(argbHex: 0xFFFFFFFF),
        secondary: Color(argbHex: 0xFFE6BEAB),
        onSecondary: Color(argbHex: 0xFF432B1D),
        secondaryContainer: Color(argbHex: 0xFF5C4132),
        onSecondaryContainer: Color(argbHex: 0xFFFFDBCA),
        tertiary: Color(argbHex: 0xFFCDC890),
        onTertiary: Color(argbHex: 0xFF343107),
        error: Color(argbHex: 0xFFFFB4AB),
        onError: Color(argbHex: 0xFF690005),
        errorContainer: Color(argbHex: 0xFF93000A),
        onErrorContainer: Color(argbHex: 0xFFFFDAD6),
        background: Color(argbHex: 0xFF1A120E),
        onBackground: Color(argbHex: 0xFFEEDFD7),
        surface: Color(argbHex: 0xFF1A120E),
        onSurface: Color(argbHex: 0xFFEEDFD7),
        surfaceVariant: Color(argbHex: 0xFF52443C),
        onSurfaceVariant: Color(argbHex: 0xFFD7C2B8),
        outline: Color(argbHex: 0xFF9F8D84),
        outlineVariant: Color(argbHex: 0xFF52443C),
        surfaceContainerLowest: Color(argbHex: 0xFF140D09),
        surfaceContainerLow: Color(argbHex: 0xFF221A15),
        surfaceContainer: Color(argbHex: 0xFF271E19),
        surfaceContainerHigh: Color(argbHex: 0xFF322823),
        surfaceContainerHighest: Color(argbHex: 0xFF3D332E),
        drawerHeaderStart: Color(argbHex: 0xFF532200),
        drawerHeaderEnd: Color(argbHex: 0xFF9A4500)
    )
}

public enum AppTheme {
    public static let cardCornerRadius: CGFloat = 24
    public static let homeCardCornerRadius: CGFloat = 28
    public static let badgeCornerRadius: CGFloat = 8

    public static func palette(for theme: AppColorTheme, colorScheme: ColorScheme) -> SzkolnyPalette {
        SzkolnyPalette.resolve(theme: theme, colorScheme: colorScheme)
    }

    public static func accentColor(for theme: AppColorTheme) -> Color {
        switch theme {
        case .blue: return Color(argbHex: 0xFF00538C)
        case .teal: return Color(argbHex: 0xFF006A6A)
        case .green: return Color(argbHex: 0xFF3F6900)
        case .purple: return Color(argbHex: 0xFF840084)
        case .red: return Color(argbHex: 0xFFA50100)
        case .orange: return Color(argbHex: 0xFF9A4500)
        }
    }

    public static func secondaryAccentColor(for theme: AppColorTheme) -> Color {
        switch theme {
        case .blue: return Color(argbHex: 0xFF0078C7)
        case .teal: return Color(argbHex: 0xFF00A0A0)
        case .green: return Color(argbHex: 0xFF6FAE19)
        case .purple: return Color(argbHex: 0xFFBB22B9)
        case .red: return Color(argbHex: 0xFFEB0000)
        case .orange: return Color(argbHex: 0xFFEF6C00)
        }
    }

    public static func heroGradient(for theme: AppColorTheme) -> LinearGradient {
        LinearGradient(
            colors: [accentColor(for: theme), secondaryAccentColor(for: theme)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public static func gradeColor(forAverage value: Float) -> Color {
        if value >= 4.75 { return Color(argbHex: 0xFF2E7D32) }
        if value >= 3.75 { return Color(argbHex: 0xFF0078C7) }
        if value >= 2.75 { return Color(argbHex: 0xFFEF6C00) }
        return Color(argbHex: 0xFFBA1A1A)
    }

    public static var cardBackground: Color {
        Color(uiColor: .secondarySystemGroupedBackground)
    }

    public static var elevatedBackground: Color {
        Color(uiColor: .tertiarySystemGroupedBackground)
    }

    public static var pageBackground: Color {
        Color(uiColor: .systemGroupedBackground)
    }

    public static var subtleBorder: Color {
        Color(uiColor: .separator).opacity(0.35)
    }
}

/// Material 3 Filled Card matching `szkolny-android/res/layout/card_home.xml`
/// (`materialCardViewFilledStyle` + `ShapeAppearance.Material3.Corner.ExtraLarge`).
public struct SzkolnyCardModifier: ViewModifier {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    public let cornerRadius: CGFloat
    public let padding: CGFloat?
    public let useHighestContainer: Bool

    public init(
        cornerRadius: CGFloat = AppTheme.homeCardCornerRadius,
        padding: CGFloat? = nil,
        useHighestContainer: Bool = true
    ) {
        self.cornerRadius = cornerRadius
        self.padding = padding
        self.useHighestContainer = useHighestContainer
    }

    public func body(content: Content) -> some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        let fill = useHighestContainer ? palette.surfaceContainerHighest : palette.surfaceContainerHigh

        return content
            .modifier(OptionalPaddingModifier(padding: padding))
            .background(
                fill,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
    }
}

/// Backward-compatible modifier updated to Szkolny.eu Material 3 filled card style.
public struct HIGCardModifier: ViewModifier {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme
    public let cornerRadius: CGFloat
    public let padding: CGFloat?

    public init(cornerRadius: CGFloat = AppTheme.cardCornerRadius, padding: CGFloat? = nil) {
        self.cornerRadius = cornerRadius
        self.padding = padding
    }

    public func body(content: Content) -> some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        return content
            .modifier(OptionalPaddingModifier(padding: padding))
            .background(
                palette.surfaceContainerHigh,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
    }
}

private struct OptionalPaddingModifier: ViewModifier {
    let padding: CGFloat?

    func body(content: Content) -> some View {
        if let padding {
            content.padding(padding)
        } else {
            content
        }
    }
}

public extension View {
    func szkolnyCard(
        cornerRadius: CGFloat = AppTheme.homeCardCornerRadius,
        padding: CGFloat? = nil,
        useHighestContainer: Bool = true
    ) -> some View {
        modifier(SzkolnyCardModifier(
            cornerRadius: cornerRadius,
            padding: padding,
            useHighestContainer: useHighestContainer
        ))
    }

    func higCard(cornerRadius: CGFloat = AppTheme.cardCornerRadius, padding: CGFloat? = nil) -> some View {
        modifier(HIGCardModifier(cornerRadius: cornerRadius, padding: padding))
    }
}
