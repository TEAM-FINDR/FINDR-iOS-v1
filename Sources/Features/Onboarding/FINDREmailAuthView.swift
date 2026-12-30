import SwiftUI

struct FINDREmailAuthView: View {
    let session: FINDRSessionController
    let onAuthenticated: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode = .login
    @State private var email = ""
    @State private var password = ""
    @State private var verificationCode = ""
    @State private var resetToken = ""
    @State private var newPassword = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var informationMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: FINDRSpacing.large) {
                    Text(mode.title)
                        .font(FINDRFont.title)
                        .foregroundStyle(FINDRColor.heading)

                    Text(mode.description)
                        .font(FINDRFont.body)
                        .foregroundStyle(FINDRColor.secondaryText)

                    formFields

                    if let errorMessage {
                        Text(errorMessage)
                            .font(FINDRFont.bodySmall)
                            .foregroundStyle(FINDRColor.danger)
                    }
                    if let informationMessage {
                        Text(informationMessage)
                            .font(FINDRFont.bodySmall)
                            .foregroundStyle(FINDRColor.secondaryText)
                    }

                    Button(action: submit) {
                        HStack {
                            if isSubmitting { ProgressView().tint(.white) }
                            Text(isSubmitting ? "처리 중..." : mode.actionTitle)
                                .font(FINDRFont.bold(15))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(FINDRColor.brandButton, in: RoundedRectangle(cornerRadius: FINDRRadius.medium))
                    }
                    .disabled(isSubmitting || !canSubmit)
                    .opacity(canSubmit ? 1 : 0.55)

                    modeLinks
                }
                .padding(FINDRSpacing.screen)
            }
            .background(Color.white)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("닫기") { dismiss() }
                        .foregroundStyle(FINDRColor.primaryText)
                }
            }
        }
    }

    @ViewBuilder
    private var formFields: some View {
        switch mode {
        case .login, .register, .resetRequest:
            emailField
        case .verifyEmail:
            TextField("이메일", text: $email)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .disabled(true)
            TextField("인증 코드 6자리", text: $verificationCode)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
        case .resetPassword:
            TextField("이메일", text: $email)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .disabled(true)
            TextField("이메일로 받은 재설정 토큰", text: $resetToken)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField("새 비밀번호", text: $newPassword)
                .textContentType(.newPassword)
        }

        if mode == .login || mode == .register {
            SecureField(mode == .login ? "비밀번호" : "비밀번호 (8자 이상)", text: $password)
                .textContentType(mode == .login ? .password : .newPassword)
        }
    }

    private var emailField: some View {
        TextField("이메일", text: $email)
            .keyboardType(.emailAddress)
            .textContentType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }

    @ViewBuilder
    private var modeLinks: some View {
        switch mode {
        case .login:
            HStack {
                Button("비밀번호 재설정") { changeMode(.resetRequest) }
                Spacer()
                Button("회원가입") { changeMode(.register) }
            }
            .font(FINDRFont.bodyMedium)
            .foregroundStyle(FINDRColor.brand)
        case .register, .resetRequest:
            Button("로그인으로 돌아가기") { changeMode(.login) }
                .font(FINDRFont.bodyMedium)
                .foregroundStyle(FINDRColor.brand)
        case .verifyEmail:
            Button("인증 코드 다시 보내기") {
                Task { await sendVerificationCode() }
            }
            .font(FINDRFont.bodyMedium)
            .foregroundStyle(FINDRColor.brand)
        case .resetPassword:
            Button("로그인으로 돌아가기") { changeMode(.login) }
                .font(FINDRFont.bodyMedium)
                .foregroundStyle(FINDRColor.brand)
        }
    }

    private var canSubmit: Bool {
        switch mode {
        case .login: !email.isEmpty && !password.isEmpty
        case .register: !email.isEmpty && password.count >= 8
        case .verifyEmail: verificationCode.count == 6
        case .resetRequest: !email.isEmpty
        case .resetPassword: !resetToken.isEmpty && newPassword.count >= 8
        }
    }

    private func submit() {
        guard canSubmit else { return }
        isSubmitting = true
        errorMessage = nil
        informationMessage = nil
        Task {
            defer { isSubmitting = false }
            do {
                switch mode {
                case .login:
                    try await session.login(email: email, password: password)
                    onAuthenticated()
                    dismiss()
                case .register:
                    informationMessage = try await session.register(email: email, password: password)
                    mode = .verifyEmail
                case .verifyEmail:
                    try await session.verifyEmail(email: email, code: verificationCode)
                    onAuthenticated()
                    dismiss()
                case .resetRequest:
                    informationMessage = try await session.requestPasswordReset(email: email)
                    mode = .resetPassword
                case .resetPassword:
                    informationMessage = try await session.resetPassword(token: resetToken, newPassword: newPassword)
                    password = ""
                    resetToken = ""
                    newPassword = ""
                    mode = .login
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func sendVerificationCode() async {
        errorMessage = nil
        informationMessage = nil
        do {
            informationMessage = try await session.sendEmailVerificationCode(email: email)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func changeMode(_ newMode: Mode) {
        mode = newMode
        errorMessage = nil
        informationMessage = nil
    }

    private enum Mode {
        case login
        case register
        case verifyEmail
        case resetRequest
        case resetPassword

        var title: String {
            switch self {
            case .login: "이메일 로그인"
            case .register: "회원가입"
            case .verifyEmail: "이메일 인증"
            case .resetRequest: "비밀번호 재설정"
            case .resetPassword: "새 비밀번호 설정"
            }
        }

        var description: String {
            switch self {
            case .login: "가입한 이메일과 비밀번호를 입력해 주세요."
            case .register: "이메일 인증 후 계정을 사용할 수 있습니다."
            case .verifyEmail: "이메일로 받은 6자리 인증 코드를 입력해 주세요."
            case .resetRequest: "가입한 이메일로 비밀번호 재설정 안내를 보냅니다."
            case .resetPassword: "이메일로 받은 재설정 토큰과 새 비밀번호를 입력해 주세요."
            }
        }

        var actionTitle: String {
            switch self {
            case .login: "로그인"
            case .register: "인증 코드 받기"
            case .verifyEmail: "인증하고 계속하기"
            case .resetRequest: "재설정 안내 받기"
            case .resetPassword: "비밀번호 변경"
            }
        }
    }
}
