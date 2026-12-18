// szkolny-ios/Sources/SzkolnyApp/Features/Agenda/AgendaView.swift

import SwiftUI
import SzkolnyCore

public struct AgendaView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    private enum ViewMode: Int, CaseIterable, Identifiable {
        case calendar = 0
        case list = 1

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .calendar: return "Kalendarz"
            case .list: return "Lista"
            }
        }
    }

    @State private var viewMode: ViewMode = .calendar
    @State private var displayedMonthStart: SchoolDate = {
        let today = SchoolDate.today()
        return SchoolDate(year: today.year, month: today.month, day: 1)
    }()
    @State private var selectedDate: SchoolDate = SchoolDate.today()
    @State private var selectedTypeFilter: Int64? = nil
    @State private var showPastInList = false

    @State private var allEvents: [EventFull] = []
    @State private var selectedEvent: EventFull?
    @State private var showAddEventSheet = false

    public init() {}

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        let filteredEvents = allEvents.filter { item in
            selectedTypeFilter == nil || item.event.type == selectedTypeFilter
        }

        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                SzkolnyM3TabBar(
                    tabs: ViewMode.allCases,
                    selection: $viewMode,
                    title: \.title
                )

                filterChipsBar(palette: palette)

                Divider()
                    .overlay(palette.outlineVariant.opacity(0.5))

                switch viewMode {
                case .calendar:
                    calendarView(events: filteredEvents, palette: palette)
                case .list:
                    chronologicalListView(events: filteredEvents, palette: palette)
                }
            }
            .background(palette.background)

            SzkolnyFAB(
                systemImage: "plus",
                accessibilityLabel: "Dodaj wydarzenie"
            ) {
                showAddEventSheet = true
            }
            .padding(.trailing, 16)
            .padding(.bottom, 16)
        }
        .navigationTitle("Terminarz")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if allEvents.contains(where: { !$0.seen }) {
                    Button {
                        Task {
                            await appState.markSectionAsRead([.event, .homework])
                            loadData()
                        }
                    } label: {
                        Image(systemName: "eye")
                    }
                    .accessibilityLabel("Oznacz wydarzenia jako przeczytane")
                }

                if viewMode == .list {
                    Button {
                        showPastInList.toggle()
                    } label: {
                        Image(systemName: showPastInList ? "clock.arrow.circlepath" : "calendar.badge.clock")
                    }
                    .accessibilityLabel(showPastInList ? "Ukryj przeszłe" : "Pokaż przeszłe")
                }

                Button {
                    Task { await appState.syncActiveProfile(features: [.agenda, .homework]) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(appState.isSyncing)
                .accessibilityLabel("Synchronizuj terminarz")
            }
        }
        .sheet(item: $selectedEvent) { item in
            EventDetailSheet(event: item)
        }
        .sheet(isPresented: $showAddEventSheet) {
            AddEventSheet(defaultDate: selectedDate)
        }
        .onAppear {
            loadData()
        }
        .onChange(of: appState.dataVersion) { _, _ in
            loadData()
        }
        .onChange(of: appState.activeProfile?.id) { _, _ in
            loadData()
        }
    }

    private func filterChipsBar(palette: SzkolnyPalette) -> some View {
        let uniqueTypes = distinctTypes(from: allEvents)

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(
                    title: "Wszystkie",
                    color: palette.primary,
                    isSelected: selectedTypeFilter == nil,
                    palette: palette
                ) {
                    selectedTypeFilter = nil
                }

                ForEach(uniqueTypes, id: \.type) { entry in
                    filterChip(
                        title: entry.name,
                        color: Color(argbHex: entry.color),
                        isSelected: selectedTypeFilter == entry.type,
                        palette: palette
                    ) {
                        selectedTypeFilter = (selectedTypeFilter == entry.type) ? nil : entry.type
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(palette.surfaceContainerLow)
    }

    private func filterChip(
        title: String,
        color: Color,
        isSelected: Bool,
        palette: SzkolnyPalette,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle()
                    .fill(isSelected ? Color.white : color)
                    .frame(width: 8, height: 8)
                Text(title)
                    .font(.caption.weight(.medium))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? color : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(isSelected ? Color.clear : palette.outline.opacity(0.6), lineWidth: 1)
            )
            .foregroundStyle(isSelected ? Color.white : palette.onSurface)
        }
        .buttonStyle(.plain)
    }

    private func calendarView(events: [EventFull], palette: SzkolnyPalette) -> some View {
        let eventsByDate = Dictionary(grouping: events, by: { $0.event.date })
        let dayEvents = eventsByDate[selectedDate.value] ?? []

        return ScrollView {
            VStack(spacing: 14) {
                monthCalendarCard(eventsByDate: eventsByDate, palette: palette)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("\(selectedDate.weekdayNamePL), \(selectedDate.formattedPL)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.primary)
                        Spacer()
                        Text("\(dayEvents.count) wyd.")
                            .font(.caption)
                            .foregroundStyle(palette.onSurfaceVariant)
                    }
                    .padding(.horizontal, 4)

                    if dayEvents.isEmpty {
                        Text("Brak wydarzeń tego dnia.")
                            .font(.subheadline)
                            .foregroundStyle(palette.onSurfaceVariant)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 12)
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(dayEvents) { item in
                                Button {
                                    selectedEvent = item
                                } label: {
                                    SzkolnyAgendaEventCard(item: item, palette: palette)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 88)
        }
        .refreshable {
            await appState.syncActiveProfile(features: [.agenda, .homework])
        }
    }

    private func monthCalendarCard(eventsByDate: [Int: [EventFull]], palette: SzkolnyPalette) -> some View {
        let cal = SchoolDate.polishCalendar
        let daysInMonth = cal.range(of: .day, in: .month, for: displayedMonthStart.asDate)?.count ?? 30
        let firstWeekdayOffset = displayedMonthStart.weekdayIndex
        let today = SchoolDate.today()
        let weekdayHeaders = ["Pn", "Wt", "Śr", "Cz", "Pt", "So", "Nd"]

        return VStack(spacing: 10) {
            HStack {
                Button {
                    shiftMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .foregroundStyle(palette.onSurfaceVariant)
                        .padding(6)
                }
                .buttonStyle(.plain)

                Spacer()

                Text(monthTitle(for: displayedMonthStart))
                    .font(.headline)
                    .foregroundStyle(palette.primary)

                Spacer()

                Button {
                    let t = SchoolDate.today()
                    displayedMonthStart = SchoolDate(year: t.year, month: t.month, day: 1)
                    selectedDate = t
                } label: {
                    Text("Dziś")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.onSecondaryContainer)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(palette.secondaryContainer, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    shiftMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .foregroundStyle(palette.onSurfaceVariant)
                        .padding(6)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 0) {
                ForEach(weekdayHeaders, id: \.self) { label in
                    Text(label)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.onSurfaceVariant)
                        .frame(maxWidth: .infinity)
                }
            }

            let totalCells = firstWeekdayOffset + daysInMonth
            let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(0..<totalCells, id: \.self) { index in
                    if index < firstWeekdayOffset {
                        Color.clear.frame(height: 40)
                    } else {
                        let dayNum = index - firstWeekdayOffset + 1
                        let cellDate = SchoolDate(year: displayedMonthStart.year, month: displayedMonthStart.month, day: dayNum)
                        let cellEvents = eventsByDate[cellDate.value] ?? []
                        let isSelected = cellDate == selectedDate
                        let isToday = cellDate == today

                        Button {
                            selectedDate = cellDate
                        } label: {
                            VStack(spacing: 3) {
                                Text("\(dayNum)")
                                    .font(.subheadline.weight(isSelected || isToday ? .bold : .regular))
                                    .foregroundStyle(isSelected ? palette.onPrimary : (isToday ? palette.primary : palette.onSurface))

                                HStack(spacing: 2) {
                                    ForEach(Array(cellEvents.prefix(3).enumerated()), id: \.offset) { _, ev in
                                        Circle()
                                            .fill(isSelected ? palette.onPrimary : Color(argbHex: ev.typeColor))
                                            .frame(width: 5, height: 5)
                                    }
                                }
                                .frame(height: 6)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(
                                Circle()
                                    .fill(isSelected ? palette.primary : (isToday ? palette.secondaryContainer : Color.clear))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(14)
        .background(
            palette.surfaceContainerHigh,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }

    private func chronologicalListView(events: [EventFull], palette: SzkolnyPalette) -> some View {
        let today = SchoolDate.today()
        let filtered = showPastInList ? events : events.filter { $0.event.schoolDate >= today }
        let grouped = Dictionary(grouping: filtered, by: { $0.event.date })
        let sortedDates = grouped.keys.sorted()

        return Group {
            if sortedDates.isEmpty {
                ScrollView {
                    EmptyStateView(
                        systemImage: "calendar",
                        title: "Brak nadchodzących wydarzeń",
                        subtitle: showPastInList
                            ? "Brak zapisanych wydarzeń w terminarzu."
                            : "Brak nadchodzących sprawdzianów, zadań i wydarzeń."
                    )
                    .padding(.top, 48)
                }
                .refreshable {
                    await appState.syncActiveProfile(features: [.agenda, .homework])
                }
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(sortedDates, id: \.self) { dateVal in
                            let date = SchoolDate(value: dateVal)
                            let dayItems = grouped[dateVal] ?? []

                            VStack(alignment: .leading, spacing: 6) {
                                Text("\(date.weekdayNamePL), \(date.formattedPL)")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.primary)
                                    .padding(.horizontal, 4)

                                ForEach(dayItems) { item in
                                    Button {
                                        selectedEvent = item
                                    } label: {
                                        SzkolnyAgendaEventCard(item: item, palette: palette)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
                    .padding(.bottom, 88)
                }
                .refreshable {
                    await appState.syncActiveProfile(features: [.agenda, .homework])
                }
            }
        }
    }

    private func shiftMonth(by delta: Int) {
        let cal = SchoolDate.polishCalendar
        if let shifted = cal.date(byAdding: .month, value: delta, to: displayedMonthStart.asDate) {
            let newStart = SchoolDate.from(date: shifted)
            displayedMonthStart = SchoolDate(year: newStart.year, month: newStart.month, day: 1)
        }
    }

    private func monthTitle(for date: SchoolDate) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "pl_PL")
        df.timeZone = SchoolDate.warsawTimeZone
        df.dateFormat = "LLLL yyyy"
        return df.string(from: date.asDate).capitalized
    }

    private func distinctTypes(from events: [EventFull]) -> [(type: Int64, name: String, color: Int)] {
        var seenTypes: Set<Int64> = []
        var result: [(type: Int64, name: String, color: Int)] = []
        for ev in events {
            if seenTypes.insert(ev.event.type).inserted {
                result.append((ev.event.type, ev.typeName, ev.typeColor))
            }
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func loadData() {
        guard let profile = appState.activeProfile else {
            allEvents = []
            return
        }
        allEvents = (try? appState.agendaRepo.events(profileId: profile.id)) ?? []
    }
}

/// Exact SwiftUI port of `szkolny-android/res/layout/agenda_event_item.xml`:
/// 8dp rounded card with tinted event-type fill, colored 1.5pt outline, and top-right red unread circle.
private struct SzkolnyAgendaEventCard: View {
    let item: EventFull
    let palette: SzkolnyPalette

    var body: some View {
        let tint = Color(argbHex: item.typeColor)

        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 5) {
                Text(headlineText)
                    .font(.body.weight(.medium))
                    .strikethrough(item.event.isDone)
                    .foregroundStyle(item.event.isDone ? palette.onSurfaceVariant : palette.onSurface)
                    .lineLimit(3)
                    .padding(.trailing, !item.seen ? 18 : 0)

                if !subtitleText.isEmpty {
                    Text(subtitleText)
                        .font(.caption)
                        .foregroundStyle(palette.onSurfaceVariant)
                        .lineLimit(2)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                tint.opacity(0.16),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(tint.opacity(0.85), lineWidth: 1.5)
            )

            if !item.seen {
                UnreadDotView(size: 10)
                    .padding(8)
            }
        }
    }

    private var headlineText: String {
        if item.event.topic.isEmpty {
            return item.typeName
        }
        return "\(item.typeName) – \(item.event.topic)"
    }

    private var subtitleText: String {
        var parts: [String] = []
        if let time = item.event.schoolTime?.formattedHM {
            parts.append(time)
        }
        if !item.subjectName.isEmpty {
            parts.append(item.subjectName)
        }
        if !item.teacherName.isEmpty {
            parts.append(item.teacherName)
        }
        if item.event.isDone {
            parts.append("Wykonane")
        } else if item.event.addedManually {
            parts.append("Własne")
        }
        return parts.joined(separator: ", ")
    }
}
