import AuthenticationServices
import SwiftUI

struct AccountWithdrawalReauthView: View {
    let session: FINDRSessionController
    let onDeleted: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var isSubmitting = false
    @State private var isLoadingAccount = true
    @State private var originalUserID: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: FINDRSpacing.large) {
                    Text("계정 탈퇴 전 다시 로그인해 주세요.")
                        .font(FINDRFont.titleSmall)
                        .foregroundStyle(FINDRColor.heading)
                    Text("계정과 연결된 프로필 및 이력 데이터가 삭제됩니다.")
                        .font(FINDRFont.body)
                        .foregroundStyle(FINDRColor.secondaryText)
                    Text("현재는 이메일과 Apple 계정으로 재인증할 수 있습니다.")
                        .font(FINDRFont.bodySmall)
                        .foregroundStyle(FINDRColor.tertiaryText)

                    TextField("이메일", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("비밀번호", text: $password)
                        .textContentType(.password)

                    Button("이메일 계정 재인증 후 탈퇴", action: deleteWithEmail)
                        .font(FINDRFont.bold(15))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(FINDRColor.danger, in: RoundedRectangle(cornerRadius: FINDRRadius.medium))
                        .disabled(isSubmitting || isLoadingAccount || originalUserID == nil || email.isEmpty || password.isEmpty)

                    SignInWithAppleButton(.signIn, onRequest: { $0.requestedScopes = [] }, onCompletion: deleteWithApple)
                        .signInWithAppleButtonStyle(.black)
                        .frame(height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: FINDRRadius.medium))
                        .disabled(isSubmitting || isLoadingAccount || originalUserID == nil)

                    if let errorMessage {
                        Text(errorMessage)
                            .font(FINDRFont.bodySmall)
                            .foregroundStyle(FINDRColor.danger)
                    }
                }
                .padding(FINDRSpacing.screen)
            }
            .navigationTitle("회원 탈퇴")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
            }
            .task { await loadCurrentAccount() }
        }
    }

    private func deleteWithEmail() {
        Task {
            isSubmitting = true
            defer { isSubmitting = false }
            do {
                try await session.login(email: email, password: password)
                try await reauthenticateAndDelete()
                onDeleted()
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func deleteWithApple(_ result: Result<ASAuthorization, Error>) {
        guard case .success(let authorization) = result,
              let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let tokenData = credential.identityToken,
              let idToken = String(data: tokenData, encoding: .utf8) else {
            if case .failure(let error) = result,
               (error as? ASAuthorizationError)?.code != .canceled {
                errorMessage = error.localizedDescription
            }
            return
        }
        Task {
            isSubmitting = true
            defer { isSubmitting = false }
            do {
                try await session.login(provider: .apple, idToken: idToken)
                try await reauthenticateAndDelete()
                onDeleted()
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func loadCurrentAccount() async {
        defer { isLoadingAccount = false }
        do {
            let account = try await FINDRAccountClient(session: session).getCurrentAccount()
            originalUserID = account.id
            email = account.email ?? ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func reauthenticateAndDelete() async throws {
        guard let originalUserID else { throw FINDRAccountClientError.reauthenticatedAccountMismatch }
        let client = FINDRAccountClient(session: session)
        let reauthenticatedAccount = try await client.getCurrentAccount()
        guard reauthenticatedAccount.id == originalUserID else {
            await session.logout()
            throw FINDRAccountClientError.reauthenticatedAccountMismatch
        }
        try await client.deleteCurrentAccount()
    }
}
