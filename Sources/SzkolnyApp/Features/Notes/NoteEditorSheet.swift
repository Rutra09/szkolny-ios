// szkolny-ios/Sources/SzkolnyApp/Features/Notes/NoteEditorSheet.swift

import PhotosUI
import SwiftUI
import SzkolnyCore
import UniformTypeIdentifiers

private struct PreviewableAttachmentURL: Identifiable {
    let id = UUID()
    let url: URL
    let title: String
}

public struct NoteEditorSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    private let existingNote: NoteRecord?

    @State private var draftNoteId: Int64
    @State private var topic: String
    @State private var bodyText: String
    @State private var selectedColor: Int64?
    @State private var ownerType: NoteRecord.OwnerType
    @State private var attachments: [NoteAttachment]
    @State private var newlyImportedIDs: Set<String> = []
    @State private var removedExistingAttachments: [NoteAttachment] = []

    @State private var showFileImporter = false
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var isImportingAttachments = false
    @State private var importErrorMessage: String?
    @State private var previewItem: PreviewableAttachmentURL?

    public init(note: NoteRecord? = nil) {
        self.existingNote = note
        let resolvedId = note?.id ?? Int64(Date().timeIntervalSince1970 * 1000)
        _draftNoteId = State(initialValue: resolvedId)
        _topic = State(initialValue: note?.topic ?? "")
        _bodyText = State(initialValue: note?.body ?? "")
        _selectedColor = State(initialValue: note?.color ?? NoteRecord.palette.first?.hex)
        _ownerType = State(initialValue: note?.ownerType ?? .none)
        _attachments = State(initialValue: note?.attachments ?? [])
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
                            .frame(minHeight: 130)
                    }
                }

                Section {
                    if !attachments.isEmpty {
                        ForEach(attachments) { attachment in
                            attachmentRow(attachment)
                        }
                    }

                    Button {
                        showFileImporter = true
                    } label: {
                        Label("Dodaj plik (PDF, dokument, inny)", systemImage: "doc.badge.plus")
                    }

                    PhotosPicker(
                        selection: $selectedPhotoItems,
                        maxSelectionCount: 5,
                        matching: .images
                    ) {
                        Label("Dodaj zdjęcie z galerii", systemImage: "photo.badge.plus")
                    }

                    if isImportingAttachments {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Importowanie załącznika...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Załączniki (\(attachments.count))")
                } footer: {
                    Text("Pliki i zdjęcia są zapisywane lokalnie przy notatce i można je otworzyć w podglądzie lub udostępnić.")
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
                        cleanupUnsavedImports()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zapisz") {
                        save()
                    }
                    .disabled(
                        topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                        bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                        attachments.isEmpty
                    )
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.item],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case .success(let urls):
                    importPickedFiles(urls)
                case .failure(let error):
                    importErrorMessage = error.localizedDescription
                }
            }
            .onChange(of: selectedPhotoItems) { _, items in
                guard !items.isEmpty else { return }
                Task {
                    await importPickedPhotos(items)
                }
            }
            .sheet(item: $previewItem) { item in
                QuickLookPreviewSheet(fileURL: item.url, title: item.title)
            }
            .alert("Błąd załącznika", isPresented: Binding(
                get: { importErrorMessage != nil },
                set: { if !$0 { importErrorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(importErrorMessage ?? "")
            }
        }
    }

    private func attachmentRow(_ attachment: NoteAttachment) -> some View {
        let fileURL = NoteAttachmentStorage.fileURL(for: attachment)
        return HStack(spacing: 12) {
            IconBadgeView(
                systemImage: iconName(for: attachment),
                color: attachment.isImage ? .pink : .blue,
                size: 32
            )

            Button {
                previewItem = PreviewableAttachmentURL(url: fileURL, title: attachment.fileName)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(attachment.fileName)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(NoteAttachmentStorage.formattedByteSize(attachment.fileSizeBytes))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            ShareLink(item: fileURL) {
                Image(systemName: "square.and.arrow.up")
                    .font(.subheadline)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Udostępnij \(attachment.fileName)")

            Button(role: .destructive) {
                removeAttachment(attachment)
            } label: {
                Image(systemName: "trash")
                    .font(.subheadline)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Usuń \(attachment.fileName)")
        }
        .padding(.vertical, 2)
    }

    private func iconName(for attachment: NoteAttachment) -> String {
        if attachment.isImage { return "photo.fill" }
        switch attachment.fileExtension {
        case "pdf": return "doc.richtext.fill"
        case "zip", "rar", "7z": return "doc.zipper"
        case "doc", "docx", "txt", "md": return "doc.text.fill"
        case "xls", "xlsx", "csv": return "tablecells.fill"
        default: return "paperclip"
        }
    }

    private func importPickedFiles(_ urls: [URL]) {
        guard let profileId = existingNote?.profileId ?? appState.activeProfile?.id else { return }
        isImportingAttachments = true
        defer { isImportingAttachments = false }

        for url in urls {
            do {
                let imported = try NoteAttachmentStorage.importFile(
                    from: url,
                    profileId: profileId,
                    noteId: draftNoteId
                )
                attachments.append(imported)
                newlyImportedIDs.insert(imported.id)
            } catch {
                importErrorMessage = "Nie udało się dodać pliku \(url.lastPathComponent): \(error.localizedDescription)"
            }
        }
    }

    @MainActor
    private func importPickedPhotos(_ items: [PhotosPickerItem]) async {
        guard let profileId = existingNote?.profileId ?? appState.activeProfile?.id else { return }
        isImportingAttachments = true
        defer {
            isImportingAttachments = false
            selectedPhotoItems = []
        }

        for (idx, item) in items.enumerated() {
            do {
                if let data = try await item.loadTransferable(type: Data.self) {
                    let timestamp = Int(Date().timeIntervalSince1970)
                    let fileName = "zdjecie_\(timestamp)_\(idx + 1).jpg"
                    let imported = try NoteAttachmentStorage.importData(
                        data,
                        fileName: fileName,
                        mimeType: "image/jpeg",
                        profileId: profileId,
                        noteId: draftNoteId
                    )
                    attachments.append(imported)
                    newlyImportedIDs.insert(imported.id)
                }
            } catch {
                importErrorMessage = "Nie udało się wczytać zdjęcia: \(error.localizedDescription)"
            }
        }
    }

    private func removeAttachment(_ attachment: NoteAttachment) {
        attachments.removeAll { $0.id == attachment.id }
        if newlyImportedIDs.remove(attachment.id) != nil {
            NoteAttachmentStorage.deleteAttachment(attachment)
        } else {
            removedExistingAttachments.append(attachment)
        }
    }

    private func cleanupUnsavedImports() {
        let unsaved = attachments.filter { newlyImportedIDs.contains($0.id) }
        NoteAttachmentStorage.deleteAttachments(unsaved)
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
        NoteAttachmentStorage.deleteAttachments(removedExistingAttachments)
        let cleanedTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        let record = NoteRecord(
            profileId: profileId,
            id: draftNoteId,
            ownerType: ownerType,
            ownerId: existingNote?.ownerId,
            replacesOriginal: existingNote?.replacesOriginal ?? false,
            topic: cleanedTopic.isEmpty ? nil : cleanedTopic,
            body: bodyText.trimmingCharacters(in: .whitespacesAndNewlines),
            color: selectedColor,
            addedDate: existingNote?.addedDate ?? Int64(Date().timeIntervalSince1970 * 1000),
            attachments: attachments
        )
        try? appState.userContentRepo.saveNote(record)
        appState.notifyDataChanged()
        dismiss()
    }
}
