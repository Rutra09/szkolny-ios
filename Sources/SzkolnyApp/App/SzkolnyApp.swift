// szkolny-ios/Sources/SzkolnyApp/App/SzkolnyApp.swift

import BackgroundTasks
import SwiftUI
import SzkolnyCore

@main
struct SzkolnyApp: App {
    @State private var appState: AppState
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let state = AppState()
        _appState = State(initialValue: state)

        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: SyncCoordinator.backgroundTaskIdentifier,
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            Task { @MainActor in
                await state.syncCoordinator.handleBackgroundRefresh(task: refreshTask)
            }
        }
    }

    private var preferredScheme: ColorScheme? {
        guard let useDark = appState.settings.useDarkAppearance else {
            return nil
        }
        return useDark ? .dark : .light
    }

    var body: some Scene {
        WindowGroup {
            ThemedRootContainer()
                .environment(appState)
                .preferredColorScheme(preferredScheme)
                .task {
                    _ = await appState.notificationService.requestAuthorizationIfNeeded()
                }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                appState.scheduleBackgroundSync()
            } else if newPhase == .active {
                appState.refreshBadges()
            }
        }
    }
}

private struct ThemedRootContainer: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        RootNavigationView()
            .tint(palette.primary)
    }
}
