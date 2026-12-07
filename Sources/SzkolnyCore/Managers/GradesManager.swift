// szkolny-ios/Sources/SzkolnyCore/Managers/GradesManager.swift

import Foundation

public struct GradesConfig: Hashable, Sendable {
    public var averageMode: AverageMode
    public var yearAverageMode: YearAverageMode
    public var orderBy: GradesOrderMode
    public var colorMode: GradeColorMode
    public var plusValue: Float?
    public var minusValue: Float?
    public var dontCountEnabled: Bool
    public var dontCountGrades: Set<String>
    public var hideImproved: Bool
    public var averageWithoutWeight: Bool

    public init(
        averageMode: AverageMode = .weighted,
        yearAverageMode: YearAverageMode = .allSemestersAvg,
        orderBy: GradesOrderMode = .subjectAscending,
        colorMode: GradeColorMode = .registerDefault,
        plusValue: Float? = 0.5,
        minusValue: Float? = 0.25,
        dontCountEnabled: Bool = false,
        dontCountGrades: Set<String> = ["nb", "np", "bz", "+", "-"],
        hideImproved: Bool = false,
        averageWithoutWeight: Bool = true
    ) {
        self.averageMode = averageMode
        self.yearAverageMode = yearAverageMode
        self.orderBy = orderBy
        self.colorMode = colorMode
        self.plusValue = plusValue
        self.minusValue = minusValue
        self.dontCountEnabled = dontCountEnabled
        self.dontCountGrades = dontCountGrades
        self.hideImproved = hideImproved
        self.averageWithoutWeight = averageWithoutWeight
    }
}

public struct GradesManager: Sendable {
    public init() {}

    public func getGradeValue(forName name: String) -> Float {
        switch name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) {
        case "1-": return 0.75
        case "1": return 1.00
        case "1+": return 1.50
        case "2-": return 1.75
        case "2": return 2.00
        case "2+": return 2.50
        case "3-": return 2.75
        case "3": return 3.00
        case "3+": return 3.50
        case "4-": return 3.75
        case "4": return 4.00
        case "4+": return 4.50
        case "5-": return 4.75
        case "5": return 5.00
        case "5+": return 5.50
        case "6-": return 5.75
        case "6": return 6.00
        case "6+": return 6.50
        case "niedostateczny", "f": return 1.0
        case "dopuszczający", "e": return 2.0
        case "dostateczny", "d": return 3.0
        case "dobry", "c": return 4.0
        case "bardzo dobry", "b": return 5.0
        case "celujący", "a": return 6.0
        default: return 0.0
        }
    }

    public func effectiveValue(for grade: GradeRecord, config: GradesConfig) -> Float {
        guard config.plusValue != nil || config.minusValue != nil else {
            return grade.value
        }
        let pattern = #"^([+-])?([0-6])([+-])?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: grade.name.trimmingCharacters(in: .whitespaces), range: NSRange(grade.name.startIndex..., in: grade.name)),
              match.numberOfRanges >= 4 else {
            return grade.value
        }

        let ns = grade.name.trimmingCharacters(in: .whitespaces) as NSString
        let digitStr = ns.substring(with: match.range(at: 2))
        guard var base = Float(digitStr) else { return grade.value }

        let prefix = match.range(at: 1).location != NSNotFound ? ns.substring(with: match.range(at: 1)) : ""
        let suffix = match.range(at: 3).location != NSNotFound ? ns.substring(with: match.range(at: 3)) : ""
        let sign = !prefix.isEmpty ? prefix : suffix

        if sign == "+", let pv = config.plusValue {
            base += pv
        } else if sign == "-", let mv = config.minusValue {
            base -= mv
        } else {
            return grade.value
        }
        return base
    }

    public func effectiveWeight(for grade: GradeRecord, config: GradesConfig) -> Float {
        if config.dontCountEnabled && config.dontCountGrades.contains(grade.name.lowercased().trimmingCharacters(in: .whitespaces)) {
            return 0
        }
        return grade.weight
    }

    public func roundedGrade(_ value: Float) -> Int {
        Int(floor(Double(value))) + (value.truncatingRemainder(dividingBy: 1.0) >= 0.75 ? 1 : 0)
    }

    public func calculateAverages(_ averages: inout GradesAverages, semesters: [SemesterGradesSummary]? = nil, config: GradesConfig) {
        if averages.pointAvgMax != 0 {
            averages.pointAvgPercent = averages.pointAvgSum / averages.pointAvgMax * 100.0
        }

        guard averages.normalCount > 0 else { return }

        if semesters == nil || config.yearAverageMode == .allGradesCombined {
            switch config.averageMode {
            case .weighted:
                if averages.normalWeightedCount > 0 {
                    averages.normalAvg = averages.normalWeightedSum / averages.normalWeightedCount
                } else if config.averageWithoutWeight && averages.normalSum > 0 && averages.normalCount > 0 {
                    averages.normalAvg = averages.normalSum / averages.normalCount
                }
            case .arithmetic:
                if averages.normalCount > 0 {
                    averages.normalAvg = averages.normalSum / averages.normalCount
                }
            }
            return
        }

        guard let semesters else { return }
        let sem1 = semesters.first { $0.number == 1 }
        let sem2 = semesters.first { $0.number == 2 }

        switch config.yearAverageMode {
        case .allSemestersAvg:
            let avgs = semesters.compactMap { $0.averages.normalAvg }
            if !avgs.isEmpty {
                averages.normalAvg = avgs.reduce(0, +) / Float(avgs.count)
            }
        case .sem1FinalSem2Avg:
            if let s1 = sem1?.finalGrade?.grade.value, let s2 = sem2?.averages.normalAvg, s1 > 0 {
                averages.normalAvg = (s1 + s2) / 2.0
            }
        case .sem1AvgSem2Final:
            if let s1 = sem1?.averages.normalAvg, let s2 = sem2?.finalGrade?.grade.value, s2 > 0 {
                averages.normalAvg = (s1 + s2) / 2.0
            }
        case .sem1FinalSem2Final:
            if let s1 = sem1?.finalGrade?.grade.value, let s2 = sem2?.finalGrade?.grade.value, s1 > 0, s2 > 0 {
                averages.normalAvg = (s1 + s2) / 2.0
            }
        case .allGradesCombined:
            break
        }
    }

    public func buildSummaries(
        grades: [GradeFull],
        subjects: [SubjectRecord],
        config: GradesConfig
    ) -> (subjects: [SubjectGradesSummary], yearAverages: GradesAverages) {
        let groupedBySubject = Dictionary(grouping: grades, by: { $0.grade.subjectId })
        var subjectMap = Dictionary(uniqueKeysWithValues: subjects.map { ($0.id, $0) })
        for (sid, list) in groupedBySubject where subjectMap[sid] == nil {
            let fallbackName = list.first?.subjectName ?? "Przedmiot"
            let fallbackShort = list.first?.subjectShortName ?? ""
            subjectMap[sid] = SubjectRecord(profileId: list.first?.grade.profileId ?? 1, id: sid, longName: fallbackName, shortName: fallbackShort)
        }

        var summaries: [SubjectGradesSummary] = []

        for (subjectId, subjectGrades) in groupedBySubject {
            guard let subject = subjectMap[subjectId] else { continue }
            var sem1 = SemesterGradesSummary(number: 1)
            var sem2 = SemesterGradesSummary(number: 2)
            var yearProposed: GradeFull?
            var yearFinal: GradeFull?
            var subjectAverages = GradesAverages()
            var hasUnseen = false

            for item in subjectGrades {
                if !item.seen { hasUnseen = true }
                let g = item.grade
                if g.isImproved && config.hideImproved {
                    continue
                }
                switch g.type {
                case GradeRecord.typeSemester1Proposed:
                    sem1.proposedGrade = item
                case GradeRecord.typeSemester1Final:
                    sem1.finalGrade = item
                case GradeRecord.typeSemester2Proposed:
                    sem2.proposedGrade = item
                case GradeRecord.typeSemester2Final:
                    sem2.finalGrade = item
                case GradeRecord.typeYearProposed:
                    yearProposed = item
                case GradeRecord.typeYearFinal:
                    yearFinal = item
                default:
                    if g.semester == 2 {
                        sem2.grades.append(item)
                        accumulateGrade(g, into: &sem2.averages, config: config)
                    } else {
                        sem1.grades.append(item)
                        accumulateGrade(g, into: &sem1.averages, config: config)
                    }
                    accumulateGrade(g, into: &subjectAverages, config: config)
                }
            }

            sem1.grades.sort { $0.grade.addedDate > $1.grade.addedDate }
            sem2.grades.sort { $0.grade.addedDate > $1.grade.addedDate }

            calculateAverages(&sem1.averages, config: config)
            calculateAverages(&sem2.averages, config: config)

            let nonEmptySemesters = [sem1, sem2].filter {
                !$0.grades.isEmpty || $0.proposedGrade != nil || $0.finalGrade != nil
            }
            let semesterModels = nonEmptySemesters.isEmpty ? [sem1] : nonEmptySemesters
            calculateAverages(&subjectAverages, semesters: semesterModels, config: config)

            summaries.append(SubjectGradesSummary(
                subject: subject,
                semesters: [sem1, sem2],
                yearProposed: yearProposed,
                yearFinal: yearFinal,
                averages: subjectAverages,
                hasUnseen: hasUnseen
            ))
        }

        switch config.orderBy {
        case .dateDescending:
            summaries.sort { $0.latestGradeTimestamp > $1.latestGradeTimestamp }
        case .dateAscending:
            summaries.sort { $0.latestGradeTimestamp < $1.latestGradeTimestamp }
        case .subjectAscending:
            summaries.sort { $0.subject.longName.localizedCaseInsensitiveCompare($1.subject.longName) == .orderedAscending }
        case .subjectDescending:
            summaries.sort { $0.subject.longName.localizedCaseInsensitiveCompare($1.subject.longName) == .orderedDescending }
        }

        // Overall yearly GPA across subjects (based on final grades if present, else averages)
        var overall = GradesAverages()
        for subj in summaries {
            let finalOrAvg = subj.yearFinal?.grade.value
                ?? subj.semesters.last?.finalGrade?.grade.value
                ?? subj.averages.normalAvg
            if let v = finalOrAvg, v > 0 {
                overall.normalSum += v
                overall.normalCount += 1
                overall.normalWeightedSum += v
                overall.normalWeightedCount += 1
            }
            overall.pointSum += subj.averages.pointSum
            overall.pointAvgSum += subj.averages.pointAvgSum
            overall.pointAvgMax += subj.averages.pointAvgMax
        }
        calculateAverages(&overall, config: config)
        return (summaries, overall)
    }

    private func accumulateGrade(_ grade: GradeRecord, into averages: inout GradesAverages, config: GradesConfig) {
        if grade.type == GradeRecord.typePointSum {
            averages.pointSum += grade.value
            return
        }
        if grade.type == GradeRecord.typePointAvg {
            averages.pointAvgSum += grade.value
            averages.pointAvgMax += grade.valueMax ?? 0
            return
        }
        guard grade.type == GradeRecord.typeNormal else { return }
        guard !grade.isImproved else { return }

        let val = effectiveValue(for: grade, config: config)
        guard val > 0 else { return }
        let w = effectiveWeight(for: grade, config: config)

        if w == 0 {
            if config.averageMode == .arithmetic {
                averages.normalSum += val
                averages.normalCount += 1
            }
            return
        }

        averages.normalSum += val
        averages.normalCount += 1
        if w > 0 {
            averages.normalWeightedSum += val * w
            averages.normalWeightedCount += w
        }
    }

    public func colorHex(for grade: GradeRecord, config: GradesConfig) -> Int {
        let defaultColor = config.colorMode == .registerDefault
        if grade.type == GradeRecord.typePointSum && !defaultColor {
            if grade.id < 0 { return 0xFFBDBDBD }
            if grade.value < 0 { return 0xFFF44336 }
            if grade.value > 0 { return 0xFF4CAF50 }
            return 0xFFBDBDBD
        }
        if grade.type == GradeRecord.typePointAvg && !defaultColor {
            let maxVal = grade.valueMax ?? 0
            guard maxVal > 0 else { return 0xFFBDBDBD }
            let pct = grade.value / maxVal * 100
            switch pct {
            case ..<30: return 0xFFF50000
            case 30..<50: return 0xFFFF5722
            case 50..<75: return 0xFFFF9100
            case 75..<90: return 0xFFFFD600
            case 90..<98: return 0xFF00C853
            default: return 0xFF0091EA
            }
        }
        if grade.type == GradeRecord.typeNormal && defaultColor && grade.color != -1 && grade.color != 0 {
            return grade.color
        }
        switch grade.name.lowercased().trimmingCharacters(in: .whitespaces) {
        case "+", "++", "+++": return 0xFF4CAF50
        case "0", "-", "-,", "-,-,", "np", "np.", "npnp", "bs", "nk", "bz": return 0xFFFF7043
        case "1-", "1", "f", "ng": return 0xFFFF0000
        case "1+", "ef": return 0xFFFF3D00
        case "2-", "2", "e", "ndp": return 0xFFFF9100
        case "2+", "de": return 0xFFFFAB00
        case "3-", "3", "d", "popr": return 0xFFFBC02D
        case "3+", "cd": return 0xFF9E9D24
        case "4-", "4", "c", "db": return 0xFF7CB342
        case "4+", "bc": return 0xFF64DD17
        case "5-", "5", "b", "bdb": return 0xFF00C853
        case "5+", "ab": return 0xFF00BFA5
        case "6-", "6", "a", "wz": return 0xFF2196F3
        case "6+", "a+": return 0xFF0091EA
        default:
            return (grade.color != -1 && grade.color != 0) ? grade.color : 0xFF2196F3
        }
    }
}
