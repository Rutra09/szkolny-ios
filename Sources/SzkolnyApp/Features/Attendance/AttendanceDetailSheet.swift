// szkolny-ios/Sources/SzkolnyApp/Features/Attendance/AttendanceDetailSheet.swift

import SwiftUI
import SzkolnyCore

public struct AttendanceDetailSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    public let attendance: AttendanceFull

    public init(attendance: AttendanceFull) {
        self.attendance = attendance
    }

    public var body: some View {
        let rec = attendance.attendance
        let colorHex = appState.attendanceManager.displayColorHex(
            for: rec,
            useRegisterColors: appState.settings.useRegisterAttendanceColors
        )
        let badgeColor = Color(argbHex: colorHex)

        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Text(rec.typeSymbol.isEmpty ? rec.typeShort : rec.typeSymbol)
                            .font(.title2.bold())
                            .frame(width: 52, height: 52)
                            .background(badgeColor.opacity(0.2), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundStyle(badgeColor)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(rec.typeName)
                                .font(.headline)
                            Text(attendance.subjectName)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Szczegóły wpisu") {
                    detailRow(title: "Symbol", value: "\(rec.typeSymbol) (\(rec.typeShort))", icon: "tag")
                    detailRow(title: "Przedmiot", value: attendance.subjectName, icon: "book")
                    detailRow(title: "Nauczyciel", value: attendance.teacherName, icon: "person")
                    detailRow(
                        title: "Data",
                        value: "\(rec.schoolDate.weekdayNamePL), \(rec.schoolDate.formattedPL)",
                        icon: "calendar"
                    )

                    if let number = rec.lessonNumber {
                        detailRow(title: "Numer lekcji", value: "\(number)", icon: "number")
                    }

                    if let time = rec.schoolTime?.formattedHM {
                        detailRow(title: "Godzina", value: time, icon: "clock")
                    }

                    detailRow(title: "Okres", value: "Okres \(rec.semester)", icon: "calendar.badge.clock")
                    detailRow(
                        title: "Wliczana do statystyk",
                        value: rec.isCounted ? "Tak" : "Nie",
                        icon: "chart.bar"
                    )
                }

                if let topic = rec.lessonTopic, !topic.isEmpty {
                    Section("Temat lekcji") {
                        Text(topic)
                            .font(.body)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Szczegóły frekwencji")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zamknij") { dismiss() }
                }
            }
            .onAppear {
                markAsSeenIfNeeded()
            }
        }
    }

    private func detailRow(title: String, value: String, icon: String) -> some View {
        HStack {
            Label(title, systemImage: icon)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
        }
    }

    private func markAsSeenIfNeeded() {
        guard !attendance.seen else { return }
        try? appState.attendanceRepo.markSeen(
            profileId: attendance.attendance.profileId,
            attendanceId: attendance.attendance.id
        )
        appState.refreshBadges()
        appState.notifyDataChanged()
    }
}
