// szkolny-ios/Sources/SzkolnyApp/Features/Notes/NoteEditorSheet.swift

import SwiftUI
import SzkolnyCore

public struct NoteEditorSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    private let existingNote: NoteRecord?

    @State private var topic: String
    @State private var bodyText: String
    @State private var selectedColor: Int64?
    @State private var ownerType: NoteRecord.OwnerType

    public init(note: NoteRecord? = nil) {
        self.existingNote = note
        _topic = State(initialValue: note?.topic ?? "")
        _bodyText = State(initialValue: note?.body ?? "")
        _selectedColor = State(initialValue: note?.color ?? NoteRecord.palette.first?.hex)
        _ownerType = State(initialValue: note?.ownerType ?? .none)
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Temat") {
                    TextField("Tytuł notatki (opcjonalnie)", text: $topic)
                }

                Section("Treść") {
                    ZStack(alignment: .topLeading) {
                        if bodyText.isEmpty {
                            Text("Wpisz treść notatki...")
                                .foregroundStyle(.tertiary)
                                .padding(.top, 8)
                                .padding(.leading, 4)
                        }
                        TextEditor(text: $bodyText)
                            .frame(minHeight: 150)
                    }
                }

                Section("Kolor") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 40), spacing: 12)], spacing: 12) {
                        ForEach(NoteRecord.palette, id: \.hex) { item in
                            Button {
                                selectedColor = item.hex
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(Color(argbHex64: item.hex))
                                        .frame(width: 34, height: 34)
                                    if selectedColor == item.hex {
                                        Image(systemName: "checkmark")
                                            .font(.caption.bold())
                                            .foregroundStyle(.white)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(item.name)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Powiązanie") {
                    Picker("Kategoria", selection: $ownerType) {
                        ForEach(NoteRecord.OwnerType.allCases, id: \.self) { type in
                            Text(ownerTypeLabel(type)).tag(type)
                        }
                    }
                }
            }
            .navigationTitle(existingNote == nil ? "Nowa notatka" : "Edytuj notatkę")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zapisz") {
                        save()
                    }
                    .disabled(
                        topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                        bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    )
                }
            }
        }
    }

    private func ownerTypeLabel(_ type: NoteRecord.OwnerType) -> String {
        switch type {
        case .none: return "Ogólna"
        case .event: return "Wydarzenie"
        case .day: return "Dzień"
        case .lesson: return "Lekcja"
        case .message: return "Wiadomość"
        case .eventSubject: return "Przedmiot wydarzenia"
        case .lessonSubject: return "Przedmiot lekcji"
        case .grade: return "Ocena"
        case .attendance: return "Frekwencja"
        case .behavior: return "Zachowanie"
        case .announcement: return "Ogłoszenie"
        }
    }

    private func save() {
        guard let profileId = existingNote?.profileId ?? appState.activeProfile?.id else {
            dismiss()
            return
        }
        let cleanedTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        let record = NoteRecord(
            profileId: profileId,
            id: existingNote?.id ?? Int64(Date().timeIntervalSince1970 * 1000),
            ownerType: ownerType,
            ownerId: existingNote?.ownerId,
            replacesOriginal: existingNote?.replacesOriginal ?? false,
            topic: cleanedTopic.isEmpty ? nil : cleanedTopic,
            body: bodyText.trimmingCharacters(in: .whitespacesAndNewlines),
            color: selectedColor,
            addedDate: existingNote?.addedDate ?? Int64(Date().timeIntervalSince1970 * 1000)
        )
        try? appState.userContentRepo.saveNote(record)
        appState.notifyDataChanged()
        dismiss()
    }
}
