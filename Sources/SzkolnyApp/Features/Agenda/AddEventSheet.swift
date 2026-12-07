// szkolny-ios/Sources/SzkolnyApp/Features/Agenda/AddEventSheet.swift

import SwiftUI
import SzkolnyCore

public struct AddEventSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    public let defaultDate: SchoolDate

    @State private var selectedDate: Date
    @State private var includeTime = false
    @State private var selectedTime: Date
    @State private var selectedSubjectId: Int64 = -1
    @State private var selectedTypeId: Int64 = EventRecord.typeDefault
    @State private var topic: String = ""

    @State private var subjects: [SubjectRecord] = []
    @State private var eventTypes: [EventTypeRecord] = []

    private let fallbackTypeIds: [Int64] = [
        EventRecord.typeExam,
        EventRecord.typeShortQuiz,
        EventRecord.typeHomework,
        EventRecord.typeEssay,
        EventRecord.typeProject,
        EventRecord.typeReading,
        EventRecord.typeClassEvent,
        EventRecord.typeInformation,
        EventRecord.typeDefault
    ]

    public init(defaultDate: SchoolDate = .today()) {
        self.defaultDate = defaultDate
        _selectedDate = State(initialValue: defaultDate.asDate)
        let cal = SchoolDate.polishCalendar
        let base = defaultDate.asDate
        _selectedTime = State(initialValue: cal.date(bySettingHour: 8, minute: 0, second: 0, of: base) ?? base)
    }

    public var body: some View {
        let availableTypes = resolvedEventTypes()

        NavigationStack {
            Form {
                Section("Termin") {
                    DatePicker("Data", selection: $selectedDate, displayedComponents: .date)
                    Toggle("Określ godzinę", isOn: $includeTime)
                    if includeTime {
                        DatePicker("Godzina", selection: $selectedTime, displayedComponents: .hourAndMinute)
                    }
                }

                Section("Kategoria i przedmiot") {
                    Picker("Typ wydarzenia", selection: $selectedTypeId) {
                        ForEach(availableTypes, id: \.id) { entry in
                            Text(entry.name).tag(entry.id)
                        }
                    }

                    Picker("Przedmiot", selection: $selectedSubjectId) {
                        Text("Brak / ogólne").tag(Int64(-1))
                        ForEach(subjects) { subject in
                            Text(subject.longName).tag(subject.id)
                        }
                    }
                }

                Section("Temat / opis") {
                    TextField("Wpisz treść wydarzenia...", text: $topic, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Nowe wydarzenie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zapisz") {
                        saveEvent()
                    }
                    .fontWeight(.semibold)
                    .disabled(topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                loadMetadata()
            }
        }
    }

    private func resolvedEventTypes() -> [(id: Int64, name: String, color: Int)] {
        if !eventTypes.isEmpty {
            return eventTypes.map { ($0.id, $0.name, $0.color) }
        }
        return fallbackTypeIds.map { typeId in
            let meta = AgendaRepository.defaultEventTypeMeta(typeId)
            return (typeId, meta.name, meta.color)
        }
    }

    private func loadMetadata() {
        guard let profile = appState.activeProfile else { return }
        subjects = (try? appState.gradeRepo.subjects(profileId: profile.id)) ?? []
        eventTypes = (try? appState.agendaRepo.eventTypes(profileId: profile.id)) ?? []
        if let first = eventTypes.first, !eventTypes.contains(where: { $0.id == selectedTypeId }) {
            selectedTypeId = first.id
        }
    }

    private func saveEvent() {
        guard let profile = appState.activeProfile else { return }
        let trimmedTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTopic.isEmpty else { return }

        let schoolDate = SchoolDate.from(date: selectedDate)
        let schoolTime: SchoolTime? = {
            guard includeTime else { return nil }
            let comps = SchoolDate.polishCalendar.dateComponents([.hour, .minute], from: selectedTime)
            return SchoolTime(hour: comps.hour ?? 8, minute: comps.minute ?? 0)
        }()

        let typeColor = resolvedEventTypes().first { $0.id == selectedTypeId }?.color
            ?? AgendaRepository.defaultEventTypeMeta(selectedTypeId).color

        let uniqueManualId = -Int64(Date().timeIntervalSince1970 * 1000)
        let record = EventRecord(
            profileId: profile.id,
            id: uniqueManualId,
            date: schoolDate,
            time: schoolTime,
            topic: trimmedTopic,
            color: typeColor,
            type: selectedTypeId,
            teacherId: -1,
            subjectId: selectedSubjectId,
            teamId: -1,
            addedManually: true,
            isDone: false,
            isDownloaded: true,
            keep: true
        )

        try? appState.agendaRepo.saveEvent(record)
        appState.notifyDataChanged()
        dismiss()
    }
}
