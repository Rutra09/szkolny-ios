// szkolny-ios/Sources/SzkolnyApp/Features/Agenda/EventDetailSheet.swift

import SwiftUI
import SzkolnyCore

public struct EventDetailSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    public let event: EventFull

    @State private var isDone: Bool
    @State private var showDeleteConfirm = false

    public init(event: EventFull) {
        self.event = event
        _isDone = State(initialValue: event.event.isDone)
    }

    public var body: some View {
        let ev = event.event
        let typeColor = Color(argbHex: event.typeColor)

        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(event.typeName)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(typeColor.opacity(0.16), in: Capsule())
                                .foregroundStyle(typeColor)

                            if ev.addedManually {
                                Text("Dodane ręcznie")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.purple.opacity(0.15), in: Capsule())
                                    .foregroundStyle(.purple)
                            }
                            Spacer()
                        }

                        if !event.subjectName.isEmpty {
                            Text(event.subjectName)
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }

                        Text(ev.topic)
                            .font(.title3.weight(.semibold))
                            .strikethrough(isDone)
                    }
                    .padding(.vertical, 4)
                }

                Section("Szczegóły") {
                    detailRow(
                        title: "Data",
                        value: "\(ev.schoolDate.weekdayNamePL), \(ev.schoolDate.formattedPL)",
                        icon: "calendar"
                    )
                    if let time = ev.schoolTime?.formattedHM {
                        detailRow(title: "Godzina", value: time, icon: "clock")
                    }
                    if !event.teacherName.isEmpty {
                        detailRow(title: "Nauczyciel", value: event.teacherName, icon: "person")
                    }
                    if !event.teamName.isEmpty {
                        detailRow(title: "Grupa / klasa", value: event.teamName, icon: "person.3")
                    }
                }

                if let bodyHTML = ev.homeworkBody, !bodyHTML.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Section("Opis") {
                        HTMLTextView(html: bodyHTML)
                            .padding(.vertical, 4)
                    }
                }

                Section {
                    Toggle(isOn: Binding(
                        get: { isDone },
                        set: { newValue in
                            toggleDone(newValue)
                        }
                    )) {
                        Label("Oznacz jako ukończone", systemImage: "checkmark.circle")
                    }
                }

                if ev.addedManually {
                    Section {
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Label("Usuń wydarzenie", systemImage: "trash")
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Szczegóły wydarzenia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zamknij") { dismiss() }
                }
            }
            .confirmationDialog(
                "Usunąć to wydarzenie z terminarza?",
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("Usuń", role: .destructive) {
                    deleteManualEvent()
                }
                Button("Anuluj", role: .cancel) {}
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

    private func toggleDone(_ newValue: Bool) {
        isDone = newValue
        try? appState.agendaRepo.setHomeworkDone(
            profileId: event.event.profileId,
            eventId: event.event.id,
            done: newValue
        )
        appState.notifyDataChanged()
    }

    private func deleteManualEvent() {
        try? appState.agendaRepo.deleteManualEvent(
            profileId: event.event.profileId,
            eventId: event.event.id
        )
        appState.notifyDataChanged()
        dismiss()
    }

    private func markAsSeenIfNeeded() {
        guard !event.seen else { return }
        try? appState.agendaRepo.markSeen(
            profileId: event.event.profileId,
            eventId: event.event.id,
            isHomework: event.event.isHomework
        )
        appState.refreshBadges()
        appState.notifyDataChanged()
    }
}
