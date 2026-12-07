// szkolny-ios/Sources/SzkolnyApp/Navigation/RootNavigationView.swift

import SwiftUI
import SzkolnyCore

public struct RootNavigationView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var selectedTab: CompactTab = .home
    @State private var morePath: [DestinationRoute] = []
    @State private var selectedSidebarRoute: DestinationRoute? = .nav(.home)

    public init() {}

    public var body: some View {
        @Bindable var bindableState = appState

        Group {
            if appState.profiles.isEmpty {
                LoginWizardView(isModal: false)
            } else {
                ZStack(alignment: .bottom) {
                    if horizontalSizeClass == .regular {
                        regularSplitLayout
                    } else {
                        compactTabLayout
                    }

                    if appState.isSyncing, let progress = appState.syncProgress {
                        SyncProgressBanner(progress: progress)
                            .padding(.horizontal, 16)
                            .padding(.bottom, horizontalSizeClass == .compact ? 62 : 16)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: appState.isSyncing)
                .sheet(isPresented: $bindableState.showProfileSwitcher) {
                    ProfileSwitcherSheet()
                }
                .sheet(isPresented: $bindableState.showSearchSheet) {
                    NavigationStack {
                        GlobalSearchView()
                            .toolbar {
                                ToolbarItem(placement: .cancellationAction) {
                                    Button("Zamknij") {
                                        appState.showSearchSheet = false
                                    }
                                }
                            }
                    }
                }
                .sheet(isPresented: $bindableState.showLoginSheet) {
                    LoginWizardView(isModal: true)
                }
                .sheet(isPresented: $bindableState.showLogsSheet) {
                    NavigationStack {
                        LogsView()
                            .toolbar {
                                ToolbarItem(placement: .cancellationAction) {
                                    Button("Zamknij") {
                                        appState.showLogsSheet = false
                                    }
                                }
                            }
                    }
                }
                .sheet(
                    isPresented: Binding(
                        get: { appState.activeChallenge != nil && !appState.showLoginSheet },
                        set: { isPresented in
                            if !isPresented {
                                appState.completeChallenge(token: nil)
                            }
                        }
                    )
                ) {
                    if let challenge = appState.activeChallenge {
                        RecaptchaSheetView(challenge: challenge) { token in
                            appState.completeChallenge(token: token)
                        }
                    }
                }
            }
        }
        .alert(
            "Błąd synchronizacji",
            isPresented: Binding(
                get: { appState.lastErrorMessage != nil },
                set: { isPresented in
                    if !isPresented {
                        appState.lastErrorMessage = nil
                    }
                }
            )
        ) {
            Button("Pokaż logi") {
                appState.lastErrorMessage = nil
                appState.showLogsSheet = true
            }
            Button("OK", role: .cancel) {
                appState.lastErrorMessage = nil
            }
        } message: {
            Text(appState.lastErrorMessage ?? "")
        }
        .onChange(of: appState.selectedNavTarget) { _, newTarget in
            routeToTarget(newTarget)
        }
    }

    private var compactTabLayout: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                HomeView()
            }
            .tabItem {
                Label("Start", systemImage: NavTarget.home.systemImage)
            }
            .tag(CompactTab.home)

            NavigationStack {
                TimetableView()
            }
            .tabItem {
                Label("Plan", systemImage: NavTarget.timetable.systemImage)
            }
            .badge(unseenCount(for: .lessonChange))
            .tag(CompactTab.timetable)

            NavigationStack {
                GradesView()
            }
            .tabItem {
                Label("Oceny", systemImage: NavTarget.grades.systemImage)
            }
            .badge(unseenCount(for: .grade))
            .tag(CompactTab.grades)

            NavigationStack {
                AgendaView()
            }
            .tabItem {
                Label("Terminarz", systemImage: NavTarget.agenda.systemImage)
            }
            .badge(unseenCount(for: .event) + unseenCount(for: .homework))
            .tag(CompactTab.agenda)

            NavigationStack(path: $morePath) {
                MoreMenuListView(morePath: $morePath)
                    .navigationDestination(for: DestinationRoute.self) { route in
                        destinationView(for: route)
                    }
            }
            .tabItem {
                Label("Więcej", systemImage: "ellipsis.circle.fill")
            }
            .badge(moreTabBadgeCount)
            .tag(CompactTab.more)
        }
        .onChange(of: selectedTab) { _, newTab in
            switch newTab {
            case .home: appState.selectedNavTarget = .home
            case .timetable: appState.selectedNavTarget = .timetable
            case .grades: appState.selectedNavTarget = .grades
            case .agenda: appState.selectedNavTarget = .agenda
            case .more: break
            }
        }
    }

    private var regularSplitLayout: some View {
        NavigationSplitView {
            List(selection: $selectedSidebarRoute) {
                Section("Główne") {
                    sidebarRow(.nav(.home))
                    sidebarRow(.nav(.timetable), badge: unseenCount(for: .lessonChange))
                    sidebarRow(.nav(.agenda), badge: unseenCount(for: .event))
                    sidebarRow(.nav(.grades), badge: unseenCount(for: .grade))
                    sidebarRow(.nav(.homework), badge: unseenCount(for: .homework))
                    sidebarRow(.nav(.attendance), badge: unseenCount(for: .attendance))
                }

                Section("Komunikacja") {
                    sidebarRow(.nav(.messages), badge: unseenCount(for: .message))
                    sidebarRow(.nav(.behaviour), badge: unseenCount(for: .notice))
                    sidebarRow(.nav(.announcements), badge: unseenCount(for: .announcement))
                    sidebarRow(.nav(.teachers))
                    sidebarRow(.nav(.notifications))
                }

                Section("Narzędzia") {
                    sidebarRow(.nav(.notes))
                    sidebarRow(.nav(.gradesCalculator))
                    sidebarRow(.nav(.search))
                    sidebarRow(.nav(.profileManager))
                    sidebarRow(.bellSync)
                    sidebarRow(.nav(.settings))
                    sidebarRow(.about)
                }
            }
            .navigationTitle("Szkolny.eu")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if let profile = appState.activeProfile {
                        Button {
                            appState.showProfileSwitcher = true
                        } label: {
                            HStack(spacing: 6) {
                                ProfileAvatarView(name: profile.studentNameLong, size: 26)
                                Text(profile.studentNameShort)
                                    .font(.subheadline.weight(.medium))
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await appState.syncActiveProfile() }
                    } label: {
                        if appState.isSyncing {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                    .disabled(appState.isSyncing)
                    .accessibilityLabel("Synchronizuj")
                }
            }
        } detail: {
            NavigationStack {
                destinationView(for: selectedSidebarRoute ?? .nav(.home))
            }
        }
        .onChange(of: selectedSidebarRoute) { _, newRoute in
            if case let .nav(target) = newRoute {
                appState.selectedNavTarget = target
            }
        }
    }

    private func sidebarRow(_ route: DestinationRoute, badge: Int = 0) -> some View {
        HStack {
            Label(route.title, systemImage: route.systemImage)
            Spacer()
            if badge > 0 {
                Text("\(badge)")
                    .font(.caption2.bold().monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.accentColor, in: Capsule())
            }
        }
        .tag(route)
    }

    @ViewBuilder
    private func destinationView(for route: DestinationRoute) -> some View {
        switch route {
        case .nav(let target):
            switch target {
            case .home: HomeView()
            case .timetable: TimetableView()
            case .agenda: AgendaView()
            case .grades: GradesView()
            case .homework: HomeworkView()
            case .behaviour: BehaviourView()
            case .attendance: AttendanceView()
            case .messages: MessagesListView()
            case .announcements: AnnouncementsView()
            case .notifications: NotificationsView()
            case .teachers: TeachersView()
            case .notes: NotesView()
            case .settings: SettingsView()
            case .profileManager: ProfileManagerView()
            case .gradesCalculator: GradesCalculatorView()
            case .search: GlobalSearchView()
            }
        case .bellSync:
            BellSyncView()
        case .about:
            AboutView()
        }
    }

    private func routeToTarget(_ target: NavTarget) {
        if horizontalSizeClass == .regular {
            selectedSidebarRoute = .nav(target)
            return
        }

        switch target {
        case .home:
            selectedTab = .home
        case .timetable:
            selectedTab = .timetable
        case .grades:
            selectedTab = .grades
        case .agenda:
            selectedTab = .agenda
        case .search:
            appState.showSearchSheet = true
        default:
            selectedTab = .more
            morePath = [.nav(target)]
        }
    }

    private func unseenCount(for type: MetadataType) -> Int {
        appState.unseenCounts[type] ?? 0
    }

    private var moreTabBadgeCount: Int {
        unseenCount(for: .message)
            + unseenCount(for: .notice)
            + unseenCount(for: .announcement)
            + unseenCount(for: .attendance)
    }
}

private enum CompactTab: Hashable {
    case home
    case timetable
    case grades
    case agenda
    case more
}

private enum DestinationRoute: Hashable {
    case nav(NavTarget)
    case bellSync
    case about

    var title: String {
        switch self {
        case .nav(let target): return target.title
        case .bellSync: return "Synchronizacja dzwonków"
        case .about: return "O aplikacji"
        }
    }

    var systemImage: String {
        switch self {
        case .nav(let target): return target.systemImage
        case .bellSync: return "bell.and.waves.left.and.right"
        case .about: return "info.circle"
        }
    }
}

private struct MoreMenuListView: View {
    @Environment(AppState.self) private var appState
    @Binding var morePath: [DestinationRoute]

    var body: some View {
        List {
            if let profile = appState.activeProfile {
                Section {
                    Button {
                        appState.showProfileSwitcher = true
                    } label: {
                        HStack(spacing: 12) {
                            ProfileAvatarView(name: profile.studentNameLong, size: 42)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(profile.studentNameLong)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text(profile.studentClassName.map { "Klasa \($0)" } ?? "Aktywny profil")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("Zmień")
                                .font(.subheadline)
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                }
            }

            Section("Nauka") {
                navLink(.nav(.homework), badge: appState.unseenCounts[.homework] ?? 0)
                navLink(.nav(.attendance), badge: appState.unseenCounts[.attendance] ?? 0)
                navLink(.nav(.gradesCalculator))
                navLink(.nav(.notes))
            }

            Section("Komunikacja i szkoła") {
                navLink(.nav(.messages), badge: appState.unseenCounts[.message] ?? 0)
                navLink(.nav(.behaviour), badge: appState.unseenCounts[.notice] ?? 0)
                navLink(.nav(.announcements), badge: appState.unseenCounts[.announcement] ?? 0)
                navLink(.nav(.teachers))
                navLink(.nav(.notifications))
            }

            Section("Narzędzia i ustawienia") {
                navLink(.nav(.search))
                navLink(.nav(.profileManager))
                navLink(.bellSync)
                navLink(.nav(.settings))
                navLink(.about)
            }
        }
        .navigationTitle("Więcej")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    appState.showSearchSheet = true
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .accessibilityLabel("Szukaj")

                Button {
                    Task { await appState.syncActiveProfile() }
                } label: {
                    if appState.isSyncing {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .disabled(appState.isSyncing)
                .accessibilityLabel("Synchronizuj")
            }
        }
    }

    private func navLink(_ route: DestinationRoute, badge: Int = 0) -> some View {
        NavigationLink(value: route) {
            HStack {
                Label(route.title, systemImage: route.systemImage)
                Spacer()
                if badge > 0 {
                    Text("\(badge)")
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.accentColor, in: Capsule())
                }
            }
        }
    }
}

private struct ProfileSwitcherSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Profile uczniów") {
                    ForEach(appState.profiles) { profile in
                        let isSelected = profile.id == appState.activeProfile?.id
                        Button {
                            appState.selectProfile(profile)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                ProfileAvatarView(name: profile.studentNameLong, size: 38)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(profile.studentNameLong)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    HStack(spacing: 6) {
                                        if let cls = profile.studentClassName, !cls.isEmpty {
                                            Text("Klasa \(cls)")
                                        }
                                        Text(profile.isParent ? "Rodzic" : "Uczeń")
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                }

                Section {
                    Button {
                        dismiss()
                        appState.showLoginSheet = true
                    } label: {
                        Label("Dodaj nowe konto Librus", systemImage: "person.badge.plus")
                    }

                    Button {
                        dismiss()
                        appState.selectedNavTarget = .profileManager
                    } label: {
                        Label("Zarządzaj profilami", systemImage: "person.crop.circle.badge.checkmark")
                    }
                }
            }
            .navigationTitle("Zmień profil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zamknij") {
                        dismiss()
                    }
                }
            }
        }
    }
}
