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
    @Environment(\.colorScheme) private var colorScheme

    @State private var notes: [NoteRecord] = []
    @State private var showNewNoteSheet: Bool = false
    @State private var editingNote: NoteRecord?
    @State private var previewAttachment: NoteAttachmentPreviewTarget?

    public init() {}

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        ZStack(alignment: .bottomTrailing) {
            Group {
                if notes.isEmpty {
                    EmptyStateView(
                        systemImage: "note.text",
                        title: "Brak notatek",
                        subtitle: "Dodaj własną notatkę z tekstem, zdjęciem lub dowolnym plikiem PDF/DOCX."
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(notes) { note in
                                szkolnyNoteRow(note, palette: palette)
                                Divider()
                                    .overlay(palette.outlineVariant.opacity(0.45))
                            }
                        }
                        .padding(.bottom, 88)
                    }
                }
            }
            .background(palette.background)

            SzkolnyFAB(
                systemImage: "plus",
                accessibilityLabel: "Dodaj notatkę"
            ) {
                showNewNoteSheet = true
            }
            .padding(.trailing, 16)
            .padding(.bottom, 16)
        }
        .navigationTitle("Notatki")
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

    /// Exact SwiftUI port of `szkolny-android/res/layout/note_list_item.xml`.
    private func szkolnyNoteRow(_ note: NoteRecord, palette: SzkolnyPalette) -> some View {
        let stripColor: Color = note.color.map { Color(argbHex64: $0) } ?? palette.primary
        let attachments = note.attachments

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(stripColor)
                    .frame(width: 4)

                VStack(alignment: .leading, spacing: 4) {
                    Text((note.topic?.isEmpty == false) ? (note.topic ?? "") : (note.body.isEmpty ? "Bez tytułu" : note.body))
                        .font(.body)
                        .foregroundStyle(palette.onSurface)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if let topic = note.topic, !topic.isEmpty, !note.body.isEmpty {
                        Text(note.body)
                            .font(.subheadline)
                            .foregroundStyle(palette.onSurfaceVariant)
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
                                            .background(palette.secondaryContainer, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                            .foregroundStyle(palette.onSecondaryContainer)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    Text("\(ownerTypeLabel(note.ownerType)) • \(SchoolDate.formatTimestampPL(note.addedDate))")
                        .font(.caption)
                        .foregroundStyle(palette.onSurfaceVariant)
                }

                VStack(spacing: 6) {
                    Button {
                        editingNote = note
                    } label: {
                        Image(systemName: "pencil")
                            .font(.subheadline)
                            .foregroundStyle(palette.onSecondaryContainer)
                            .frame(width: 34, height: 34)
                            .background(palette.secondaryContainer, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Edytuj notatkę")

                    Button(role: .destructive) {
                        deleteNote(note)
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption)
                            .foregroundStyle(palette.error)
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Usuń notatkę")
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(stripColor.opacity(0.05))
        .contentShape(Rectangle())
        .onTapGesture {
            editingNote = note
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

    private func reloadNotes() {
        guard let profileId = appState.activeProfile?.id else {
            notes = []
            return
        }
        notes = (try? appState.userContentRepo.notes(profileId: profileId)) ?? []
    }

    private func deleteNote(_ note: NoteRecord) {
        NoteAttachmentStorage.deleteAttachments(note.attachments)
        try? appState.userContentRepo.deleteNote(id: note.id)
        reloadNotes()
        appState.notifyDataChanged()
    }
}
