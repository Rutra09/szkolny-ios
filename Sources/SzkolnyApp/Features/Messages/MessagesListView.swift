// szkolny-ios/Sources/SzkolnyApp/Features/Messages/MessagesListView.swift

import SwiftUI
import SzkolnyCore

public struct MessagesListView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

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
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                SzkolnyM3TabBar(
                    tabs: MessageTab.allCases,
                    selection: $selectedTab,
                    title: \.title
                )

                Group {
                    if filteredMessages.isEmpty {
                        ScrollView {
                            EmptyStateView(
                                systemImage: selectedTab == .starred ? "star" : "envelope.open",
                                title: emptyTitle,
                                subtitle: emptySubtitle
                            )
                            .padding(.top, 48)
                        }
                        .refreshable {
                            await appState.syncActiveProfile(features: [.messagesInbox, .messagesSent])
                            reloadMessages()
                        }
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(filteredMessages) { item in
                                    NavigationLink {
                                        MessageDetailView(message: item)
                                    } label: {
                                        szkolnyMessageRow(item, palette: palette)
                                    }
                                    .buttonStyle(.plain)

                                    Divider()
                                        .overlay(palette.outlineVariant.opacity(0.45))
                                        .padding(.leading, 68)
                                }
                            }
                            .padding(.bottom, 88)
                        }
                        .refreshable {
                            await appState.syncActiveProfile(features: [.messagesInbox, .messagesSent])
                            reloadMessages()
                        }
                    }
                }
            }
            .background(palette.background)

            SzkolnyFAB(
                systemImage: "square.and.pencil",
                accessibilityLabel: "Nowa wiadomość"
            ) {
                showCompose = true
            }
            .padding(.trailing, 16)
            .padding(.bottom, 16)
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
                        Image(systemName: "eye")
                    }
                    .accessibilityLabel("Oznacz wiadomości jako przeczytane")
                }

                Button {
                    Task {
                        await appState.syncActiveProfile(features: [.messagesInbox, .messagesSent])
                        reloadMessages()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(appState.isSyncing)
                .accessibilityLabel("Synchronizuj wiadomości")
            }
        }
        .sheet(isPresented: $showCompose) {
            MessageComposeView()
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

    /// Exact SwiftUI port of `szkolny-android/res/layout/messages_list_item.xml`.
    private func szkolnyMessageRow(_ item: MessageFull, palette: SzkolnyPalette) -> some View {
        let isUnread = !item.seen

        return HStack(alignment: .top, spacing: 14) {
            ProfileAvatarView(
                name: correspondentName(for: item),
                size: 40
            )
            .padding(.top, 2)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(correspondentLine(for: item))
                        .font(.body.weight(isUnread ? .bold : .regular))
                        .foregroundStyle(palette.onSurface)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if item.message.hasAttachments {
                        Image(systemName: "paperclip")
                            .font(.caption)
                            .foregroundStyle(palette.onSurfaceVariant)
                    }

                    Text(formattedDate(item.message.addedDate))
                        .font(.caption.weight(isUnread ? .semibold : .regular).monospacedDigit())
                        .foregroundStyle(isUnread ? palette.primary : palette.onSurfaceVariant)
                }

                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.message.subject.isEmpty ? "(Bez tematu)" : item.message.subject)
                            .font(.subheadline.weight(isUnread ? .semibold : .regular))
                            .foregroundStyle(palette.onSurface)
                            .lineLimit(1)

                        if let body = item.message.body, !body.isEmpty {
                            let preview = TextUtilities.htmlToPlainText(body)
                            if !preview.isEmpty {
                                Text(preview)
                                    .font(.caption)
                                    .foregroundStyle(palette.onSurfaceVariant)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        toggleStar(for: item)
                    } label: {
                        Image(systemName: item.message.isStarred ? "star.fill" : "star")
                            .font(.subheadline)
                            .foregroundStyle(item.message.isStarred ? Color(argbHex: 0xFFFFB300) : palette.onSurfaceVariant)
                            .padding(4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.message.isStarred ? "Usuń z oznaczonych" : "Oznacz gwiazdką")
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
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
        if !searchText.isEmpty { return "Brak wyników" }
        switch selectedTab {
        case .received: return "Brak odebranych wiadomości"
        case .sent: return "Brak wysłanych wiadomości"
        case .starred: return "Brak oznaczonych wiadomości"
        }
    }

    private var emptySubtitle: String {
        if !searchText.isEmpty { return "Spróbuj wpisać inną frazę wyszukiwania." }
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
