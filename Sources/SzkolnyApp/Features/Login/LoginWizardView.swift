// szkolny-ios/Sources/SzkolnyApp/Features/Login/LoginWizardView.swift

import SwiftUI
import SzkolnyCore

public struct LoginWizardView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    public let isModal: Bool

    @State private var selectedMode: LoginMode = .librusEmail
    @State private var email: String = ""
    @State private var password: String = ""
    @State private var jstCode: String = ""
    @State private var jstPin: String = ""
    @State private var showPassword: Bool = false

    @State private var isLoggingIn: Bool = false
    @State private var errorMessage: String?
    @State private var loginResult: LoginResultPayload?
    @State private var showLogsSheet: Bool = false

    public init(isModal: Bool = false) {
        self.isModal = isModal
    }

    private var canSubmit: Bool {
        switch selectedMode {
        case .librusEmail, .librusSynergia:
            return !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !password.isEmpty
        case .librusJst:
            return !jstCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !jstPin.isEmpty
        }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    headerSection

                    Picker("Metoda logowania", selection: $selectedMode) {
                        Text("Konto Librus").tag(LoginMode.librusEmail)
                        Text("Synergia").tag(LoginMode.librusSynergia)
                        Text("JST").tag(LoginMode.librusJst)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: selectedMode) { _, _ in
                        errorMessage = nil
                    }

                    credentialsCard

                    if let errorMessage {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.red)
                                Text(errorMessage)
                                    .font(.subheadline)
                                    .foregroundStyle(.red)
                                Spacer(minLength: 0)
                            }

                            Button {
                                showLogsSheet = true
                            } label: {
                                Label("Pokaż logi diagnostyczne", systemImage: "doc.text.magnifyingglass")
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.bordered)
                            .tint(.red)
                        }
                        .padding(14)
                        .background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    Button {
                        Task { await performLogin() }
                    } label: {
                        HStack(spacing: 10) {
                            if isLoggingIn {
                                ProgressView()
                                    .tint(.white)
                            }
                            Text(isLoggingIn ? "Logowanie..." : "Zaloguj się")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSubmit || isLoggingIn)

                    infoNote
                }
                .padding()
                .frame(maxWidth: 540)
                .frame(maxWidth: .infinity)
            }
            .background(AppTheme.pageBackground)
            .navigationTitle(isModal ? "Dodaj konto Librus" : "Szkolny.eu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if isModal {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Anuluj") {
                            appState.showLoginSheet = false
                            dismiss()
                        }
                    }
                }
            }
            .navigationDestination(item: $loginResult) { payload in
                ProfileSelectionView(
                    loginStore: payload.loginStore,
                    profiles: payload.profiles,
                    isModal: isModal,
                    onFinished: {
                        loginResult = nil
                    }
                )
            }
            .sheet(
                isPresented: Binding(
                    get: { appState.activeChallenge != nil },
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
        .sheet(isPresented: $showLogsSheet) {
            NavigationStack {
                LogsView()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Zamknij") {
                                showLogsSheet = false
                            }
                        }
                    }
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(Color.accentColor.opacity(0.14))
                    .frame(width: 72, height: 72)
                Image(systemName: "graduationcap.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(Color.accentColor)
            }
            Text("Logowanie do Librus Synergia")
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Text("Dane logowania są przechowywane wyłącznie lokalnie i bezpiecznie szyfrowane w pęku kluczy urządzenia.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }

    private var credentialsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch selectedMode {
            case .librusEmail:
                VStack(alignment: .leading, spacing: 6) {
                    Text("Adres e-mail (Portal Librus)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField("jan.kowalski@example.com", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(12)
                        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                passwordField(title: "Hasło do Portalu Librus")

            case .librusSynergia:
                VStack(alignment: .leading, spacing: 6) {
                    Text("Login Synergia (np. 1234567u)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField("1234567u", text: $email)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(12)
                        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                passwordField(title: "Hasło do Synergii")

            case .librusJst:
                VStack(alignment: .leading, spacing: 6) {
                    Text("Kod ucznia / JST")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField("Wpisz kod", text: $jstCode)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(12)
                        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("PIN")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    SecureField("PIN", text: $jstPin)
                        .keyboardType(.numberPad)
                        .padding(12)
                        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
        .padding(16)
        .background(AppTheme.cardBackground, in: RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                .stroke(AppTheme.subtleBorder, lineWidth: 0.5)
        )
    }

    private func passwordField(title: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack {
                Group {
                    if showPassword {
                        TextField("Hasło", text: $password)
                    } else {
                        SecureField("Hasło", text: $password)
                    }
                }
                .textContentType(.password)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

                Button {
                    showPassword.toggle()
                } label: {
                    Image(systemName: showPassword ? "eye.slash" : "eye")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private var infoNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Wskazówka", systemImage: "info.circle")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(modeHelpText)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }

    private var modeHelpText: String {
        switch selectedMode {
        case .librusEmail:
            return "Użyj adresu e-mail i hasła z Konta Librus (portal.librus.pl). W razie potrzeby pojawi się okno weryfikacji reCAPTCHA."
        case .librusSynergia:
            return "Bezpośrednie logowanie loginem (zakończonym na 'u') i hasłem do systemu Librus Synergia."
        case .librusJst:
            return "Tryb przeznaczony dla szkół korzystających z logowania za pomocą kodu i numeru PIN (JST)."
        }
    }

    private func performLogin() async {
        isLoggingIn = true
        errorMessage = nil
        defer { isLoggingIn = false }

        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedCode = jstCode.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPin = jstPin.trimmingCharacters(in: .whitespacesAndNewlines)

        let credentials = LoginCredentials(
            mode: selectedMode,
            email: selectedMode == .librusJst ? "" : trimmedEmail,
            password: selectedMode == .librusJst ? "" : password,
            code: selectedMode == .librusJst ? trimmedCode : "",
            pin: selectedMode == .librusJst ? trimmedPin : ""
        )

        do {
            let provider = appState.makeProvider()
            let result = try await provider.firstLogin(credentials: credentials)
            if result.profiles.isEmpty {
                errorMessage = "Nie znaleziono żadnego profilu ucznia powiązanego z tym kontem."
            } else {
                loginResult = LoginResultPayload(
                    loginStore: result.loginStore,
                    profiles: result.profiles
                )
            }
        } catch {
            DiagnosticLogStore.shared.error("LoginWizard", "firstLogin failed (\(selectedMode.rawValue)): \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }
    }
}

private struct LoginResultPayload: Hashable {
    let loginStore: LoginStoreRecord
    let profiles: [ProfileRecord]
}
