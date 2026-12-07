// szkolny-ios/Sources/SzkolnyApp/Features/Homework/HomeworkView.swift

import SwiftUI
import SzkolnyCore

public struct HomeworkView: View {
    @Environment(AppState.self) private var appState

    private enum HomeworkFilter: Int, CaseIterable, Identifiable {
        case todo = 0
        case overdue = 1
        case done = 2

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .todo: return "Do zrobienia"
            case .overdue: return "Zaległe"
            case .done: return "Wykonane"
            }
        }
    }

    @State private var selectedFilter: HomeworkFilter = .todo
    @State private var homeworkEvents: [EventFull] = []
    @State private var selectedHomework: EventFull?

    public init() {}

    public var body: some View {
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
            Picker("Filtr", selection: $selectedFilter) {
                Text("Do zrobienia (\(todoList.count))").tag(HomeworkFilter.todo)
                Text("Zaległe (\(overdueList.count))").tag(HomeworkFilter.overdue)
                Text("Wykonane (\(doneList.count))").tag(HomeworkFilter.done)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color(.secondarySystemGroupedBackground))

            if displayed.isEmpty {
                ScrollView {
                    EmptyStateView(
                        systemImage: selectedFilter == .done ? "checkmark.circle" : "book.closed",
                        title: emptyTitle,
                        subtitle: emptySubtitle
                    )
                    .padding(.top, 48)
                    .frame(maxWidth: .infinity)
                }
                .background(Color(.systemGroupedBackground))
                .refreshable {
                    await appState.syncActiveProfile(features: [.homework])
                }
            } else {
                List {
                    ForEach(displayed) { item in
                        HStack(alignment: .top, spacing: 12) {
                            Button {
                                toggleDone(item)
                            } label: {
                                Image(systemName: item.event.isDone ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(
                                        item.event.isDone
                                            ? AppTheme.accentColor(for: appState.settings.colorTheme)
                                            : .secondary
                                    )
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
                                            .foregroundStyle(.primary)
                                        if !item.seen {
                                            UnreadDotView()
                                        }
                                        Spacer()
                                        Text(item.event.schoolDate.formattedPL)
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(selectedFilter == .overdue ? .red : .secondary)
                                    }

                                    Text(item.event.topic)
                                        .font(.body)
                                        .strikethrough(item.event.isDone)
                                        .foregroundStyle(item.event.isDone ? .secondary : .primary)
                                        .lineLimit(3)

                                    HStack(spacing: 10) {
                                        if !item.teacherName.isEmpty {
                                            Label(item.teacherName, systemImage: "person")
                                        }
                                        let count = item.event.attachments.count
                                        if count > 0 {
                                            Label("\(count)", systemImage: "paperclip")
                                        }
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.insetGrouped)
                .refreshable {
                    await appState.syncActiveProfile(features: [.homework])
                }
            }
        }
        .navigationTitle("Zadania domowe")
        .toolbar {
            if homeworkEvents.contains(where: { !$0.seen }) {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task {
                            await appState.markSectionAsRead([.homework])
                            loadData()
                        }
                    } label: {
                        Image(systemName: "checkmark.circle.fill")
                    }
                    .accessibilityLabel("Oznacz zadania jako przeczytane")
                }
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
        case .overdue: return "Świetnie! Nie masz żadnych zaległych zadań domowych."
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
