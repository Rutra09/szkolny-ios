// szkolny-ios/Sources/SzkolnyApp/Features/Messages/MessagesListView.swift

import SwiftUI
import SzkolnyCore

public struct MessagesListView: View {
    @Environment(AppState.self) private var appState

    private enum MessageTab: Int, CaseIterable, Identifiable {
        case received = 0
        case sent = 1
        case starred = 2

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .received: return "Odebrane"
            case .sent: return "Wysłane"
            case .starred: return "Oznaczone"
            }
        }
    }

    @State private var selectedTab: MessageTab = .received
    @State private var searchText: String = ""
    @State private var messages: [MessageFull] = []
    @State private var showCompose: Bool = false

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            Picker("Kategoria", selection: $selectedTab) {
                ForEach(MessageTab.allCases) { tab in
                    Text(tab.title).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)

            Group {
                if filteredMessages.isEmpty {
                    EmptyStateView(
                        systemImage: selectedTab == .starred ? "star" : "envelope.open",
                        title: emptyTitle,
                        subtitle: emptySubtitle
                    )
                } else {
                    List {
                        ForEach(filteredMessages) { item in
                            HStack(spacing: 10) {
                                NavigationLink {
                                    MessageDetailView(message: item)
                                } label: {
                                    messageRow(item)
                                }

                                Button {
                                    toggleStar(for: item)
                                } label: {
                                    Image(systemName: item.message.isStarred ? "star.fill" : "star")
                                        .foregroundStyle(item.message.isStarred ? .yellow : .secondary)
                                        .imageScale(.medium)
                                        .padding(.leading, 4)
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel(item.message.isStarred ? "Usuń z oznaczonych" : "Oznacz gwiazdką")
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
        }
        .navigationTitle("Wiadomości")
        .searchable(text: $searchText, prompt: "Szukaj wiadomości...")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if messages.contains(where: { !$0.seen }) {
                    Button {
                        Task {
                            await appState.markSectionAsRead([.message])
                            reloadMessages()
                        }
                    } label: {
                        Image(systemName: "checkmark.circle.fill")
                    }
                    .accessibilityLabel("Oznacz wiadomości jako przeczytane")
                }

                Button {
                    showCompose = true
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .accessibilityLabel("Nowa wiadomość")
            }
        }
        .sheet(isPresented: $showCompose) {
            MessageComposeView()
        }
        .refreshable {
            await appState.syncActiveProfile(features: [.messagesInbox, .messagesSent])
            reloadMessages()
        }
        .onAppear {
            reloadMessages()
        }
        .onChange(of: selectedTab) { _, _ in
            reloadMessages()
        }
        .onChange(of: appState.dataVersion) { _, _ in
            reloadMessages()
        }
        .onChange(of: appState.activeProfile?.id) { _, _ in
            reloadMessages()
        }
    }

    @ViewBuilder
    private func messageRow(_ item: MessageFull) -> some View {
        let isUnread = !item.seen
        let accent = AppTheme.accentColor(for: appState.settings.colorTheme)

        HStack(alignment: .top, spacing: 10) {
            VStack {
                if isUnread {
                    UnreadDotView()
                        .padding(.top, 6)
                } else {
                    Color.clear.frame(width: 8, height: 8)
                }
            }
            .frame(width: 10)

            ProfileAvatarView(
                name: correspondentName(for: item),
                size: 38
            )

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(correspondentLine(for: item))
                        .font(.subheadline)
                        .fontWeight(isUnread ? .bold : .medium)
                        .foregroundStyle(isUnread ? .primary : .secondary)
                        .lineLimit(1)

                    Spacer(minLength: 6)

                    if item.message.hasAttachments {
                        Image(systemName: "paperclip")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Text(formattedDate(item.message.addedDate))
                        .font(.caption2)
                        .foregroundStyle(isUnread ? accent : .secondary)
                }

                Text(item.message.subject.isEmpty ? "(Bez tematu)" : item.message.subject)
                    .font(.body)
                    .fontWeight(isUnread ? .bold : .regular)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let body = item.message.body, !body.isEmpty {
                    let preview = TextUtilities.htmlToPlainText(body)
                    if !preview.isEmpty {
                        Text(preview)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var filteredMessages: [MessageFull] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return messages }
        return messages.filter { item in
            if item.message.subject.localizedCaseInsensitiveContains(query) { return true }
            if item.senderName.localizedCaseInsensitiveContains(query) { return true }
            if item.recipientSummary.localizedCaseInsensitiveContains(query) { return true }
            if let body = item.message.body,
               TextUtilities.htmlToPlainText(body).localizedCaseInsensitiveContains(query) {
                return true
            }
            return false
        }
    }

    private var emptyTitle: String {
        if !searchText.isEmpty {
            return "Brak wyników"
        }
        switch selectedTab {
        case .received: return "Brak odebranych wiadomości"
        case .sent: return "Brak wysłanych wiadomości"
        case .starred: return "Brak oznaczonych wiadomości"
        }
    }

    private var emptySubtitle: String {
        if !searchText.isEmpty {
            return "Spróbuj wpisać inną frazę wyszukiwania."
        }
        switch selectedTab {
        case .received: return "Nowe wiadomości od nauczycieli pojawią się tutaj."
        case .sent: return "Wysłane wiadomości pojawią się w tym miejscu."
        case .starred: return "Oznacz ważne wiadomości gwiazdką, aby łatwo do nich wrócić."
        }
    }

    private func correspondentName(for item: MessageFull) -> String {
        if item.message.isSent {
            return item.recipients.first?.fullName ?? item.recipientSummary
        }
        return item.senderName
    }

    private func correspondentLine(for item: MessageFull) -> String {
        if item.message.isSent {
            let summary = item.recipientSummary
            return summary.isEmpty ? "Wysłano" : "Do: \(summary)"
        }
        return item.senderName.isEmpty ? "Nadawca" : item.senderName
    }

    private func formattedDate(_ millis: Int64) -> String {
        let msgDate = SchoolDate.fromMillis(millis)
        if msgDate == SchoolDate.today() {
            let df = DateFormatter()
            df.locale = Locale(identifier: "pl_PL")
            df.timeZone = SchoolDate.warsawTimeZone
            df.dateFormat = "HH:mm"
            return df.string(from: Date(timeIntervalSince1970: TimeInterval(millis) / 1000.0))
        }
        return msgDate.shortFormattedPL
    }

    private func reloadMessages() {
        guard let profileId = appState.activeProfile?.id else {
            messages = []
            return
        }
        do {
            switch selectedTab {
            case .received:
                messages = try appState.messageRepo.messages(profileId: profileId, type: MessageRecord.typeReceived)
            case .sent:
                messages = try appState.messageRepo.messages(profileId: profileId, type: MessageRecord.typeSent)
            case .starred:
                messages = try appState.messageRepo.messages(profileId: profileId, type: nil)
                    .filter { $0.message.isStarred }
            }
        } catch {
            messages = []
        }
    }

    private func toggleStar(for item: MessageFull) {
        do {
            try appState.messageRepo.toggleStarred(
                profileId: item.message.profileId,
                messageId: item.message.id
            )
            reloadMessages()
            appState.notifyDataChanged()
        } catch {
            // Keep current list on transient failure
        }
    }
}
