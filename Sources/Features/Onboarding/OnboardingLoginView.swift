import SwiftUI

struct FINDROnboardingLoginView: View {
    let authSession: FINDRSessionController
    let onContinue: () -> Void
    @State private var isEmailAuthPresented = false

    var body: some View {
        VStack(alignment: .leading, spacing: FINDRSpacing.medium) {
            Spacer(minLength: 0)

            FINDROnboardingLoginHeaderView()

            Spacer(minLength: 218)

            VStack(spacing: FINDRSpacing.small) {
                FINDROnboardingSocialLoginButton(provider: .apple, action: onContinue)
                FINDROnboardingSocialLoginButton(provider: .kakao, action: onContinue)
                FINDROnboardingSocialLoginButton(provider: .google, action: onContinue)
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
    }
}
