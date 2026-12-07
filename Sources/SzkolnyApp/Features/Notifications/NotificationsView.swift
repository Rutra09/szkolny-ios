// szkolny-ios/Sources/SzkolnyApp/Features/Notifications/NotificationsView.swift

import SwiftUI
import SzkolnyCore

public struct NotificationsView: View {
    @Environment(AppState.self) private var appState

    @State private var notifications: [AppNotificationRecord] = []

    public init() {}

    public var body: some View {
        Group {
            if notifications.isEmpty {
                EmptyStateView(
                    systemImage: "bell.slash",
                    title: "Brak powiadomień",
                    subtitle: "Historia powiadomień o nowych ocenach, wiadomościach i zmianach pojawi się tutaj."
                )
            } else {
                List {
                    ForEach(Array(notifications.enumerated()), id: \.offset) { _, item in
                        Button {
                            if let target = item.navTarget {
                                appState.selectedNavTarget = target
                            }
                        } label: {
                            notificationRow(item)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Powiadomienia")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if appState.unseenCounts.values.reduce(0, +) > 0 {
                    Button {
                        Task { await appState.markEverythingAsRead() }
                    } label: {
                        Image(systemName: "checkmark.circle.fill")
                    }
                    .accessibilityLabel("Oznacz wszystko jako przeczytane")
                }

                if !notifications.isEmpty {
                    Button("Wyczyść", role: .destructive) {
                        clearNotifications()
                    }
                }
            }
        }
        .onAppear {
            reloadNotifications()
        }
        .onChange(of: appState.dataVersion) { _, _ in
            reloadNotifications()
        }
        .onChange(of: appState.activeProfile?.id) { _, _ in
            reloadNotifications()
        }
    }

    private func notificationRow(_ item: AppNotificationRecord) -> some View {
        let style = iconStyle(for: item.type)

        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: style.icon)
                .font(.body)
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(style.color, in: RoundedRectangle(cornerRadius: 9))

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(item.title)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(SchoolDate.formatTimestampPL(item.addedDate))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Text(item.textLong ?? item.text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)

                if let profileName = item.profileName, !profileName.isEmpty {
                    Text(profileName)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }

            if item.navTarget != nil {
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 4)
            }
        }
        .padding(.vertical, 4)
    }

    private func iconStyle(for type: NotificationType) -> (icon: String, color: Color) {
        switch type {
        case .grade: return ("graduationcap.fill", .blue)
        case .message: return ("envelope.fill", .indigo)
        case .event: return ("calendar", .orange)
        case .homework: return ("book.closed.fill", .brown)
        case .attendance: return ("checkmark.circle.fill", .green)
        case .notice: return ("star.bubble.fill", .purple)
        case .announcement: return ("megaphone.fill", .teal)
        case .timetableChanged, .timetableLessonChange: return ("calendar.badge.exclamationmark", .red)
        case .luckyNumber: return ("sparkles", .yellow)
        case .teacherAbsence: return ("person.crop.circle.badge.exclamationmark", .orange)
        case .error: return ("exclamationmark.triangle.fill", .red)
        case .update, .general: return ("bell.fill", AppTheme.accentColor(for: appState.settings.colorTheme))
        }
    }

    private func reloadNotifications() {
        notifications = (try? appState.userContentRepo.notifications(profileId: appState.activeProfile?.id)) ?? []
    }

    private func clearNotifications() {
        try? appState.userContentRepo.clearNotifications(profileId: appState.activeProfile?.id)
        reloadNotifications()
        appState.notifyDataChanged()
    }
}
