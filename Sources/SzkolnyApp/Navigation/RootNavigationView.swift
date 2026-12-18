// szkolny-ios/Sources/SzkolnyApp/Navigation/RootNavigationView.swift

import SwiftUI
import SzkolnyCore

public struct RootNavigationView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme

    @State private var activeRoute: DestinationRoute = .nav(.home)
    @State private var isDrawerOpen: Bool = false
    @State private var drawerDragOffset: CGFloat = 0

    public init() {}

    public var body: some View {
        @Bindable var bindableState = appState
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        Group {
            if appState.profiles.isEmpty {
                LoginWizardView(isModal: false)
            } else {
                ZStack(alignment: .bottom) {
                    if horizontalSizeClass == .regular {
                        regularDrawerSplitLayout(palette: palette)
                    } else {
                        compactDrawerLayout(palette: palette)
                    }

                    if appState.isSyncing, let progress = appState.syncProgress {
                        SyncProgressBanner(progress: progress)
                            .padding(.horizontal, 16)
                            .padding(.bottom, horizontalSizeClass == .compact ? 78 : 16)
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
            activeRoute = .nav(newTarget)
        }
    }

    // MARK: - Compact iPhone Layout (Szkolny.eu Top Bar + Slide-out Drawer + M3 Bottom Bar)

    private func compactDrawerLayout(palette: SzkolnyPalette) -> some View {
        let drawerWidth: CGFloat = 310

        return ZStack(alignment: .leading) {
            VStack(spacing: 0) {
                NavigationStack {
                    destinationView(for: activeRoute)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbarBackground(palette.surfaceContainerHigh, for: .navigationBar)
                        .toolbarBackground(.visible, for: .navigationBar)
                        .toolbar {
                            ToolbarItem(placement: .topBarLeading) {
                                Button {
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                                        isDrawerOpen = true
                                    }
                                } label: {
                                    ZStack(alignment: .topTrailing) {
                                        Image(systemName: "line.3.horizontal")
                                            .font(.title3.weight(.medium))
                                            .foregroundStyle(palette.onSurface)
                                        if totalUnseenCount > 0 {
                                            UnreadDotView(size: 8)
                                                .offset(x: 4, y: -3)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                                .accessibilityLabel("Otwórz menu nawigacji")
                            }
                        }
                }
                .id(activeRoute)

                SzkolnyBottomBar(
                    activeRoute: activeRoute,
                    unseenCounts: appState.unseenCounts,
                    onSelect: { route in
                        navigate(to: route)
                    },
                    onOpenDrawer: {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                            isDrawerOpen = true
                        }
                    }
                )
            }
            .background(palette.background)

            // Scrim overlay when drawer is open
            if isDrawerOpen {
                Color.black
                    .opacity(0.45)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.9)) {
                            isDrawerOpen = false
                        }
                    }
                    .transition(.opacity)
                    .zIndex(10)
            }

            // Authentic Szkolny.eu Slide-out Navigation Drawer
            if isDrawerOpen {
                SzkolnyNavigationDrawer(
                    activeRoute: activeRoute,
                    onSelect: { route in
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.9)) {
                            isDrawerOpen = false
                        }
                        navigate(to: route)
                    },
                    onClose: {
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.9)) {
                            isDrawerOpen = false
                        }
                    }
                )
                .frame(width: drawerWidth)
                .offset(x: min(0, drawerDragOffset))
                .gesture(
                    DragGesture(minimumDistance: 12)
                        .onChanged { value in
                            if value.translation.width < 0 {
                                drawerDragOffset = value.translation.width
                            }
                        }
                        .onEnded { value in
                            if value.translation.width < -70 {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) {
                                    isDrawerOpen = false
                                    drawerDragOffset = 0
                                }
                            } else {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) {
                                    drawerDragOffset = 0
                                }
                            }
                        }
                )
                .transition(.move(edge: .leading))
                .zIndex(20)
            }
        }
    }

    // MARK: - Regular iPad Layout (Persistent Szkolny.eu Drawer Sidebar)

    private func regularDrawerSplitLayout(palette: SzkolnyPalette) -> some View {
        HStack(spacing: 0) {
            SzkolnyNavigationDrawer(
                activeRoute: activeRoute,
                onSelect: { route in
                    navigate(to: route)
                },
                onClose: {}
            )
            .frame(width: 300)

            Divider()
                .overlay(palette.outlineVariant)

            NavigationStack {
                destinationView(for: activeRoute)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbarBackground(palette.surfaceContainerHigh, for: .navigationBar)
                    .toolbarBackground(.visible, for: .navigationBar)
            }
            .id(activeRoute)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.background)
        }
    }

    // MARK: - Routing

    private func navigate(to route: DestinationRoute) {
        activeRoute = route
        if case let .nav(target) = route {
            appState.selectedNavTarget = target
        }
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
            case .friends: FriendsView()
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

    private var totalUnseenCount: Int {
        appState.unseenCounts.values.reduce(0, +)
    }
}

// MARK: - Destination Route

private enum DestinationRoute: Hashable {
    case nav(NavTarget)
    case bellSync
    case about

    var title: String {
        switch self {
        case .nav(.home): return "Strona główna"
        case .nav(let target): return target.title
        case .bellSync: return "Synchronizacja dzwonków"
        case .about: return "O aplikacji"
        }
    }

    var systemImage: String {
        switch self {
        case .nav(.home): return "house"
        case .nav(.timetable): return "calendar.day.timeline.left"
        case .nav(.agenda): return "calendar"
        case .nav(.grades): return "5.square"
        case .nav(.messages): return "envelope"
        case .nav(.homework): return "book"
        case .nav(.behaviour): return "face.smiling"
        case .nav(.attendance): return "calendar.badge.minus"
        case .nav(.announcements): return "megaphone"
        case .nav(.notes): return "note.text"
        case .nav(.teachers): return "person.text.rectangle"
        case .nav(.friends): return "person.2"
        case .nav(.notifications): return "bell"
        case .nav(.settings): return "gearshape"
        case .nav(.profileManager): return "person.2.circle"
        case .nav(.gradesCalculator): return "function"
        case .nav(.search): return "magnifyingglass"
        case .bellSync: return "bell.and.waves.left.and.right"
        case .about: return "info.circle"
        }
    }

    var activeSystemImage: String {
        switch self {
        case .nav(.home): return "house.fill"
        case .nav(.timetable): return "calendar.day.timeline.left"
        case .nav(.agenda): return "calendar"
        case .nav(.grades): return "5.square.fill"
        case .nav(.messages): return "envelope.fill"
        case .nav(.homework): return "book.fill"
        case .nav(.behaviour): return "face.smiling.inverse"
        case .nav(.attendance): return "calendar.badge.minus"
        case .nav(.announcements): return "megaphone.fill"
        case .nav(.notes): return "note.text"
        case .nav(.teachers): return "person.text.rectangle.fill"
        case .nav(.friends): return "person.2.fill"
        case .nav(.notifications): return "bell.fill"
        case .nav(.settings): return "gearshape.fill"
        case .nav(.profileManager): return "person.2.circle.fill"
        case .nav(.gradesCalculator): return "function"
        case .nav(.search): return "magnifyingglass"
        case .bellSync: return "bell.and.waves.left.and.right"
        case .about: return "info.circle.fill"
        }
    }
}

// MARK: - Material 3 Bottom Navigation Bar (Szkolny.eu quick navigation)

private struct SzkolnyBottomBar: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    let activeRoute: DestinationRoute
    let unseenCounts: [MetadataType: Int]
    let onSelect: (DestinationRoute) -> Void
    let onOpenDrawer: () -> Void

    private struct BottomItem: Identifiable {
        let id: String
        let route: DestinationRoute
        let label: String
        let icon: String
        let activeIcon: String
        let badge: Int
    }

    var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        let items: [BottomItem] = [
            BottomItem(
                id: "home",
                route: .nav(.home),
                label: "Start",
                icon: "house",
                activeIcon: "house.fill",
                badge: 0
            ),
            BottomItem(
                id: "timetable",
                route: .nav(.timetable),
                label: "Plan",
                icon: "calendar.day.timeline.left",
                activeIcon: "calendar.day.timeline.left",
                badge: unseenCounts[.lessonChange] ?? 0
            ),
            BottomItem(
                id: "grades",
                route: .nav(.grades),
                label: "Oceny",
                icon: "5.square",
                activeIcon: "5.square.fill",
                badge: unseenCounts[.grade] ?? 0
            ),
            BottomItem(
                id: "agenda",
                route: .nav(.agenda),
                label: "Terminarz",
                icon: "calendar",
                activeIcon: "calendar",
                badge: (unseenCounts[.event] ?? 0) + (unseenCounts[.homework] ?? 0)
            ),
            BottomItem(
                id: "messages",
                route: .nav(.messages),
                label: "Poczta",
                icon: "envelope",
                activeIcon: "envelope.fill",
                badge: unseenCounts[.message] ?? 0
            )
        ]

        VStack(spacing: 0) {
            Divider()
                .overlay(palette.outlineVariant.opacity(0.5))

            HStack(spacing: 0) {
                ForEach(items) { item in
                    let isSelected = activeRoute == item.route
                    Button {
                        onSelect(item.route)
                    } label: {
                        VStack(spacing: 4) {
                            ZStack(alignment: .topTrailing) {
                                Capsule()
                                    .fill(isSelected ? palette.secondaryContainer : Color.clear)
                                    .frame(width: 56, height: 30)
                                    .overlay(
                                        Image(systemName: isSelected ? item.activeIcon : item.icon)
                                            .font(.system(size: 17, weight: isSelected ? .semibold : .regular))
                                            .foregroundStyle(isSelected ? palette.onSecondaryContainer : palette.onSurfaceVariant)
                                    )

                                if item.badge > 0 {
                                    Text(item.badge > 99 ? "99+" : "\(item.badge)")
                                        .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                                        .foregroundStyle(palette.onError)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(palette.error, in: Capsule())
                                        .offset(x: 4, y: -4)
                                }
                            }

                            Text(item.label)
                                .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? palette.onSurface : palette.onSurfaceVariant)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                        .padding(.bottom, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(palette.surfaceContainer.ignoresSafeArea(edges: .bottom))
        }
    }
}

// MARK: - Szkolny.eu Slide-Out Navigation Drawer (`material_drawer_header.xml` + `NavTarget.kt`)

private struct SzkolnyNavigationDrawer: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    let activeRoute: DestinationRoute
    let onSelect: (DestinationRoute) -> Void
    let onClose: () -> Void

    @State private var showProfileMenu: Bool = false

    var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        VStack(spacing: 0) {
            accountHeader(palette: palette)

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    if showProfileMenu {
                        profileActionsSection(palette: palette)
                    } else {
                        mainMenuSection(palette: palette)
                    }
                }
                .padding(.vertical, 8)
            }
        }
        .background(palette.surfaceContainerLow)
        .shadow(color: .black.opacity(0.28), radius: 16, x: 4, y: 0)
    }

    private func accountHeader(palette: SzkolnyPalette) -> some View {
        let active = appState.activeProfile
        let otherProfiles = appState.profiles.filter { $0.id != active?.id }.prefix(3)

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                if let active {
                    ProfileAvatarView(name: active.studentNameLong, size: 58)
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.85), lineWidth: 2)
                        )
                }

                Spacer()

                HStack(spacing: 10) {
                    ForEach(Array(otherProfiles)) { profile in
                        Button {
                            appState.selectProfile(profile)
                            showProfileMenu = false
                        } label: {
                            ProfileAvatarView(name: profile.studentNameLong, size: 36)
                                .overlay(
                                    Circle()
                                        .stroke(Color.white.opacity(0.65), lineWidth: 1.5)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Przełącz na \(profile.studentNameLong)")
                    }
                }
            }

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showProfileMenu.toggle()
                }
            } label: {
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(active?.studentNameLong ?? "Szkolny.eu")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        Text(profileSubtitle(for: active))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: showProfileMenu ? "chevron.up" : "chevron.down")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                LinearGradient(
                    colors: [palette.drawerHeaderStart, palette.drawerHeaderEnd],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                GeometryReader { geo in
                    Circle()
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 170, height: 170)
                        .position(x: geo.size.width - 20, y: 15)
                    Circle()
                        .fill(Color.white.opacity(0.06))
                        .frame(width: 120, height: 120)
                        .position(x: 15, y: geo.size.height)
                }
            }
            .clipped()
            .ignoresSafeArea(edges: .top)
        }
    }

    private func profileSubtitle(for profile: ProfileRecord?) -> String {
        guard let profile else { return "Librus Synergia" }
        var parts: [String] = []
        if let cls = profile.studentClassName, !cls.isEmpty {
            parts.append("Klasa \(cls)")
        }
        if profile.studentNumber > 0 {
            parts.append("nr \(profile.studentNumber)")
        }
        parts.append(profile.isParent ? "Rodzic" : "Uczeń")
        return parts.joined(separator: " • ")
    }

    @ViewBuilder
    private func profileActionsSection(palette: SzkolnyPalette) -> some View {
        ForEach(appState.profiles) { profile in
            let isSelected = profile.id == appState.activeProfile?.id
            Button {
                appState.selectProfile(profile)
                showProfileMenu = false
                onClose()
            } label: {
                HStack(spacing: 12) {
                    ProfileAvatarView(name: profile.studentNameLong, size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(profile.studentNameLong)
                            .font(.subheadline.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? palette.onSecondaryContainer : palette.onSurface)
                            .lineLimit(1)
                        Text(profileSubtitle(for: profile))
                            .font(.caption2)
                            .foregroundStyle(palette.onSurfaceVariant)
                            .lineLimit(1)
                    }
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(palette.primary)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    isSelected ? palette.secondaryContainer : Color.clear,
                    in: Capsule()
                )
                .padding(.horizontal, 12)
            }
            .buttonStyle(.plain)
        }

        Divider()
            .overlay(palette.outlineVariant.opacity(0.6))
            .padding(.vertical, 6)

        drawerActionRow(
            title: "Dodaj nowe konto",
            systemImage: "plus",
            palette: palette
        ) {
            showProfileMenu = false
            onClose()
            appState.showLoginSheet = true
        }

        drawerActionRow(
            title: "Zarządzaj profilami",
            systemImage: "person.2",
            palette: palette
        ) {
            showProfileMenu = false
            onSelect(.nav(.profileManager))
        }

        drawerActionRow(
            title: "Oznacz wszystko jako przeczytane",
            systemImage: "eye",
            badge: appState.unseenCounts.values.reduce(0, +),
            palette: palette
        ) {
            showProfileMenu = false
            onClose()
            Task { await appState.markEverythingAsRead() }
        }

        drawerActionRow(
            title: "Synchronizuj wszystko",
            systemImage: "arrow.triangle.2.circlepath",
            palette: palette
        ) {
            showProfileMenu = false
            onClose()
            Task { await appState.syncAllProfiles() }
        }
    }

    @ViewBuilder
    private func mainMenuSection(palette: SzkolnyPalette) -> some View {
        // Primary Szkolny.eu drawer items (`NavTarget.kt` order)
        drawerNavItem(.nav(.home), palette: palette)
        drawerNavItem(.nav(.timetable), badge: unseen(.lessonChange), palette: palette)
        drawerNavItem(.nav(.agenda), badge: unseen(.event), palette: palette)
        drawerNavItem(.nav(.grades), badge: unseen(.grade), palette: palette)
        drawerNavItem(.nav(.messages), badge: unseen(.message), palette: palette)
        drawerNavItem(.nav(.homework), badge: unseen(.homework), palette: palette)
        drawerNavItem(.nav(.behaviour), badge: unseen(.notice), palette: palette)
        drawerNavItem(.nav(.attendance), badge: unseen(.attendance), palette: palette)
        drawerNavItem(.nav(.announcements), badge: unseen(.announcement), palette: palette)

        Divider()
            .overlay(palette.outlineVariant.opacity(0.6))
            .padding(.vertical, 6)
            .padding(.horizontal, 16)

        // DRAWER_MORE section
        drawerNavItem(.nav(.notes), palette: palette)
        drawerNavItem(.nav(.teachers), palette: palette)
        drawerNavItem(.nav(.friends), palette: palette)
        drawerNavItem(.nav(.gradesCalculator), palette: palette)
        drawerNavItem(.nav(.search), palette: palette)

        Divider()
            .overlay(palette.outlineVariant.opacity(0.6))
            .padding(.vertical, 6)
            .padding(.horizontal, 16)

        // DRAWER_BOTTOM section
        drawerNavItem(.nav(.notifications), palette: palette)
        drawerNavItem(.bellSync, palette: palette)
        drawerNavItem(.nav(.settings), palette: palette)
        drawerNavItem(.about, palette: palette)
    }

    private func drawerNavItem(_ route: DestinationRoute, badge: Int = 0, palette: SzkolnyPalette) -> some View {
        let isSelected = activeRoute == route
        return Button {
            onSelect(route)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: isSelected ? route.activeSystemImage : route.systemImage)
                    .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                    .frame(width: 24)
                    .foregroundStyle(isSelected ? palette.onSecondaryContainer : palette.onSurfaceVariant)

                Text(route.title)
                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? palette.onSecondaryContainer : palette.onSurface)
                    .lineLimit(1)

                Spacer()

                if badge > 0 {
                    Text(badge > 99 ? "99+" : "\(badge)")
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(palette.onError)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(palette.error, in: Capsule())
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(
                isSelected ? palette.secondaryContainer : Color.clear,
                in: Capsule()
            )
            .padding(.horizontal, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func drawerActionRow(
        title: String,
        systemImage: String,
        badge: Int = 0,
        palette: SzkolnyPalette,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.system(size: 17))
                    .frame(width: 24)
                    .foregroundStyle(palette.onSurfaceVariant)

                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(palette.onSurface)
                    .lineLimit(1)

                Spacer()

                if badge > 0 {
                    Text("\(badge)")
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(palette.onError)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(palette.error, in: Capsule())
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func unseen(_ type: MetadataType) -> Int {
        appState.unseenCounts[type] ?? 0
    }
}

// MARK: - Profile Switcher Sheet (fallback when triggered from Settings/etc.)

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
