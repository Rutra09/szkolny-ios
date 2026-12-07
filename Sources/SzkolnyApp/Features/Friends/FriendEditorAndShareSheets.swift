// szkolny-ios/Sources/SzkolnyApp/Features/Friends/FriendEditorAndShareSheets.swift

import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import SzkolnyCore
#if canImport(UIKit)
import UIKit
#endif

public struct ShareMyTimetableSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var shareCode: String = ""
    @State private var slotCount: Int = 0
    @State private var copied = false

    private let ciContext = CIContext()

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if shareCode.isEmpty {
                        EmptyStateView(
                            systemImage: "calendar.badge.exclamationmark",
                            title: "Brak zsynchronizowanego planu",
                            subtitle: "Zsynchronizuj plan lekcji w bieżącym tygodniu, aby wygenerować kod udostępniania."
                        )
                        .padding(.top, 36)
                    } else {
                        if let qrImage = generateQRCode(from: shareCode) {
                            qrImage
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 220, height: 220)
                                .padding(16)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
                        }

                        VStack(spacing: 4) {
                            Text(appState.activeProfile?.studentNameLong ?? "Mój plan")
                                .font(.headline)
                            Text("Zapisanych zajęć w tygodniu: \(slotCount) • bez żadnych haseł ani ocen")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Kod planu")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)

                            Text(shareCode)
                                .font(.caption2.monospaced())
                                .textSelection(.enabled)
                                .lineLimit(4)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        HStack(spacing: 12) {
                            Button {
                                #if canImport(UIKit)
                                UIPasteboard.general.string = shareCode
                                #endif
                                copied = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                    copied = false
                                }
                            } label: {
                                Label(copied ? "Skopiowano!" : "Kopiuj kod", systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(copied ? .green : .accentColor)

                            ShareLink(
                                item: shareCode,
                                subject: Text("Mój plan lekcji w Szkolny.eu"),
                                message: Text("Wklej ten kod w aplikacji Szkolny.eu -> Znajomi:")
                            ) {
                                Label("Udostępnij", systemImage: "square.and.arrow.up")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding()
            }
            .background(AppTheme.pageBackground)
            .navigationTitle("Udostępnij plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zamknij") { dismiss() }
                }
            }
            .onAppear {
                buildShareCode()
            }
        }
    }

    private func buildShareCode() {
        guard let profile = appState.activeProfile else {
            shareCode = ""
            return
        }
        let monday = SchoolDate.today().mondayOfWeek()
        let sunday = monday.addingDays(6)
        let raw = (try? appState.timetableRepo.lessons(profileId: profile.id, from: monday, to: sunday)) ?? []
        let manual = (try? appState.timetableRepo.manualEntries(profileId: profile.id)) ?? []
        let subjects = (try? appState.schoolMetaRepo.subjectsMap(profileId: profile.id)) ?? [:]
        let teachersList = (try? appState.schoolMetaRepo.teachers(profileId: profile.id)) ?? []
        let teachers = Dictionary(uniqueKeysWithValues: teachersList.map { ($0.id, $0) })
        let teamsList = (try? appState.schoolMetaRepo.teams(profileId: profile.id)) ?? []
        let teams = Dictionary(uniqueKeysWithValues: teamsList.map { ($0.id, $0) })

        var expandedWeek: [LessonFull] = []
        for offset in 0..<7 {
            let day = monday.addingDays(offset)
            let dayList = appState.timetableManager.lessonsForDay(
                date: day,
                lessons: raw,
                manualEntries: manual,
                subjects: subjects,
                teachers: teachers,
                teams: teams
            )
            expandedWeek.append(contentsOf: dayList)
        }

        let payload = FriendTimetableHelper.buildSharePayload(profile: profile, weekLessons: expandedWeek)
        slotCount = payload.slots.count
        shareCode = payload.encodeShareCode() ?? ""
    }

    private func generateQRCode(from text: String) -> Image? {
        #if canImport(UIKit)
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "L"
        guard let outputImage = filter.outputImage else { return nil }
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        guard let cgImage = ciContext.createCGImage(scaled, from: scaled.extent) else { return nil }
        return Image(uiImage: UIImage(cgImage: cgImage))
        #else
        return nil
        #endif
    }
}

public struct ImportFriendCodeSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var codeInput: String = ""
    @State private var nickname: String = ""
    @State private var errorMessage: String?

    public init() {}

    public var body: some View {
        let decoded = FriendSharePayload.decodeShareCode(codeInput)

        NavigationStack {
            Form {
                Section {
                    ZStack(alignment: .topLeading) {
                        if codeInput.isEmpty {
                            Text("Wklej tutaj kod zaczynający się od SZKOLNY1:...")
                                .foregroundStyle(.tertiary)
                                .padding(.top, 8)
                                .padding(.leading, 4)
                        }
                        TextEditor(text: $codeInput)
                            .font(.caption.monospaced())
                            .frame(minHeight: 110)
                    }

                    Button {
                        #if canImport(UIKit)
                        if let paste = UIPasteboard.general.string {
                            codeInput = paste
                        }
                        #endif
                    } label: {
                        Label("Wklej ze schowka", systemImage: "doc.on.clipboard")
                    }
                } header: {
                    Text("Kod planu znajomego")
                }

                if let decoded {
                    Section("Podgląd") {
                        HStack(spacing: 12) {
                            ProfileAvatarView(name: decoded.name, size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(decoded.name)
                                    .font(.headline)
                                if let cls = decoded.cls, !cls.isEmpty {
                                    Text("Klasa \(cls) • \(decoded.slots.count) lekcji")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                } else {
                                    Text("\(decoded.slots.count) lekcji w tygodniu")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }

                        TextField("Pseudonim (opcjonalnie)", text: $nickname)
                    }
                } else if !codeInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Section {
                        Label("Nieprawidłowy format kodu. Poproś o kod zaczynający się od SZKOLNY1:", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Importuj plan znajomego")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Dodaj") {
                        if let decoded {
                            importFriend(decoded)
                        }
                    }
                    .disabled(decoded == nil)
                }
            }
        }
    }

    private func importFriend(_ payload: FriendSharePayload) {
        guard let profileId = appState.activeProfile?.id else {
            errorMessage = "Brak aktywnego profilu."
            return
        }
        let cleanedNick = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        let friend = FriendRecord(
            profileId: profileId,
            name: payload.name,
            nickname: cleanedNick.isEmpty ? nil : cleanedNick,
            className: payload.cls,
            schoolName: payload.sch,
            timetable: payload.lessonSlots
        )
        do {
            try appState.userContentRepo.saveFriend(friend)
            appState.notifyDataChanged()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

public struct FriendEditorSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    private let existingFriend: FriendRecord?

    @State private var name: String
    @State private var nickname: String
    @State private var className: String
    @State private var schoolName: String
    @State private var phone: String
    @State private var email: String
    @State private var notes: String

    public init(existingFriend: FriendRecord? = nil) {
        self.existingFriend = existingFriend
        _name = State(initialValue: existingFriend?.name ?? "")
        _nickname = State(initialValue: existingFriend?.nickname ?? "")
        _className = State(initialValue: existingFriend?.className ?? "")
        _schoolName = State(initialValue: existingFriend?.schoolName ?? "")
        _phone = State(initialValue: existingFriend?.phone ?? "")
        _email = State(initialValue: existingFriend?.email ?? "")
        _notes = State(initialValue: existingFriend?.notes ?? "")
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Dane podstawowe") {
                    TextField("Imię i nazwisko", text: $name)
                    TextField("Ksywka / opis (opcjonalnie)", text: $nickname)
                    TextField("Klasa (np. 3B)", text: $className)
                    TextField("Szkoła (opcjonalnie)", text: $schoolName)
                }

                Section("Kontakt (opcjonalnie)") {
                    TextField("Telefon", text: $phone)
                        .keyboardType(.phonePad)
                    TextField("E-mail", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                }

                Section("Notatka") {
                    TextField("Dodatkowe informacje...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle(existingFriend == nil ? "Nowy znajomy" : "Edytuj znajomego")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zapisz") {
                        save()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func save() {
        guard let profileId = existingFriend?.profileId ?? appState.activeProfile?.id else {
            dismiss()
            return
        }
        let record = FriendRecord(
            id: existingFriend?.id ?? Int64(Date().timeIntervalSince1970 * 1000),
            profileId: profileId,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            nickname: emptyToNil(nickname),
            className: emptyToNil(className),
            schoolName: emptyToNil(schoolName),
            phone: emptyToNil(phone),
            email: emptyToNil(email),
            avatarColorHex: existingFriend?.avatarColorHex ?? 0xFF1976D2,
            notes: emptyToNil(notes),
            timetable: existingFriend?.timetable ?? [],
            addedDate: existingFriend?.addedDate ?? Int64(Date().timeIntervalSince1970 * 1000)
        )
        try? appState.userContentRepo.saveFriend(record)
        appState.notifyDataChanged()
        dismiss()
    }

    private func emptyToNil(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}
