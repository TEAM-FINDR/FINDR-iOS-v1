import Foundation
import Observation

@MainActor
@Observable
final class FINDRSessionController {
    private(set) var isAuthenticated = false
    private(set) var profileCompleted = false
    private(set) var isRestoringSession = false
    private(set) var lastError: Error?

    private let client: FINDRAuthClient?
    private let tokenStore: FINDRRefreshTokenStoring
    private var accessToken: String?
    private var accessTokenExpiresAt = Date.distantPast
    private var refreshTask: Task<FINDRAuthTokens, Error>?

    init(client: FINDRAuthClient? = .configured(), tokenStore: FINDRRefreshTokenStoring = FINDRRefreshTokenStore()) {
        self.client = client
        self.tokenStore = tokenStore
    }

    func restoreSession() async {
        isRestoringSession = true
        defer { isRestoringSession = false }
        guard client != nil else { return }
        do {
            guard try tokenStore.read() != nil else { return }
            _ = try await validAccessToken()
            lastError = nil
        } catch {
            lastError = error
            if isUnauthorized(error) { await clearSession() }
        }
    }

    func register(email: String, password: String) async throws -> String {
        guard let client else { throw FINDRAuthClientError.missingBaseURL }
        return try await client.register(email: email, password: password).message
    }

    func sendEmailVerificationCode(email: String) async throws -> String {
        guard let client else { throw FINDRAuthClientError.missingBaseURL }
        return try await client.sendEmailVerificationCode(email: email).message
    }

    func login(email: String, password: String) async throws {
        guard let client else { throw FINDRAuthClientError.missingBaseURL }
        try accept(try await client.login(email: email, password: password))
    }

    func login(provider: FINDROAuthProvider, idToken: String) async throws {
        guard let client else { throw FINDRAuthClientError.missingBaseURL }
        try accept(try await client.login(provider: provider, idToken: idToken))
    }

    func verifyEmail(email: String, code: String) async throws {
        guard let client else { throw FINDRAuthClientError.missingBaseURL }
        try accept(try await client.verifyEmail(email: email, code: code))
    }

    func requestPasswordReset(email: String) async throws -> String {
        guard let client else { throw FINDRAuthClientError.missingBaseURL }
        return try await client.requestPasswordReset(email: email).message
    }

    func resetPassword(token: String, newPassword: String) async throws -> String {
        guard let client else { throw FINDRAuthClientError.missingBaseURL }
        return try await client.resetPassword(token: token, newPassword: newPassword).message
    }

    func logout() async {
        if let client, let accessToken {
            try? await client.logout(accessToken: accessToken)
        }
        await clearSession()
    }

    func clearAfterAccountDeletion() async {
        await clearSession()
    }

    func sendAuthorized(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        guard let client else { throw FINDRAuthClientError.missingBaseURL }
        var authenticatedRequest = request
        authenticatedRequest.setValue("Bearer \(try await validAccessToken())", forHTTPHeaderField: "Authorization")
        let (data, response) = try await client.send(authenticatedRequest)
        guard response.statusCode == 401 else { return (data, response) }

        var retry = request
        retry.setValue("Bearer \(try await refreshAccessToken())", forHTTPHeaderField: "Authorization")
        let result = try await client.send(retry)
        if result.1.statusCode == 401 { await clearSession() }
        return result
    }

    func sendAuthorized(path: String, method: String, body: Data? = nil) async throws -> (Data, HTTPURLResponse) {
        guard let client else { throw FINDRAuthClientError.missingBaseURL }
        return try await sendAuthorized(client.makeRequest(path: path, method: method, body: body))
    }

    private func validAccessToken() async throws -> String {
        if let accessToken, accessTokenExpiresAt > Date().addingTimeInterval(30) { return accessToken }
        return try await refreshAccessToken()
    }

    private func refreshAccessToken() async throws -> String {
        guard let client else { throw FINDRAuthClientError.missingBaseURL }
        if let refreshTask { return try await refreshTask.value.accessToken }
        guard let refreshToken = try tokenStore.read() else {
            await clearSession()
            throw FINDRAuthClientError.server(statusCode: 401, message: "로그인이 필요합니다.")
        }
        let task = Task { try await client.refresh(refreshToken: refreshToken) }
        refreshTask = task
        defer { refreshTask = nil }
        do {
            let tokens = try await task.value
            try accept(tokens)
            return tokens.accessToken
        } catch {
            if isUnauthorized(error) { await clearSession() }
            throw error
        }
    }

    private func accept(_ tokens: FINDRAuthTokens) throws {
        try tokenStore.write(tokens.refreshToken)
        accessToken = tokens.accessToken
        accessTokenExpiresAt = Date().addingTimeInterval(tokens.expiresIn)
        profileCompleted = tokens.profileCompleted
        isAuthenticated = true
        lastError = nil
    }

    private func clearSession() async {
        accessToken = nil
        accessTokenExpiresAt = .distantPast
        profileCompleted = false
        isAuthenticated = false
        refreshTask = nil
        try? tokenStore.delete()
    }

    private func isUnauthorized(_ error: Error) -> Bool {
        guard case let FINDRAuthClientError.server(statusCode, _) = error else { return false }
        return statusCode == 401 || statusCode == 403
    }
}
