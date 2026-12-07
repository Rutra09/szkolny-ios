// szkolny-ios/Sources/SzkolnyApp/Features/Timetable/ManualLessonEditorSheet.swift

import SwiftUI
import SzkolnyCore

public struct ManualLessonEditorSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    private enum EntryMode: Int, CaseIterable, Identifiable {
        case addLesson = 0
        case cancelLesson = 1
        case removeSlot = 5

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .addLesson: return "Dodaj lekcję"
            case .cancelLesson: return "Oznacz jako odwołaną"
            case .removeSlot: return "Ukryj lekcję z planu"
            }
        }
    }

    private enum RepeatMode: Int, CaseIterable, Identifiable {
        case once = 1
        case weekly = 0

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .once: return "Jednorazowo"
            case .weekly: return "Co tydzień"
            }
        }
    }

    public let defaultDate: SchoolDate

    @State private var entryMode: EntryMode = .addLesson
    @State private var repeatMode: RepeatMode = .once
    @State private var selectedDate: Date
    @State private var lessonNumber: Int = 1
    @State private var startTimeDate: Date
    @State private var endTimeDate: Date
    @State private var selectedSubjectId: Int64?
    @State private var selectedTeacherId: Int64?
    @State private var classroom: String = ""

    @State private var subjects: [SubjectRecord] = []
    @State private var teachers: [TeacherRecord] = []
    @State private var lessonRanges: [LessonRangeRecord] = []

    public init(defaultDate: SchoolDate = .today()) {
        self.defaultDate = defaultDate
        _selectedDate = State(initialValue: defaultDate.asDate)
        let cal = SchoolDate.polishCalendar
        let base = defaultDate.asDate
        _startTimeDate = State(initialValue: cal.date(bySettingHour: 8, minute: 0, second: 0, of: base) ?? base)
        _endTimeDate = State(initialValue: cal.date(bySettingHour: 8, minute: 45, second: 0, of: base) ?? base)
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Rodzaj wpisu") {
                    Picker("Akcja", selection: $entryMode) {
                        ForEach(EntryMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }

                    Picker("Powtarzanie", selection: $repeatMode) {
                        ForEach(RepeatMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Termin i godzina") {
                    DatePicker(
                        repeatMode == .once ? "Data" : "Dzień tygodnia (wybierz datę)",
                        selection: $selectedDate,
                        displayedComponents: .date
                    )

                    Stepper("Numer lekcji: \(lessonNumber)", value: $lessonNumber, in: 0...15)
                        .onChange(of: lessonNumber) { _, newValue in
                            applyLessonRangeIfAvailable(number: newValue)
                        }

                    DatePicker("Początek", selection: $startTimeDate, displayedComponents: .hourAndMinute)

                    if entryMode != .removeSlot {
                        DatePicker("Koniec", selection: $endTimeDate, displayedComponents: .hourAndMinute)
                    }
                }

                if entryMode != .removeSlot {
                    Section("Szczegóły lekcji") {
                        Picker("Przedmiot", selection: $selectedSubjectId) {
                            Text("Własna lekcja").tag(Int64?.none)
                            ForEach(subjects) { subject in
                                Text(subject.longName).tag(Optional(subject.id))
                            }
                        }

                        Picker("Nauczyciel", selection: $selectedTeacherId) {
                            Text("Brak").tag(Int64?.none)
                            ForEach(teachers.filter { $0.isTeacher }) { teacher in
                                Text(teacher.fullName).tag(Optional(teacher.id))
                            }
                        }

                        TextField("Sala lekcyjna (np. 24)", text: $classroom)
                    }
                }
            }
            .navigationTitle("Nowy wpis w planie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zapisz") {
                        saveEntry()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                loadMetadata()
            }
        }
    }

    private func loadMetadata() {
        guard let profile = appState.activeProfile else { return }
        subjects = (try? appState.gradeRepo.subjects(profileId: profile.id)) ?? []
        teachers = (try? appState.schoolMetaRepo.teachers(profileId: profile.id)) ?? []
        lessonRanges = (try? appState.timetableRepo.lessonRanges(profileId: profile.id)) ?? []
        applyLessonRangeIfAvailable(number: lessonNumber)
    }

    private func applyLessonRangeIfAvailable(number: Int) {
        guard let range = lessonRanges.first(where: { $0.lessonNumber == number }) else { return }
        let cal = SchoolDate.polishCalendar
        let base = selectedDate
        if let start = cal.date(bySettingHour: range.start.hour, minute: range.start.minute, second: 0, of: base) {
            startTimeDate = start
        }
        if let end = cal.date(bySettingHour: range.end.hour, minute: range.end.minute, second: 0, of: base) {
            endTimeDate = end
        }
    }

    private func saveEntry() {
        guard let profile = appState.activeProfile else { return }
        let schoolDate = SchoolDate.from(date: selectedDate)
        let startComps = SchoolDate.polishCalendar.dateComponents([.hour, .minute], from: startTimeDate)
        let endComps = SchoolDate.polishCalendar.dateComponents([.hour, .minute], from: endTimeDate)
        let startTime = SchoolTime(hour: startComps.hour ?? 8, minute: startComps.minute ?? 0)
        let endTime = SchoolTime(hour: endComps.hour ?? 8, minute: endComps.minute ?? 45)
        let trimmedRoom = classroom.trimmingCharacters(in: .whitespacesAndNewlines)

        let entry = TimetableManualRecord(
            profileId: profile.id,
            type: entryMode.rawValue,
            repeatBy: repeatMode.rawValue,
            date: repeatMode == .once ? schoolDate.value : nil,
            weekDay: repeatMode == .weekly ? schoolDate.weekdayIndex : nil,
            lessonNumber: lessonNumber,
            startTime: startTime.value,
            endTime: entryMode == .removeSlot ? nil : endTime.value,
            subjectId: entryMode == .removeSlot ? nil : selectedSubjectId,
            teacherId: entryMode == .removeSlot ? nil : selectedTeacherId,
            teamId: nil,
            classroom: (entryMode == .removeSlot || trimmedRoom.isEmpty) ? nil : trimmedRoom
        )

        try? appState.timetableRepo.saveManualEntry(entry)
        appState.notifyDataChanged()
        dismiss()
    }
}
