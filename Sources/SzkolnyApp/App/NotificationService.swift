// szkolny-ios/Sources/SzkolnyApp/App/NotificationService.swift

import Foundation
import UserNotifications
import SzkolnyCore

@MainActor
public final class NotificationService {
    public init() {}

    public func requestAuthorizationIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            do {
                return try await center.requestAuthorization(options: [.alert, .badge, .sound])
            } catch {
                return false
            }
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    public func postNotifications(_ notifications: [AppNotificationRecord], enabled: Bool) async {
        guard enabled, !notifications.isEmpty else { return }

        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional
                || settings.authorizationStatus == .ephemeral else {
            return
        }

        for (index, item) in notifications.prefix(12).enumerated() {
            let content = UNMutableNotificationContent()
            content.title = item.profileName.map { "\($0): \(item.title)" } ?? item.title
            content.body = item.text
            content.sound = .default

            var userInfo: [String: Any] = [
                "typeRaw": item.typeRaw
            ]
            if let profileId = item.profileId {
                userInfo["profileId"] = profileId
            }
            if let navRaw = item.navTargetRaw {
                userInfo["navTargetRaw"] = navRaw
            }
            if let entityId = item.extraEntityId {
                userInfo["extraEntityId"] = entityId
            }
            content.userInfo = userInfo

            let identifier = "eu.szkolny.notif.\(item.profileId ?? 0).\(item.typeRaw).\(item.extraEntityId ?? Int64(index)).\(item.addedDate)"
            let request = UNNotificationRequest(
                identifier: identifier,
                content: content,
                trigger: nil
            )
            try? await center.add(request)
        }
    }

    public func updateAppBadge(count: Int) async {
        let center = UNUserNotificationCenter.current()
        try? await center.setBadgeCount(max(0, count))
    }
}
