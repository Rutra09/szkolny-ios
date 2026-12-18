// szkolny-ios/Sources/SzkolnyApp/Features/Homework/HomeworkView.swift

import SwiftUI
import SzkolnyCore

public struct HomeworkView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    private enum HomeworkFilter: Int, CaseIterable, Identifiable {
        case todo = 0
        case overdue = 1
        case done = 2

        var id: Int { rawValue }
    }

    @State private var selectedFilter: HomeworkFilter = .todo
    @State private var homeworkEvents: [EventFull] = []
    @State private var selectedHomework: EventFull?

    public init() {}

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        let today = SchoolDate.today()
        let todoList = homeworkEvents.filter { !$0.event.isDone && $0.event.schoolDate >= today }
        let overdueList = homeworkEvents.filter { !$0.event.isDone && $0.event.schoolDate < today }
        let doneList = homeworkEvents.filter { $0.event.isDone }

        let displayed: [EventFull] = {
            switch selectedFilter {
            case .todo: return todoList
            case .overdue: return overdueList.sorted { $0.event.date > $1.event.date }
            case .done: return doneList.sorted { $0.event.date > $1.event.date }
            }
        }()

        VStack(spacing: 0) {
            SzkolnyM3TabBar(
                tabs: HomeworkFilter.allCases,
                selection: $selectedFilter
            ) { filter in
                switch filter {
                case .todo: return "Aktualne (\(todoList.count))"
                case .overdue: return "Zaległe (\(overdueList.count))"
                case .done: return "Wykonane (\(doneList.count))"
                }
            }

            if displayed.isEmpty {
                ScrollView {
                    EmptyStateView(
                        systemImage: selectedFilter == .done ? "checkmark.circle" : "book",
                        title: emptyTitle,
                        subtitle: emptySubtitle
                    )
                    .padding(.top, 48)
                }
                .refreshable {
                    await appState.syncActiveProfile(features: [.homework])
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(displayed) { item in
                            HStack(alignment: .top, spacing: 12) {
                                Button {
                                    toggleDone(item)
                                } label: {
                                    Image(systemName: item.event.isDone ? "checkmark.square.fill" : "square")
                                        .font(.title3)
                                        .foregroundStyle(item.event.isDone ? palette.primary : palette.onSurfaceVariant)
                                }
                                .buttonStyle(.plain)
                                .padding(.top, 2)

                                Button {
                                    selectedHomework = item
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 6) {
                                            Text(item.subjectName.isEmpty ? "Zadanie domowe" : item.subjectName)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(palette.primary)
                                            if !item.seen {
                                                UnreadDotView(size: 9)
                                            }
                                            Spacer()
                                            Text(item.event.schoolDate.formattedPL)
                                                .font(.caption.monospacedDigit())
                                                .foregroundStyle(selectedFilter == .overdue ? palette.error : palette.onSurfaceVariant)
                                        }

                                        Text(item.event.topic)
                                            .font(.body)
                                            .strikethrough(item.event.isDone)
                                            .foregroundStyle(item.event.isDone ? palette.onSurfaceVariant : palette.onSurface)
                                            .lineLimit(3)
                                            .frame(maxWidth: .infinity, alignment: .leading)

                                        HStack(spacing: 10) {
                                            if !item.teacherName.isEmpty {
                                                Text(item.teacherName)
                                            }
                                            let count = item.event.attachments.count
                                            if count > 0 {
                                                Label("\(count)", systemImage: "paperclip")
                                            }
                                        }
                                        .font(.caption)
                                        .foregroundStyle(palette.onSurfaceVariant)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)

                            Divider()
                                .overlay(palette.outlineVariant.opacity(0.45))
                                .padding(.leading, 48)
                        }
                    }
                    .padding(.bottom, 24)
                }
                .refreshable {
                    await appState.syncActiveProfile(features: [.homework])
                }
            }
        }
        .background(palette.background)
        .navigationTitle("Zadania domowe")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if homeworkEvents.contains(where: { !$0.seen }) {
                    Button {
                        Task {
                            await appState.markSectionAsRead([.homework])
                            loadData()
                        }
                    } label: {
                        Image(systemName: "eye")
                    }
                    .accessibilityLabel("Oznacz zadania jako przeczytane")
                }

                Button {
                    Task { await appState.syncActiveProfile(features: [.homework]) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(appState.isSyncing)
                .accessibilityLabel("Synchronizuj zadania")
            }
        }
        .sheet(item: $selectedHomework) { item in
            HomeworkDetailSheet(event: item)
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

    private var emptyTitle: String {
        switch selectedFilter {
        case .todo: return "Brak zadań do zrobienia"
        case .overdue: return "Brak zaległych zadań"
        case .done: return "Brak wykonanych zadań"
        }
    }

    private var emptySubtitle: String {
        switch selectedFilter {
        case .todo: return "Wszystkie nadchodzące zadania domowe zostały ukończone."
        case .overdue: return "Nie masz żadnych zaległych zadań domowych."
        case .done: return "Ukończone zadania domowe pojawią się w tej zakładce."
        }
    }

    private func toggleDone(_ item: EventFull) {
        try? appState.agendaRepo.setHomeworkDone(
            profileId: item.event.profileId,
            eventId: item.event.id,
            done: !item.event.isDone
        )
        appState.notifyDataChanged()
    }

    private func loadData() {
        guard let profile = appState.activeProfile else {
            homeworkEvents = []
            return
        }
        homeworkEvents = (try? appState.agendaRepo.events(profileId: profile.id, onlyHomework: true)) ?? []
    }
}
