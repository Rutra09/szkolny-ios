// szkolny-ios/Sources/SzkolnyApp/Features/Messages/MessageDetailView.swift

import SwiftUI
import SzkolnyCore

public struct MessageDetailView: View {
    @Environment(AppState.self) private var appState

    @State private var currentMessage: MessageFull
    @State private var isLoadingBody: Bool = false
    @State private var downloadedURLs: [Int64: URL] = [:]
    @State private var downloadingAttachmentId: Int64?
    @State private var downloadError: String?
    @State private var showReplySheet: Bool = false
    @State private var showForwardSheet: Bool = false
    @State private var replyRecipients: [TeacherRecord] = []

    public init(message: MessageFull) {
        _currentMessage = State(initialValue: message)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                headerCard
                recipientsCard
                bodyCard
                if !currentMessage.message.attachments.isEmpty {
                    attachmentsCard
                }
            }
            .padding()
        }
        .navigationTitle("Wiadomość")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    toggleStar()
                } label: {
                    Image(systemName: currentMessage.message.isStarred ? "star.fill" : "star")
                        .foregroundStyle(currentMessage.message.isStarred ? .yellow : .primary)
                }
                .accessibilityLabel("Oznacz gwiazdką")

                Menu {
                    Button {
                        prepareReplyAndOpen()
                    } label: {
                        Label("Odpowiedz", systemImage: "arrowshape.turn.up.left")
                    }

                    Button {
                        showForwardSheet = true
                    } label: {
                        Label("Przekaż dalej", systemImage: "arrowshape.turn.up.right")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            actionBar
        }
        .sheet(isPresented: $showReplySheet) {
            MessageComposeView(
                initialRecipients: replyRecipients,
                initialSubject: replySubject,
                initialBody: quotedBody
            )
        }
        .sheet(isPresented: $showForwardSheet) {
            MessageComposeView(
                initialRecipients: [],
                initialSubject: forwardSubject,
                initialBody: quotedBody
            )
        }
        .alert("Błąd pobierania", isPresented: Binding(
            get: { downloadError != nil },
            set: { if !$0 { downloadError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(downloadError ?? "")
        }
        .task {
            await loadDetailsIfNeeded()
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(currentMessage.message.subject.isEmpty ? "(Bez tematu)" : currentMessage.message.subject)
                .font(.title3)
                .fontWeight(.bold)

            HStack(spacing: 12) {
                ProfileAvatarView(name: currentMessage.senderName, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(currentMessage.senderName.isEmpty ? "Nadawca" : currentMessage.senderName)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Text(SchoolDate.formatTimestampPL(currentMessage.message.addedDate))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder
    private var recipientsCard: some View {
        if !currentMessage.recipients.isEmpty {
            CardSectionView(title: "Odbiorcy", systemImage: "person.2") {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(currentMessage.recipients, id: \.id) { recipient in
                        HStack {
                            Text(recipient.fullName ?? "Odbiorca #\(recipient.id)")
                                .font(.subheadline)
                            Spacer()
                            if recipient.readDate > 0 {
                                Label(
                                    "Przeczytano \(SchoolDate.formatTimestampPL(recipient.readDate))",
                                    systemImage: "checkmark.circle.fill"
                                )
                                .font(.caption2)
                                .foregroundStyle(.green)
                            } else if currentMessage.message.isSent {
                                Label("Nieprzeczytano", systemImage: "clock")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private var bodyCard: some View {
        CardSectionView(title: "Treść", systemImage: "doc.text") {
            if isLoadingBody {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Ładowanie treści wiadomości...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 8)
            } else if let body = currentMessage.message.body, !body.isEmpty {
                HTMLTextView(html: body)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("Brak treści wiadomości.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var attachmentsCard: some View {
        CardSectionView(title: "Załączniki", systemImage: "paperclip") {
            VStack(spacing: 10) {
                ForEach(currentMessage.message.attachments) { attachment in
                    HStack(spacing: 10) {
                        Image(systemName: "doc.fill")
                            .foregroundStyle(AppTheme.accentColor(for: appState.settings.colorTheme))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(attachment.name)
                                .font(.subheadline)
                                .lineLimit(2)
                            if attachment.size > 0 {
                                Text(ByteCountFormatter.string(fromByteCount: attachment.size, countStyle: .file))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Spacer()

                        if let fileURL = downloadedURLs[attachment.id] {
                            ShareLink(item: fileURL) {
                                Label("Udostępnij", systemImage: "square.and.arrow.up")
                                    .font(.caption)
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        } else if downloadingAttachmentId == attachment.id {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Button {
                                Task { await downloadAttachment(attachment) }
                            } label: {
                                Label("Pobierz", systemImage: "arrow.down.circle")
                                    .font(.caption)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private var actionBar: some View {
        HStack(spacing: 12) {
            Button {
                prepareReplyAndOpen()
            } label: {
                Label("Odpowiedz", systemImage: "arrowshape.turn.up.left.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)

            Button {
                showForwardSheet = true
            } label: {
                Label("Przekaż", systemImage: "arrowshape.turn.up.right")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }

    private var replySubject: String {
        let base = currentMessage.message.subject
        if base.lowercased().hasPrefix("re:") {
            return base
        }
        return "Re: \(base)"
    }

    private var forwardSubject: String {
        let base = currentMessage.message.subject
        if base.lowercased().hasPrefix("fwd:") || base.lowercased().hasPrefix("pd:") {
            return base
        }
        return "Fwd: \(base)"
    }

    private var quotedBody: String {
        let plain = TextUtilities.htmlToPlainText(currentMessage.message.body)
        let dateStr = SchoolDate.formatTimestampPL(currentMessage.message.addedDate)
        return "\n\n--- Wiadomość oryginalna ---\nOd: \(currentMessage.senderName)\nData: \(dateStr)\n\n\(plain)"
    }

    private func loadDetailsIfNeeded() async {
        if !currentMessage.seen {
            try? appState.messageRepo.markSeen(
                profileId: currentMessage.message.profileId,
                messageId: currentMessage.message.id
            )
            currentMessage.seen = true
            appState.refreshBadges()
        }

        if currentMessage.message.body == nil {
            isLoadingBody = true
            let updated = await appState.loadMessageBody(currentMessage)
            currentMessage = updated
            isLoadingBody = false
        }
    }

    private func toggleStar() {
        do {
            try appState.messageRepo.toggleStarred(
                profileId: currentMessage.message.profileId,
                messageId: currentMessage.message.id
            )
            currentMessage.message.isStarred.toggle()
            appState.notifyDataChanged()
        } catch {
            // Ignore toggle failure
        }
    }

    private func downloadAttachment(_ attachment: AttachmentInfo) async {
        downloadingAttachmentId = attachment.id
        defer { downloadingAttachmentId = nil }
        if let url = await appState.downloadMessageAttachment(
            message: currentMessage.message,
            attachment: attachment
        ) {
            downloadedURLs[attachment.id] = url
        } else {
            downloadError = "Nie udało się pobrać załącznika „\(attachment.name)”."
        }
    }

    private func prepareReplyAndOpen() {
        let profileId = currentMessage.message.profileId
        let teachers = (try? appState.schoolMetaRepo.teachers(profileId: profileId)) ?? []
        if let senderId = currentMessage.message.senderId,
           let teacher = teachers.first(where: { $0.id == senderId }) {
            replyRecipients = [teacher]
        } else if let firstRecId = currentMessage.recipients.first?.id,
                  let teacher = teachers.first(where: { $0.id == firstRecId }) {
            replyRecipients = [teacher]
        } else {
            replyRecipients = []
        }
        showReplySheet = true
    }
}
