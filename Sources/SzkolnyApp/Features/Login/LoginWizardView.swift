// szkolny-ios/Sources/SzkolnyApp/Features/Login/LoginWizardView.swift

import SwiftUI
import SzkolnyCore

public struct LoginWizardView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme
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
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    headerSection(palette: palette)

                    SzkolnySegmentedToggle(
                        options: LoginModeOption.allCases,
                        selection: Binding(
                            get: { LoginModeOption(mode: selectedMode) },
                            set: {
                                selectedMode = $0.mode
                                errorMessage = nil
                            }
                        ),
                        title: \.title
                    )

                    credentialsCard(palette: palette)

                    if let errorMessage {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(palette.onErrorContainer)
                                Text(errorMessage)
                                    .font(.subheadline)
                                    .foregroundStyle(palette.onErrorContainer)
                                Spacer(minLength: 0)
                            }

                            Button {
                                showLogsSheet = true
                            } label: {
                                Label("Pokaż logi diagnostyczne", systemImage: "doc.text.magnifyingglass")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(palette.onErrorContainer)
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(14)
                        .background(palette.errorContainer, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    Button {
                        Task { await performLogin() }
                    } label: {
                        HStack(spacing: 10) {
                            if isLoggingIn {
                                ProgressView()
                                    .tint(palette.onPrimary)
                            }
                            Text(isLoggingIn ? "Logowanie..." : "Zaloguj się")
                                .font(.headline)
                        }
                        .foregroundStyle(palette.onPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            (canSubmit && !isLoggingIn) ? palette.primary : palette.outlineVariant,
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSubmit || isLoggingIn)

                    infoNote(palette: palette)
                }
                .padding(16)
                .frame(maxWidth: 540)
                .frame(maxWidth: .infinity)
            }
            .background(palette.background)
            .navigationTitle(isModal ? "Dodaj konto Librus" : "Szkolny.eu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(palette.surfaceContainerHigh, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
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

    private func headerSection(palette: SzkolnyPalette) -> some View {
        VStack(spacing: 12) {
            SzkolnyCircleIcon(systemImage: "graduationcap.fill", size: 68)
            Text("Logowanie do Librus Synergia")
                .font(.title2.weight(.semibold))
                .foregroundStyle(palette.primary)
                .multilineTextAlignment(.center)
            Text("Dane logowania są przechowywane wyłącznie lokalnie i bezpiecznie szyfrowane w pęku kluczy urządzenia.")
                .font(.subheadline)
                .foregroundStyle(palette.onSurfaceVariant)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }

    private func credentialsCard(palette: SzkolnyPalette) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            switch selectedMode {
            case .librusEmail:
                VStack(alignment: .leading, spacing: 6) {
                    Text("Adres e-mail (Portal Librus)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.primary)
                    TextField("jan.kowalski@example.com", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(12)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(palette.outline.opacity(0.6), lineWidth: 1)
                        )
                }
                passwordField(title: "Hasło do Portalu Librus", palette: palette)

            case .librusSynergia:
                VStack(alignment: .leading, spacing: 6) {
                    Text("Login Synergia (np. 1234567u)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.primary)
                    TextField("1234567u", text: $email)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(12)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(palette.outline.opacity(0.6), lineWidth: 1)
                        )
                }
                passwordField(title: "Hasło do Synergii", palette: palette)

            case .librusJst:
                VStack(alignment: .leading, spacing: 6) {
                    Text("Kod ucznia / JST")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.primary)
                    TextField("Wpisz kod", text: $jstCode)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(12)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(palette.outline.opacity(0.6), lineWidth: 1)
                        )
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("PIN")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.primary)
                    SecureField("PIN", text: $jstPin)
                        .keyboardType(.numberPad)
                        .padding(12)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(palette.outline.opacity(0.6), lineWidth: 1)
                        )
                }
            }
        }
        .padding(16)
        .szkolnyCard(cornerRadius: 24, useHighestContainer: true)
    }

    private func passwordField(title: String, palette: SzkolnyPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.primary)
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
                        .foregroundStyle(palette.onSurfaceVariant)
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(palette.outline.opacity(0.6), lineWidth: 1)
            )
        }
    }

    private func infoNote(palette: SzkolnyPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Wskazówka", systemImage: "info.circle")
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.primary)
            Text(modeHelpText)
                .font(.caption)
                .foregroundStyle(palette.onSurfaceVariant)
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

private enum LoginModeOption: Int, CaseIterable, Identifiable {
    case email = 0
    case synergia = 1
    case jst = 2

    var id: Int { rawValue }

    init(mode: LoginMode) {
        switch mode {
        case .librusEmail: self = .email
        case .librusSynergia: self = .synergia
        case .librusJst: self = .jst
        }
    }

    var mode: LoginMode {
        switch self {
        case .email: return .librusEmail
        case .synergia: return .librusSynergia
        case .jst: return .librusJst
        }
    }

    var title: String {
        switch self {
        case .email: return "Konto Librus"
        case .synergia: return "Synergia"
        case .jst: return "JST"
        }
    }
}

private struct LoginResultPayload: Hashable {
    let loginStore: LoginStoreRecord
    let profiles: [ProfileRecord]
}
