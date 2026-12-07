// szkolny-ios/Tests/SzkolnyCoreTests/DateModelTests.swift

import XCTest
import SzkolnyCore

final class DateModelTests: XCTestCase {
    func testSchoolDatePackingAndUnpacking() {
        let date = SchoolDate(year: 2025, month: 3, day: 14)
        XCTAssertEqual(date.value, 20250314)
        XCTAssertEqual(date.isoDateString, "2025-03-14")
        XCTAssertEqual(date.formattedPL, "14.03.2025")
        XCTAssertEqual(date.shortFormattedPL, "14.03")

        let unpacked = SchoolDate(value: 20250314)
        XCTAssertEqual(unpacked.year, 2025)
        XCTAssertEqual(unpacked.month, 3)
        XCTAssertEqual(unpacked.day, 14)
        XCTAssertEqual(unpacked, date)
    }

    func testSchoolDateInvalidUnpackingClampsToDefaults() {
        let invalid = SchoolDate(value: 0)
        XCTAssertEqual(invalid.year, 2000)
        XCTAssertEqual(invalid.month, 1)
        XCTAssertEqual(invalid.day, 1)
    }

    func testSchoolDateFromYMD() {
        XCTAssertEqual(SchoolDate.fromYMD("2024-11-05"), SchoolDate(year: 2024, month: 11, day: 5))
        XCTAssertEqual(SchoolDate.fromYMD("  2024-11-05T12:30:00Z "), SchoolDate(year: 2024, month: 11, day: 5))
        XCTAssertNil(SchoolDate.fromYMD(nil))
        XCTAssertNil(SchoolDate.fromYMD("2024-13-01"))
        XCTAssertNil(SchoolDate.fromYMD("invalid"))
        XCTAssertNil(SchoolDate.fromYMD("2024-01"))
    }

    func testWeekdayIndexMondayThroughSunday() {
        // 2025-03-10 is Monday
        let monday = SchoolDate(year: 2025, month: 3, day: 10)
        XCTAssertEqual(monday.weekdayIndex, 0)
        XCTAssertEqual(monday.weekdayNamePL, "Poniedziałek")
        XCTAssertEqual(monday.weekdayShortPL, "Pon")

        let wednesday = monday.addingDays(2)
        XCTAssertEqual(wednesday.weekdayIndex, 2)
        XCTAssertEqual(wednesday.weekdayNamePL, "Środa")

        let friday = monday.addingDays(4)
        XCTAssertEqual(friday.weekdayIndex, 4)

        let sunday = monday.addingDays(6)
        XCTAssertEqual(sunday.weekdayIndex, 6)
        XCTAssertEqual(sunday.weekdayNamePL, "Niedziela")
        XCTAssertEqual(sunday.weekdayShortPL, "Nd")
    }

    func testMondayAndSundayOfWeek() {
        // 2025-03-13 is Thursday (weekdayIndex == 3)
        let thursday = SchoolDate(year: 2025, month: 3, day: 13)
        XCTAssertEqual(thursday.weekdayIndex, 3)
        XCTAssertEqual(thursday.mondayOfWeek(), SchoolDate(year: 2025, month: 3, day: 10))
        XCTAssertEqual(thursday.sundayOfWeek(), SchoolDate(year: 2025, month: 3, day: 16))

        // Monday itself
        let monday = SchoolDate(year: 2025, month: 3, day: 10)
        XCTAssertEqual(monday.mondayOfWeek(), monday)

        // Sunday itself
        let sunday = SchoolDate(year: 2025, month: 3, day: 16)
        XCTAssertEqual(sunday.mondayOfWeek(), monday)
        XCTAssertEqual(sunday.sundayOfWeek(), sunday)
    }

    func testAddingDaysAcrossMonthYearAndDST() {
        let dec30 = SchoolDate(year: 2024, month: 12, day: 30)
        XCTAssertEqual(dec30.addingDays(2), SchoolDate(year: 2025, month: 1, day: 1))
        XCTAssertEqual(SchoolDate(year: 2025, month: 1, day: 1).addingDays(-2), dec30)

        // Leap year Feb 28 -> Feb 29 -> Mar 1
        let feb28Leap = SchoolDate(year: 2024, month: 2, day: 28)
        XCTAssertEqual(feb28Leap.addingDays(1), SchoolDate(year: 2024, month: 2, day: 29))
        XCTAssertEqual(feb28Leap.addingDays(2), SchoolDate(year: 2024, month: 3, day: 1))

        // DST spring forward in Europe/Warsaw (last Sunday of March 2025: 2025-03-30)
        let beforeDST = SchoolDate(year: 2025, month: 3, day: 29)
        XCTAssertEqual(beforeDST.addingDays(1), SchoolDate(year: 2025, month: 3, day: 30))
        XCTAssertEqual(beforeDST.addingDays(2), SchoolDate(year: 2025, month: 3, day: 31))
    }

    func testParseISOTimestampMillis() {
        // Space-separated Warsaw local time (winter CET = UTC+1)
        let winterMillis = SchoolDate.parseISOTimestampMillis("2025-01-15 10:30:45")
        let expectedWinter = SchoolDate(year: 2025, month: 1, day: 15)
            .combine(with: SchoolTime(hour: 10, minute: 30, second: 45))
        XCTAssertEqual(winterMillis, expectedWinter)

        // T-separated without timezone
        let tMillis = SchoolDate.parseISOTimestampMillis("2025-01-15T10:30:45")
        XCTAssertEqual(tMillis, expectedWinter)

        // Full ISO8601 with Z
        let utcMillis = SchoolDate.parseISOTimestampMillis("2025-01-15T09:30:45Z")
        XCTAssertEqual(utcMillis, expectedWinter)

        // Full ISO8601 with fractional seconds
        let fracMillis = SchoolDate.parseISOTimestampMillis("2025-01-15T09:30:45.123Z")
        XCTAssertEqual(fracMillis, expectedWinter + 123)

        // Date-only string
        let dateOnlyMillis = SchoolDate.parseISOTimestampMillis("2025-01-15")
        let expectedMidnight = SchoolDate(year: 2025, month: 1, day: 15).millis
        XCTAssertEqual(dateOnlyMillis, expectedMidnight)
    }

    func testSchoolTimePackingAndParsing() {
        let time = SchoolTime(hour: 8, minute: 5, second: 30)
        XCTAssertEqual(time.value, 80530)
        XCTAssertEqual(time.inMinutes, 485)
        XCTAssertEqual(time.inSeconds, 8 * 3600 + 5 * 60 + 30)
        XCTAssertEqual(time.formattedHM, "8:05")
        XCTAssertEqual(time.formattedHMS, "08:05:30")

        let unpacked = SchoolTime(value: 143509)
        XCTAssertEqual(unpacked, SchoolTime(hour: 14, minute: 35, second: 9))

        XCTAssertEqual(SchoolTime.fromHM("08:00"), SchoolTime(hour: 8, minute: 0, second: 0))
        XCTAssertEqual(SchoolTime.fromHM("15:45:12"), SchoolTime(hour: 15, minute: 45, second: 12))
        XCTAssertEqual(SchoolTime.fromHM(" 7:55 "), SchoolTime(hour: 7, minute: 55, second: 0))
        XCTAssertNil(SchoolTime.fromHM("24:00"))
        XCTAssertNil(SchoolTime.fromHM("12:60"))
        XCTAssertNil(SchoolTime.fromHM("abc"))
        XCTAssertNil(SchoolTime.fromHM(nil))
    }

    func testSchoolTimeAddingSecondsBellSyncOffset() {
        let bell = SchoolTime(hour: 8, minute: 0, second: 0)
        XCTAssertEqual(bell.addingSeconds(90), SchoolTime(hour: 8, minute: 1, second: 30))
        XCTAssertEqual(bell.addingSeconds(-45), SchoolTime(hour: 7, minute: 59, second: 15))

        // Wrap around midnight backwards
        let early = SchoolTime(hour: 0, minute: 0, second: 10)
        XCTAssertEqual(early.addingSeconds(-20), SchoolTime(hour: 23, minute: 59, second: 50))

        // Wrap around midnight forwards
        let late = SchoolTime(hour: 23, minute: 59, second: 50)
        XCTAssertEqual(late.addingSeconds(25), SchoolTime(hour: 0, minute: 0, second: 15))
    }
}
