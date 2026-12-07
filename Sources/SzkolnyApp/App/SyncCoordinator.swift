// szkolny-ios/Sources/SzkolnyApp/App/SyncCoordinator.swift

import BackgroundTasks
import Foundation
import SzkolnyCore

@MainActor
public final class SyncCoordinator {
    public static let backgroundTaskIdentifier = "eu.szkolny.ios.sync"

    private let notificationService: NotificationService
    private weak var appState: AppState?
    private var activeSyncTask: Task<Void, Never>?

    public init(notificationService: NotificationService) {
        self.notificationService = notificationService
    }

    public func bind(to appState: AppState) {
        self.appState = appState
    }

    public func sync(
        profile: ProfileRecord,
        features: Set<FeatureType>? = nil,
        weekStart: SchoolDate? = nil
    ) async {
        guard let appState else { return }
        if let activeSyncTask {
            await activeSyncTask.value
            return
        }

        let task = Task { @MainActor [weak self, weak appState] in
            guard let self, let appState else { return }
            appState.isSyncing = true
            appState.syncProgress = SyncProgress(stepMessage: "Łączenie z Librus...", progress: 0.05)
            defer {
                appState.isSyncing = false
                appState.syncProgress = nil
                self.activeSyncTask = nil
            }

            let provider = appState.makeProvider()
            do {
                let result = try await provider.sync(
                    profile: profile,
                    features: features,
                    weekStart: weekStart,
                    onProgress: { progress in
                        Task { @MainActor [weak appState] in
                            appState?.syncProgress = progress
                        }
                    }
                )
                appState.reloadProfiles()
                appState.notifyDataChanged()

                if appState.settings.notificationsEnabled && !result.notifications.isEmpty {
                    await self.notificationService.postNotifications(
                        result.notifications,
                        enabled: appState.settings.notificationsEnabled
                    )
                }
            } catch is CancellationError {
                // Task cancelled
            } catch {
                DiagnosticLogStore.shared.error("SyncCoordinator", "sync failed: \(error.localizedDescription)")
                appState.lastErrorMessage = error.localizedDescription
            }
        }

        activeSyncTask = task
        await task.value
    }

    public func syncAllProfiles() async {
        guard let appState else { return }
        if let activeSyncTask {
            await activeSyncTask.value
            return
        }

        let task = Task { @MainActor [weak self, weak appState] in
            guard let self, let appState else { return }
            let targets = appState.profiles.filter { !$0.archived && $0.syncEnabled }
            guard !targets.isEmpty else { return }

            appState.isSyncing = true
            appState.syncProgress = SyncProgress(stepMessage: "Synchronizacja profili...", progress: 0.05)
            defer {
                appState.isSyncing = false
                appState.syncProgress = nil
                self.activeSyncTask = nil
            }

            let provider = appState.makeProvider()
            var collectedNotifications: [AppNotificationRecord] = []

            for (index, profile) in targets.enumerated() {
                if Task.isCancelled { break }
                let baseOffset = Double(index) / Double(targets.count)
                let slice = 1.0 / Double(targets.count)

                do {
                    let result = try await provider.sync(
                        profile: profile,
                        features: nil,
                        weekStart: nil,
                        onProgress: { progress in
                            let overall = baseOffset + progress.progress * slice
                            let label = targets.count > 1
                                ? "\(profile.studentNameShort): \(progress.stepMessage)"
                                : progress.stepMessage
                            Task { @MainActor [weak appState] in
                                appState?.syncProgress = SyncProgress(stepMessage: label, progress: overall)
                            }
                        }
                    )
                    collectedNotifications.append(contentsOf: result.notifications)
                } catch is CancellationError {
                    break
                } catch {
                    DiagnosticLogStore.shared.error("SyncCoordinator", "syncAllProfiles(\(profile.id)) failed: \(error.localizedDescription)")
                    appState.lastErrorMessage = "\(profile.studentNameShort): \(error.localizedDescription)"
                }
            }

            appState.reloadProfiles()
            appState.notifyDataChanged()

            if appState.settings.notificationsEnabled && !collectedNotifications.isEmpty {
                await self.notificationService.postNotifications(
                    collectedNotifications,
                    enabled: appState.settings.notificationsEnabled
                )
            }
        }

        activeSyncTask = task
        await task.value
    }

    public func scheduleBackgroundRefresh(intervalMinutes: Int) {
        let clampedMinutes = max(15, intervalMinutes)
        let request = BGAppRefreshTaskRequest(identifier: Self.backgroundTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: TimeInterval(clampedMinutes * 60))
        try? BGTaskScheduler.shared.submit(request)
    }

    public func handleBackgroundRefresh(task: BGAppRefreshTask) async {
        guard let appState else {
            task.setTaskCompleted(success: false)
            return
        }

        scheduleBackgroundRefresh(intervalMinutes: appState.settings.syncIntervalMinutes)

        let bgTask = Task { @MainActor in
            await syncAllProfiles()
        }

        task.expirationHandler = {
            bgTask.cancel()
        }

        await bgTask.value
        task.setTaskCompleted(success: !bgTask.isCancelled)
    }
}
