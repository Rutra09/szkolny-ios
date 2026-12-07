// szkolny-ios/Sources/SzkolnyApp/Features/Notes/NotesView.swift

import SwiftUI
import SzkolnyCore

private struct NoteAttachmentPreviewTarget: Identifiable {
    let id = UUID()
    let url: URL
    let title: String
}

public struct NotesView: View {
    @Environment(AppState.self) private var appState

    @State private var notes: [NoteRecord] = []
    @State private var showNewNoteSheet: Bool = false
    @State private var editingNote: NoteRecord?
    @State private var previewAttachment: NoteAttachmentPreviewTarget?

    public init() {}

    public var body: some View {
        Group {
            if notes.isEmpty {
                EmptyStateView(
                    systemImage: "note.text",
                    title: "Brak notatek",
                    subtitle: "Dodaj własną notatkę z tekstem, zdjęciem lub dowolnym plikiem PDF/DOCX."
                )
            } else {
                List {
                    ForEach(notes) { note in
                        Button {
                            editingNote = note
                        } label: {
                            noteRow(note)
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete(perform: deleteNotes)
                }
                .listStyle(.insetGrouped)
            }
        }
        .background(AppTheme.pageBackground)
        .navigationTitle("Notatki")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showNewNoteSheet = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Dodaj notatkę")
            }
        }
        .sheet(isPresented: $showNewNoteSheet) {
            NoteEditorSheet()
        }
        .sheet(item: $editingNote) { note in
            NoteEditorSheet(note: note)
        }
        .sheet(item: $previewAttachment) { item in
            QuickLookPreviewSheet(fileURL: item.url, title: item.title)
        }
        .onAppear {
            reloadNotes()
        }
        .onChange(of: appState.dataVersion) { _, _ in
            reloadNotes()
        }
        .onChange(of: appState.activeProfile?.id) { _, _ in
            reloadNotes()
        }
    }

    private func noteRow(_ note: NoteRecord) -> some View {
        let stripColor: Color = note.color.map { Color(argbHex64: $0) }
            ?? AppTheme.accentColor(for: appState.settings.colorTheme)
        let attachments = note.attachments

        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(stripColor)
                .frame(width: 5)

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text((note.topic?.isEmpty == false) ? (note.topic ?? "") : "Bez tytułu")
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Spacer()

                    Text(ownerTypeLabel(note.ownerType))
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(stripColor.opacity(0.15), in: Capsule())
                        .foregroundStyle(stripColor)
                }

                if !note.body.isEmpty {
                    Text(note.body)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }

                if !attachments.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(attachments.prefix(4)) { att in
                                Button {
                                    previewAttachment = NoteAttachmentPreviewTarget(
                                        url: NoteAttachmentStorage.fileURL(for: att),
                                        title: att.fileName
                                    )
                                } label: {
                                    Label(att.fileName, systemImage: att.isImage ? "photo" : "paperclip")
                                        .font(.caption2.weight(.medium))
                                        .lineLimit(1)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color(uiColor: .tertiarySystemGroupedBackground), in: Capsule())
                                        .foregroundStyle(.primary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                Text(SchoolDate.formatTimestampPL(note.addedDate))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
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

    private func reloadNotes() {
        guard let profileId = appState.activeProfile?.id else {
            notes = []
            return
        }
        notes = (try? appState.userContentRepo.notes(profileId: profileId)) ?? []
    }

    private func deleteNotes(at offsets: IndexSet) {
        for idx in offsets {
            let note = notes[idx]
            NoteAttachmentStorage.deleteAttachments(note.attachments)
            try? appState.userContentRepo.deleteNote(id: note.id)
        }
        reloadNotes()
        appState.notifyDataChanged()
    }
}
