// szkolny-ios/Sources/SzkolnyApp/Features/Homework/HomeworkDetailSheet.swift

import SwiftUI
import SzkolnyCore

public struct HomeworkDetailSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    public let event: EventFull

    @State private var currentEvent: EventFull
    @State private var isLoadingDetails = false
    @State private var downloadingAttachmentId: Int64?
    @State private var downloadedFiles: [Int64: URL] = [:]
    @State private var downloadError: String?

    public init(event: EventFull) {
        self.event = event
        _currentEvent = State(initialValue: event)
    }

    public var body: some View {
        let ev = currentEvent.event
        let accent = AppTheme.accentColor(for: appState.settings.colorTheme)

        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(currentEvent.typeName)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color(argbHex: currentEvent.typeColor).opacity(0.16), in: Capsule())
                                .foregroundStyle(Color(argbHex: currentEvent.typeColor))
                            Spacer()
                            Button {
                                toggleDone()
                            } label: {
                                Label(
                                    ev.isDone ? "Wykonane" : "Oznacz jako wykonane",
                                    systemImage: ev.isDone ? "checkmark.circle.fill" : "circle"
                                )
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(ev.isDone ? accent : .secondary)
                            }
                            .buttonStyle(.plain)
                        }

                        if !currentEvent.subjectName.isEmpty {
                            Text(currentEvent.subjectName)
                                .font(.title3.bold())
                        }

                        Text(ev.topic)
                            .font(.body)
                    }
                    .padding(.vertical, 4)
                }

                Section("Szczegóły") {
                    detailRow(
                        title: "Termin oddania",
                        value: "\(ev.schoolDate.weekdayNamePL), \(ev.schoolDate.formattedPL)",
                        icon: "calendar"
                    )
                    if let time = ev.schoolTime?.formattedHM {
                        detailRow(title: "Godzina", value: time, icon: "clock")
                    }
                    if !currentEvent.teacherName.isEmpty {
                        detailRow(title: "Nauczyciel", value: currentEvent.teacherName, icon: "person")
                    }
                    if !currentEvent.teamName.isEmpty {
                        detailRow(title: "Grupa / klasa", value: currentEvent.teamName, icon: "person.3")
                    }
                }

                Section("Treść zadania") {
                    if isLoadingDetails {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Pobieranie pełnej treści zadania z Synergii...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6)
                    } else if let bodyHTML = ev.homeworkBody, !bodyHTML.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        HTMLTextView(html: bodyHTML)
                            .padding(.vertical, 4)
                    } else {
                        Text(ev.topic)
                            .font(.body)
                    }
                }

                if !ev.attachments.isEmpty {
                    Section("Załączniki (\(ev.attachments.count))") {
                        ForEach(ev.attachments) { attachment in
                            HStack(spacing: 12) {
                                Image(systemName: "doc.fill")
                                    .foregroundStyle(accent)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(attachment.name)
                                        .font(.subheadline.weight(.medium))
                                        .lineLimit(2)
                                    if attachment.size > 0 {
                                        Text(ByteCountFormatter.string(fromByteCount: attachment.size, countStyle: .file))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }

                                Spacer()

                                if let localURL = downloadedFiles[attachment.id] {
                                    ShareLink(item: localURL) {
                                        Label("Udostępnij", systemImage: "square.and.arrow.up")
                                            .font(.caption.weight(.semibold))
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(accent)
                                } else if downloadingAttachmentId == attachment.id {
                                    ProgressView()
                                } else {
                                    Button {
                                        Task {
                                            await downloadAttachment(attachment)
                                        }
                                    } label: {
                                        Label("Pobierz", systemImage: "arrow.down.circle")
                                            .font(.caption.weight(.semibold))
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(accent)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                if let downloadError {
                    Section {
                        Label(downloadError, systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Zadanie domowe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zamknij") { dismiss() }
                }
            }
            .task {
                markAsSeenIfNeeded()
                if !currentEvent.event.isDownloaded {
                    isLoadingDetails = true
                    currentEvent = await appState.loadHomeworkDetails(currentEvent)
                    isLoadingDetails = false
                }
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

    private func toggleDone() {
        let newState = !currentEvent.event.isDone
        try? appState.agendaRepo.setHomeworkDone(
            profileId: currentEvent.event.profileId,
            eventId: currentEvent.event.id,
            done: newState
        )
        currentEvent.event.isDone = newState
        appState.notifyDataChanged()
    }

    private func downloadAttachment(_ attachment: AttachmentInfo) async {
        downloadingAttachmentId = attachment.id
        downloadError = nil
        let url = await appState.downloadHomeworkAttachment(event: currentEvent, attachment: attachment)
        downloadingAttachmentId = nil
        if let url {
            downloadedFiles[attachment.id] = url
        } else {
            downloadError = "Nie udało się pobrać załącznika „\(attachment.name)”."
        }
    }

    private func markAsSeenIfNeeded() {
        guard !currentEvent.seen else { return }
        try? appState.agendaRepo.markSeen(
            profileId: currentEvent.event.profileId,
            eventId: currentEvent.event.id,
            isHomework: true
        )
        currentEvent.seen = true
        appState.refreshBadges()
        appState.notifyDataChanged()
    }
}
