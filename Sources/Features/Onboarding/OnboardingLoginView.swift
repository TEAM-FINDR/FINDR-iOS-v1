import SwiftUI
import AuthenticationServices

struct FINDROnboardingLoginView: View {
    let authSession: FINDRSessionController
    let onContinue: () -> Void
    @State private var isEmailAuthPresented = false
    @State private var isProviderSetupAlertPresented = false
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: FINDRSpacing.medium) {
            Spacer(minLength: 0)

            FINDROnboardingLoginHeaderView()

            Spacer(minLength: 218)

            VStack(spacing: FINDRSpacing.small) {
                SignInWithAppleButton(.signIn, onRequest: { request in
                    request.requestedScopes = []
                }, onCompletion: handleAppleAuthorization)
                .signInWithAppleButtonStyle(.black)
                .frame(height: 53)
                .clipShape(RoundedRectangle(cornerRadius: FINDRRadius.medium, style: .continuous))

                FINDROnboardingSocialLoginButton(provider: .kakao) {
                    isProviderSetupAlertPresented = true
                }
                FINDROnboardingSocialLoginButton(provider: .google) {
                    isProviderSetupAlertPresented = true
                }
            }

            if let loginError {
                Text(loginError)
                    .font(FINDRFont.bodySmall)
                    .foregroundStyle(FINDRColor.danger)
            }

            Button("이메일로 로그인 또는 회원가입") {
                isEmailAuthPresented = true
            }
            .font(FINDRFont.bodyMedium)
            .foregroundStyle(FINDRColor.brand)
            .frame(maxWidth: .infinity)
            .padding(.vertical, FINDRSpacing.small)

            FINDROnboardingLegalNoticeView()
        }
        .padding(.horizontal, FINDRSpacing.screen)
        .padding(.top, 32)
        .padding(.bottom, 21)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .background(Color.white.ignoresSafeArea())
        .sheet(isPresented: $isEmailAuthPresented) {
            FINDREmailAuthView(session: authSession, onAuthenticated: onContinue)
        }
        .alert("로그인 연동 설정 필요", isPresented: $isProviderSetupAlertPresented) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("카카오·Google 로그인 SDK와 앱 키 설정이 필요합니다.")
        }
    }

    private func handleAppleAuthorization(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = credential.identityToken,
                  let idToken = String(data: tokenData, encoding: .utf8) else {
                loginError = "Apple 인증 토큰을 가져오지 못했습니다."
                return
            }
            Task {
                do {
                    try await authSession.login(provider: .apple, idToken: idToken)
                    loginError = nil
                    onContinue()
                } catch {
                    loginError = error.localizedDescription
                }
            }
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code != .canceled {
                loginError = error.localizedDescription
            }
        }
    }
}
