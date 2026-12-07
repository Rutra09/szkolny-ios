// szkolny-ios/Sources/SzkolnyApp/Features/Messages/MessageComposeView.swift

import SwiftUI
import SzkolnyCore

public struct MessageComposeView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var selectedRecipients: [TeacherRecord]
    @State private var availableRecipients: [TeacherRecord] = []
    @State private var subject: String
    @State private var bodyText: String
    @State private var isLoadingRecipients: Bool = false
    @State private var isSending: Bool = false
    @State private var showRecipientPicker: Bool = false
    @State private var sendError: String?

    public init(
        initialRecipients: [TeacherRecord] = [],
        initialSubject: String = "",
        initialBody: String = ""
    ) {
        _selectedRecipients = State(initialValue: initialRecipients)
        _subject = State(initialValue: initialSubject)
        _bodyText = State(initialValue: initialBody)
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Odbiorcy") {
                    if selectedRecipients.isEmpty {
                        Button {
                            showRecipientPicker = true
                        } label: {
                            Label("Wybierz odbiorców", systemImage: "person.badge.plus")
                        }
                    } else {
                        ForEach(selectedRecipients) { teacher in
                            HStack {
                                ProfileAvatarView(name: teacher.fullName, size: 28)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(teacher.fullName)
                                        .font(.subheadline)
                                    let roles = teacher.roleDescriptions()
                                    if !roles.isEmpty {
                                        Text(roles.joined(separator: " • "))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Button {
                                    selectedRecipients.removeAll { $0.id == teacher.id }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Button {
                            showRecipientPicker = true
                        } label: {
                            Label("Dodaj odbiorcę", systemImage: "plus.circle")
                        }
                    }

                    if isLoadingRecipients {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                            Text("Pobieranie listy odbiorców...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Temat") {
                    TextField("Temat wiadomości", text: $subject)
                }

                Section("Treść") {
                    ZStack(alignment: .topLeading) {
                        if bodyText.isEmpty {
                            Text("Wpisz treść wiadomości...")
                                .foregroundStyle(.tertiary)
                                .padding(.top, 8)
                                .padding(.leading, 4)
                        }
                        TextEditor(text: $bodyText)
                            .frame(minHeight: 180)
                    }
                }
            }
            .navigationTitle("Nowa wiadomość")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSending {
                        ProgressView()
                    } else {
                        Button("Wyślij") {
                            Task { await send() }
                        }
                        .disabled(!canSend)
                    }
                }
            }
            .sheet(isPresented: $showRecipientPicker) {
                RecipientPickerSheet(
                    recipients: availableRecipients,
                    selectedRecipients: $selectedRecipients
                )
            }
            .alert("Nie udało się wysłać wiadomości", isPresented: Binding(
                get: { sendError != nil },
                set: { if !$0 { sendError = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(sendError ?? "")
            }
            .task {
                await loadRecipients()
            }
        }
    }

    private var canSend: Bool {
        !selectedRecipients.isEmpty &&
        !subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !isSending
    }

    private func loadRecipients() async {
        isLoadingRecipients = true
        let fetched = await appState.loadRecipients()
        if !fetched.isEmpty {
            availableRecipients = fetched
        } else if let profileId = appState.activeProfile?.id {
            availableRecipients = (try? appState.schoolMetaRepo.teachers(profileId: profileId)) ?? []
        }
        isLoadingRecipients = false
    }

    private func send() async {
        isSending = true
        defer { isSending = false }
        let ok = await appState.sendMessage(
            recipients: selectedRecipients,
            subject: subject.trimmingCharacters(in: .whitespacesAndNewlines),
            text: bodyText
        )
        if ok {
            dismiss()
        } else {
            sendError = "Sprawdź połączenie z internetem i spróbuj ponownie."
        }
    }
}

private struct RecipientPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let recipients: [TeacherRecord]
    @Binding var selectedRecipients: [TeacherRecord]
    @State private var searchText: String = ""

    var body: some View {
        NavigationStack {
            Group {
                if filteredRecipients.isEmpty {
                    EmptyStateView(
                        systemImage: "person.slash",
                        title: "Brak odbiorców",
                        subtitle: "Nie znaleziono pasujących nauczycieli lub pracowników szkoły."
                    )
                } else {
                    List(filteredRecipients) { teacher in
                        let isSelected = selectedRecipients.contains(where: { $0.id == teacher.id })
                        Button {
                            toggleSelection(teacher)
                        } label: {
                            HStack(spacing: 12) {
                                ProfileAvatarView(name: teacher.fullName, size: 34)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(teacher.fullName)
                                        .font(.body)
                                        .foregroundStyle(.primary)
                                    let roles = teacher.roleDescriptions()
                                    if !roles.isEmpty {
                                        Text(roles.joined(separator: " • "))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Wybierz odbiorców")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Szukaj nauczyciela...")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gotowe") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var filteredRecipients: [TeacherRecord] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return recipients }
        return recipients.filter { teacher in
            teacher.fullName.localizedCaseInsensitiveContains(query) ||
            teacher.roleDescriptions().joined(separator: " ").localizedCaseInsensitiveContains(query)
        }
    }

    private func toggleSelection(_ teacher: TeacherRecord) {
        if let idx = selectedRecipients.firstIndex(where: { $0.id == teacher.id }) {
            selectedRecipients.remove(at: idx)
        } else {
            selectedRecipients.append(teacher)
        }
    }
}
