// szkolny-ios/Tests/SzkolnyCoreTests/GradesManagerTests.swift

import XCTest
import SzkolnyCore

final class GradesManagerTests: XCTestCase {
    private let manager = GradesManager()

    private func makeGrade(
        id: Int64,
        name: String,
        value: Float,
        weight: Float = 1.0,
        type: Int = GradeRecord.typeNormal,
        semester: Int = 1,
        subjectId: Int64 = 10,
        valueMax: Float? = nil,
        parentId: Int64? = nil,
        color: Int = 0xFF2196F3,
        addedDate: Int64 = 1_700_000_000_000
    ) -> GradeFull {
        let record = GradeRecord(
            profileId: 1,
            id: id,
            name: name,
            type: type,
            value: value,
            weight: weight,
            color: color,
            semester: semester,
            teacherId: 1,
            subjectId: subjectId,
            addedDate: addedDate,
            valueMax: valueMax,
            parentId: parentId
        )
        return GradeFull(grade: record, subjectName: "Matematyka", subjectShortName: "Mat", teacherName: "Jan Kowalski")
    }

    func testGetGradeValueNumericAndPlusMinus() {
        XCTAssertEqual(manager.getGradeValue(forName: "1-"), 0.75, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "1"), 1.00, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "1+"), 1.50, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "2-"), 1.75, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "2"), 2.00, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "2+"), 2.50, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "3-"), 2.75, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "3"), 3.00, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "3+"), 3.50, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "4-"), 3.75, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "4"), 4.00, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "4+"), 4.50, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "5-"), 4.75, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "5"), 5.00, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "5+"), 5.50, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "6-"), 5.75, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "6"), 6.00, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "6+"), 6.50, accuracy: 0.001)
    }

    func testGetGradeValueWordsAndLetters() {
        XCTAssertEqual(manager.getGradeValue(forName: "Niedostateczny"), 1.0, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "dopuszczający"), 2.0, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "Dostateczny"), 3.0, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "dobry"), 4.0, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "Bardzo dobry"), 5.0, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "CELUJĄCY"), 6.0, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "A"), 6.0, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "f"), 1.0, accuracy: 0.001)
        XCTAssertEqual(manager.getGradeValue(forName: "np"), 0.0, accuracy: 0.001)
    }

    func testPlusAndMinusValueOverrides() {
        let gPlus = makeGrade(id: 1, name: "4+", value: 4.5).grade
        let gMinus = makeGrade(id: 2, name: "5-", value: 4.75).grade
        let gPrefixPlus = makeGrade(id: 3, name: "+3", value: 3.5).grade
        let gPlain = makeGrade(id: 4, name: "4", value: 4.0).grade

        let customConfig = GradesConfig(plusValue: 0.25, minusValue: 0.30)
        XCTAssertEqual(manager.effectiveValue(for: gPlus, config: customConfig), 4.25, accuracy: 0.001)
        XCTAssertEqual(manager.effectiveValue(for: gMinus, config: customConfig), 4.70, accuracy: 0.001)
        XCTAssertEqual(manager.effectiveValue(for: gPrefixPlus, config: customConfig), 3.25, accuracy: 0.001)
        XCTAssertEqual(manager.effectiveValue(for: gPlain, config: customConfig), 4.0, accuracy: 0.001)

        let nilConfig = GradesConfig(plusValue: nil, minusValue: nil)
        XCTAssertEqual(manager.effectiveValue(for: gPlus, config: nilConfig), 4.5, accuracy: 0.001)
        XCTAssertEqual(manager.effectiveValue(for: gMinus, config: nilConfig), 4.75, accuracy: 0.001)
    }

    func testWeightedVsArithmeticAverages() {
        let subject = SubjectRecord(profileId: 1, id: 10, longName: "Matematyka", shortName: "Mat")
        let grades = [
            makeGrade(id: 1, name: "5", value: 5.0, weight: 3.0),
            makeGrade(id: 2, name: "2", value: 2.0, weight: 1.0),
            makeGrade(id: 3, name: "4", value: 4.0, weight: 0.0)
        ]

        // Weighted: (5*3 + 2*1) / (3 + 1) = 17 / 4 = 4.25 (weight-0 ignored)
        let weighted = manager.buildSummaries(
            grades: grades,
            subjects: [subject],
            config: GradesConfig(averageMode: .weighted)
        )
        XCTAssertEqual(weighted.subjects.first?.averages.normalAvg ?? 0, 4.25, accuracy: 0.001)

        // Arithmetic: (5 + 2 + 4) / 3 = 11 / 3 = 3.6667 (weight-0 counted)
        let arithmetic = manager.buildSummaries(
            grades: grades,
            subjects: [subject],
            config: GradesConfig(averageMode: .arithmetic)
        )
        XCTAssertEqual(arithmetic.subjects.first?.averages.normalAvg ?? 0, 11.0 / 3.0, accuracy: 0.001)
    }

    func testDontCountGradesAndAverageWithoutWeight() {
        let subject = SubjectRecord(profileId: 1, id: 10, longName: "Fizyka", shortName: "Fiz")
        let grades = [
            makeGrade(id: 1, name: "5", value: 5.0, weight: 0.0),
            makeGrade(id: 2, name: "3", value: 3.0, weight: 0.0)
        ]

        let withFallback = manager.buildSummaries(
            grades: grades,
            subjects: [subject],
            config: GradesConfig(averageMode: .weighted, averageWithoutWeight: true)
        )
        // weight == 0 grades skip accumulation in weighted mode unless normalSum > 0; check normalWeightedCount == 0
        XCTAssertNil(withFallback.subjects.first?.averages.normalAvg)

        // Now test dontCountEnabled suppressing a named grade's weight
        let gradesWithNb = [
            makeGrade(id: 1, name: "5", value: 5.0, weight: 2.0),
            makeGrade(id: 2, name: "nb", value: 1.0, weight: 2.0)
        ]
        let cfg = GradesConfig(averageMode: .weighted, dontCountEnabled: true, dontCountGrades: ["nb"])
        XCTAssertEqual(manager.effectiveWeight(for: gradesWithNb[1].grade, config: cfg), 0.0, accuracy: 0.001)
        let res = manager.buildSummaries(grades: gradesWithNb, subjects: [subject], config: cfg)
        XCTAssertEqual(res.subjects.first?.averages.normalAvg ?? 0, 5.0, accuracy: 0.001)
    }

    func testPointSumAndPointAvgPercent() {
        let subject = SubjectRecord(profileId: 1, id: 10, longName: "Informatyka", shortName: "Inf")
        let grades = [
            makeGrade(id: 1, name: "15", value: 15, weight: 1, type: GradeRecord.typePointSum),
            makeGrade(id: 2, name: "25", value: 25, weight: 1, type: GradeRecord.typePointSum),
            makeGrade(id: 3, name: "18/20", value: 18, weight: 1, type: GradeRecord.typePointAvg, valueMax: 20),
            makeGrade(id: 4, name: "27/30", value: 27, weight: 1, type: GradeRecord.typePointAvg, valueMax: 30)
        ]

        let result = manager.buildSummaries(grades: grades, subjects: [subject], config: GradesConfig())
        let avg = result.subjects.first?.averages
        XCTAssertEqual(avg?.pointSum ?? 0, 40.0, accuracy: 0.001)
        XCTAssertEqual(avg?.pointAvgSum ?? 0, 45.0, accuracy: 0.001)
        XCTAssertEqual(avg?.pointAvgMax ?? 0, 50.0, accuracy: 0.001)
        XCTAssertEqual(avg?.pointAvgPercent ?? 0, 90.0, accuracy: 0.001)
        XCTAssertEqual(result.yearAverages.pointSum, 40.0, accuracy: 0.001)
        XCTAssertEqual(result.yearAverages.pointAvgPercent ?? 0, 90.0, accuracy: 0.001)
    }

    func testAllFiveYearAverageModes() {
        let subject = SubjectRecord(profileId: 1, id: 10, longName: "Polski", shortName: "Pol")
        // Sem 1: normal grades 4 (w=1), 2 (w=1) -> avg 3.0; final grade = 4.0
        // Sem 2: normal grades 5 (w=2), 3 (w=1) -> avg 13/3 = 4.3333; final grade = 5.0
        // All grades combined: (4*1 + 2*1 + 5*2 + 3*1) / (1 + 1 + 2 + 1) = 19 / 5 = 3.8
        let grades = [
            makeGrade(id: 1, name: "4", value: 4.0, weight: 1.0, semester: 1),
            makeGrade(id: 2, name: "2", value: 2.0, weight: 1.0, semester: 1),
            makeGrade(id: 3, name: "4", value: 4.0, weight: 0.0, type: GradeRecord.typeSemester1Final, semester: 1),
            makeGrade(id: 4, name: "5", value: 5.0, weight: 2.0, semester: 2),
            makeGrade(id: 5, name: "3", value: 3.0, weight: 1.0, semester: 2),
            makeGrade(id: 6, name: "5", value: 5.0, weight: 0.0, type: GradeRecord.typeSemester2Final, semester: 2)
        ]

        let sem1Avg: Float = 3.0
        let sem2Avg: Float = 13.0 / 3.0

        let m0 = manager.buildSummaries(grades: grades, subjects: [subject], config: GradesConfig(yearAverageMode: .allSemestersAvg))
        XCTAssertEqual(m0.subjects.first?.averages.normalAvg ?? 0, (sem1Avg + sem2Avg) / 2.0, accuracy: 0.001)

        let m1 = manager.buildSummaries(grades: grades, subjects: [subject], config: GradesConfig(yearAverageMode: .sem1FinalSem2Avg))
        XCTAssertEqual(m1.subjects.first?.averages.normalAvg ?? 0, (4.0 + sem2Avg) / 2.0, accuracy: 0.001)

        let m2 = manager.buildSummaries(grades: grades, subjects: [subject], config: GradesConfig(yearAverageMode: .sem1AvgSem2Final))
        XCTAssertEqual(m2.subjects.first?.averages.normalAvg ?? 0, (sem1Avg + 5.0) / 2.0, accuracy: 0.001)

        let m3 = manager.buildSummaries(grades: grades, subjects: [subject], config: GradesConfig(yearAverageMode: .sem1FinalSem2Final))
        XCTAssertEqual(m3.subjects.first?.averages.normalAvg ?? 0, 4.5, accuracy: 0.001)

        let m4 = manager.buildSummaries(grades: grades, subjects: [subject], config: GradesConfig(yearAverageMode: .allGradesCombined))
        XCTAssertEqual(m4.subjects.first?.averages.normalAvg ?? 0, 3.8, accuracy: 0.001)
    }

    func testImprovedGradeExclusion() {
        let subject = SubjectRecord(profileId: 1, id: 10, longName: "Biologia", shortName: "Bio")
        let oldGrade = makeGrade(id: 1, name: "1", value: 1.0, weight: 2.0, parentId: 2)
        let improvedGrade = makeGrade(id: 2, name: "5", value: 5.0, weight: 2.0, parentId: nil)

        // Improved grade (parentId != nil) is always excluded from averages
        let showImproved = manager.buildSummaries(
            grades: [oldGrade, improvedGrade],
            subjects: [subject],
            config: GradesConfig(hideImproved: false)
        )
        XCTAssertEqual(showImproved.subjects.first?.semesters.first?.grades.count, 2)
        XCTAssertEqual(showImproved.subjects.first?.averages.normalAvg ?? 0, 5.0, accuracy: 0.001)

        // With hideImproved: true, the old grade is also omitted from the list
        let hideImproved = manager.buildSummaries(
            grades: [oldGrade, improvedGrade],
            subjects: [subject],
            config: GradesConfig(hideImproved: true)
        )
        XCTAssertEqual(hideImproved.subjects.first?.semesters.first?.grades.count, 1)
        XCTAssertEqual(hideImproved.subjects.first?.averages.normalAvg ?? 0, 5.0, accuracy: 0.001)
    }

    func testColorHexRegisterDefaultVsGradeValue() {
        let g = makeGrade(id: 1, name: "5", value: 5.0, color: 0xFF123456).grade
        let regConfig = GradesConfig(colorMode: .registerDefault)
        XCTAssertEqual(manager.colorHex(for: g, config: regConfig), 0xFF123456)

        let valConfig = GradesConfig(colorMode: .gradeValue)
        XCTAssertEqual(manager.colorHex(for: g, config: valConfig), 0xFF00C853)

        let pointSumNeg = makeGrade(id: 2, name: "-5", value: -5, type: GradeRecord.typePointSum).grade
        XCTAssertEqual(manager.colorHex(for: pointSumNeg, config: valConfig), 0xFFF44336)

        let pointSumPos = makeGrade(id: 3, name: "+5", value: 5, type: GradeRecord.typePointSum).grade
        XCTAssertEqual(manager.colorHex(for: pointSumPos, config: valConfig), 0xFF4CAF50)

        let pointAvg80 = makeGrade(id: 4, name: "16/20", value: 16, type: GradeRecord.typePointAvg, valueMax: 20).grade
        XCTAssertEqual(manager.colorHex(for: pointAvg80, config: valConfig), 0xFFFFD600)

        let pointAvg95 = makeGrade(id: 5, name: "19/20", value: 19, type: GradeRecord.typePointAvg, valueMax: 20).grade
        XCTAssertEqual(manager.colorHex(for: pointAvg95, config: valConfig), 0xFF00C853)
    }
}
