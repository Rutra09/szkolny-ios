// szkolny-ios/Sources/SzkolnyApp/Features/Agenda/AgendaView.swift

import SwiftUI
import SzkolnyCore

public struct AgendaView: View {
    @Environment(AppState.self) private var appState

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
        let filteredEvents = allEvents.filter { item in
            selectedTypeFilter == nil || item.event.type == selectedTypeFilter
        }

        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Picker("Tryb widoku", selection: $viewMode) {
                    ForEach(ViewMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)

                filterChipsBar
            }
            .padding(.vertical, 10)
            .background(Color(.secondarySystemGroupedBackground))

            Divider()

            switch viewMode {
            case .calendar:
                calendarView(events: filteredEvents)
            case .list:
                chronologicalListView(events: filteredEvents)
            }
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
                        Image(systemName: "checkmark.circle.fill")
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
                    showAddEventSheet = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Dodaj wydarzenie")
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

    private var filterChipsBar: some View {
        let uniqueTypes = distinctTypes(from: allEvents)
        let accent = AppTheme.accentColor(for: appState.settings.colorTheme)

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(
                    title: "Wszystkie",
                    color: accent,
                    isSelected: selectedTypeFilter == nil
                ) {
                    selectedTypeFilter = nil
                }

                ForEach(uniqueTypes, id: \.type) { entry in
                    filterChip(
                        title: entry.name,
                        color: Color(argbHex: entry.color),
                        isSelected: selectedTypeFilter == entry.type
                    ) {
                        selectedTypeFilter = (selectedTypeFilter == entry.type) ? nil : entry.type
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func filterChip(title: String, color: Color, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle()
                    .fill(isSelected ? Color.white : color)
                    .frame(width: 8, height: 8)
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(isSelected ? color : Color(.tertiarySystemGroupedBackground))
            )
            .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func calendarView(events: [EventFull]) -> some View {
        let eventsByDate = Dictionary(grouping: events, by: { $0.event.date })
        let dayEvents = eventsByDate[selectedDate.value] ?? []

        return ScrollView {
            VStack(spacing: 16) {
                monthCalendarCard(eventsByDate: eventsByDate)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("\(selectedDate.weekdayNamePL), \(selectedDate.formattedPL)")
                            .font(.headline)
                        Spacer()
                        Text("\(dayEvents.count) wyd.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 4)

                    if dayEvents.isEmpty {
                        EmptyStateView(
                            systemImage: "calendar",
                            title: "Brak wydarzeń tego dnia",
                            subtitle: "Naciśnij +, aby dodać własne wydarzenie lub sprawdzian."
                        )
                        .padding(.vertical, 16)
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(dayEvents) { item in
                                Button {
                                    selectedEvent = item
                                } label: {
                                    AgendaEventRow(item: item)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .refreshable {
            await appState.syncActiveProfile(features: [.agenda, .homework])
        }
    }

    private func monthCalendarCard(eventsByDate: [Int: [EventFull]]) -> some View {
        let cal = SchoolDate.polishCalendar
        let daysInMonth = cal.range(of: .day, in: .month, for: displayedMonthStart.asDate)?.count ?? 30
        let firstWeekdayOffset = displayedMonthStart.weekdayIndex
        let today = SchoolDate.today()
        let accent = AppTheme.accentColor(for: appState.settings.colorTheme)
        let weekdayHeaders = ["Pn", "Wt", "Śr", "Cz", "Pt", "So", "Nd"]

        return VStack(spacing: 12) {
            HStack {
                Button {
                    shiftMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .padding(6)
                }
                .buttonStyle(.plain)

                Spacer()

                Text(monthTitle(for: displayedMonthStart))
                    .font(.headline)

                Spacer()

                Button {
                    let t = SchoolDate.today()
                    displayedMonthStart = SchoolDate(year: t.year, month: t.month, day: 1)
                    selectedDate = t
                } label: {
                    Text("Dziś")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(accent.opacity(0.14), in: Capsule())
                        .foregroundStyle(accent)
                }
                .buttonStyle(.plain)

                Button {
                    shiftMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .padding(6)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 0) {
                ForEach(weekdayHeaders, id: \.self) { label in
                    Text(label)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            let totalCells = firstWeekdayOffset + daysInMonth
            let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(0..<totalCells, id: \.self) { index in
                    if index < firstWeekdayOffset {
                        Color.clear
                            .frame(height: 40)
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
                                    .foregroundStyle(isSelected ? .white : (isToday ? accent : .primary))

                                HStack(spacing: 2) {
                                    ForEach(Array(cellEvents.prefix(3).enumerated()), id: \.offset) { _, ev in
                                        Circle()
                                            .fill(isSelected ? Color.white : Color(argbHex: ev.typeColor))
                                            .frame(width: 5, height: 5)
                                    }
                                }
                                .frame(height: 6)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isSelected ? accent : (isToday ? accent.opacity(0.12) : Color.clear))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func chronologicalListView(events: [EventFull]) -> some View {
        let today = SchoolDate.today()
        let filtered = showPastInList ? events : events.filter { $0.event.schoolDate >= today }
        let grouped = Dictionary(grouping: filtered, by: { $0.event.date })
        let sortedDates = grouped.keys.sorted()

        return Group {
            if sortedDates.isEmpty {
                ScrollView {
                    EmptyStateView(
                        systemImage: "calendar.badge.checkmark",
                        title: "Brak nadchodzących wydarzeń",
                        subtitle: showPastInList
                            ? "Brak zapisanych wydarzeń w terminarzu."
                            : "Brak nadchodzących sprawdzianów, zadań i wydarzeń."
                    )
                    .padding(.top, 48)
                    .frame(maxWidth: .infinity)
                }
                .background(Color(.systemGroupedBackground))
                .refreshable {
                    await appState.syncActiveProfile(features: [.agenda, .homework])
                }
            } else {
                List {
                    ForEach(sortedDates, id: \.self) { dateVal in
                        let date = SchoolDate(value: dateVal)
                        let dayItems = grouped[dateVal] ?? []

                        Section {
                            ForEach(dayItems) { item in
                                Button {
                                    selectedEvent = item
                                } label: {
                                    AgendaEventRow(item: item, embeddedInList: true)
                                }
                                .buttonStyle(.plain)
                            }
                        } header: {
                            Text("\(date.weekdayNamePL), \(date.formattedPL)")
                        }
                    }
                }
                .listStyle(.insetGrouped)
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

private struct AgendaEventRow: View {
    let item: EventFull
    var embeddedInList: Bool = false

    var body: some View {
        let content = HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(argbHex: item.typeColor))
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.typeName)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color(argbHex: item.typeColor).opacity(0.16), in: Capsule())
                        .foregroundStyle(Color(argbHex: item.typeColor))

                    if !item.subjectName.isEmpty {
                        Text(item.subjectName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    if !item.seen {
                        UnreadDotView()
                    }

                    Spacer()

                    if let time = item.event.schoolTime?.formattedHM {
                        Text(time)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                Text(item.event.topic)
                    .font(.subheadline.weight(.medium))
                    .strikethrough(item.event.isDone)
                    .foregroundStyle(item.event.isDone ? .secondary : .primary)
                    .lineLimit(3)

                HStack(spacing: 10) {
                    if !item.teacherName.isEmpty {
                        Label(item.teacherName, systemImage: "person")
                    }
                    if item.event.addedManually {
                        Label("Własne", systemImage: "square.and.pencil")
                    }
                    if item.event.isDone {
                        Label("Ukończono", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)

        if embeddedInList {
            content
        } else {
            content
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}
