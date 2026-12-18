// szkolny-ios/Sources/SzkolnyApp/Features/Notifications/NotificationsView.swift

import SwiftUI
import SzkolnyCore

public struct NotificationsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    @State private var notifications: [AppNotificationRecord] = []

    public init() {}

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        Group {
            if notifications.isEmpty {
                EmptyStateView(
                    systemImage: "bell.slash",
                    title: "Brak powiadomień",
                    subtitle: "Historia powiadomień o nowych ocenach, wiadomościach i zmianach pojawi się tutaj."
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(notifications.enumerated()), id: \.offset) { _, item in
                            Button {
                                if let target = item.navTarget {
                                    appState.selectedNavTarget = target
                                }
                            } label: {
                                szkolnyNotificationRow(item, palette: palette)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.bottom, 24)
                }
            }
        }
        .background(palette.background)
        .navigationTitle("Powiadomienia")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if appState.unseenCounts.values.reduce(0, +) > 0 {
                    Button {
                        Task { await appState.markEverythingAsRead() }
                    } label: {
                        Image(systemName: "eye")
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

    /// Exact SwiftUI port of `szkolny-android/res/layout/notifications_list_item.xml`.
    private func szkolnyNotificationRow(_ item: AppNotificationRecord, palette: SzkolnyPalette) -> some View {
        let iconName = iconName(for: item.type)

        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: iconName)
                    .font(.body)
                    .foregroundStyle(palette.primary)
                    .frame(width: 24, height: 24)

                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.primary)
                    .lineLimit(1)

                Spacer()
            }

            Text(item.textLong ?? item.text)
                .font(.subheadline)
                .foregroundStyle(palette.onSurface)
                .multilineTextAlignment(.leading)
                .lineLimit(3)

            Text(metaLine(for: item))
                .font(.caption)
                .foregroundStyle(palette.onSurfaceVariant)

            Divider()
                .overlay(palette.outlineVariant.opacity(0.5))
                .padding(.top, 10)
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .contentShape(Rectangle())
    }

    private func metaLine(for item: AppNotificationRecord) -> String {
        let dateStr = SchoolDate.formatTimestampPL(item.addedDate)
        if let profileName = item.profileName, !profileName.isEmpty {
            return "\(profileName) • \(dateStr)"
        }
        return dateStr
    }

    private func iconName(for type: NotificationType) -> String {
        switch type {
        case .grade: return "5.square"
        case .message: return "envelope"
        case .event: return "calendar"
        case .homework: return "book"
        case .attendance: return "calendar.badge.minus"
        case .notice: return "face.smiling"
        case .announcement: return "megaphone"
        case .timetableChanged, .timetableLessonChange: return "calendar.day.timeline.left"
        case .luckyNumber: return "sparkles"
        case .teacherAbsence: return "person.crop.circle.badge.exclamationmark"
        case .error: return "exclamationmark.triangle"
        case .update, .general: return "bell"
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
