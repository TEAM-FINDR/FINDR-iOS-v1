import Foundation

enum FINDROAuthProvider: String, Codable {
    case apple
    case google
    case kakao
}

struct FINDRAuthTokens: Decodable, Sendable {
    let accessToken: String
    let refreshToken: String
    let expiresIn: TimeInterval
    let profileCompleted: Bool
}

struct FINDREmailRegistrationResult: Decodable, Sendable {
    let message: String
}

enum FINDRAuthClientError: Error, LocalizedError {
    case missingBaseURL
    case invalidResponse
    case server(statusCode: Int, message: String?)

    var errorDescription: String? {
        switch self {
        case .missingBaseURL:
            "FINDR API 주소가 설정되지 않았습니다."
        case .invalidResponse:
            "서버 응답을 확인할 수 없습니다."
        case let .server(statusCode, message):
            message ?? "인증 요청에 실패했습니다. (HTTP \(statusCode))"
        }
    }
}

final class FINDRAuthClient {
    private let baseURL: URL
    private let session: URLSession

    init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    static func configured() -> FINDRAuthClient? {
        let rawValue = Bundle.main.object(forInfoDictionaryKey: "FINDRAPIBaseURL") as? String
            ?? ProcessInfo.processInfo.environment["FINDR_API_BASE_URL"]
        guard let rawValue, let baseURL = URL(string: rawValue),
              baseURL.scheme == "https" || baseURL.scheme == "http" else {
            return nil
        }
        return FINDRAuthClient(baseURL: baseURL)
    }

    func register(email: String, password: String) async throws -> FINDREmailRegistrationResult {
        try await post("/auth/register", body: EmailPasswordBody(email: email, password: password))
    }

    func login(email: String, password: String) async throws -> FINDRAuthTokens {
        try await post("/auth/login", body: EmailPasswordBody(email: email, password: password))
    }

    func login(provider: FINDROAuthProvider, idToken: String) async throws -> FINDRAuthTokens {
        try await post("/auth/\(provider.rawValue)", body: OAuthBody(idToken: idToken))
    }

    func sendEmailVerificationCode(email: String) async throws -> FINDREmailRegistrationResult {
        try await post("/auth/email/send-code", body: EmailBody(email: email))
    }

    func verifyEmail(email: String, code: String) async throws -> FINDRAuthTokens {
        try await post("/auth/email/verify", body: EmailVerificationBody(email: email, code: code))
    }

    func requestPasswordReset(email: String) async throws -> FINDREmailRegistrationResult {
        try await post("/auth/password/reset-request", body: EmailBody(email: email))
    }

    func resetPassword(token: String, newPassword: String) async throws -> FINDREmailRegistrationResult {
        try await post("/auth/password/reset", body: PasswordResetBody(token: token, newPassword: newPassword))
    }

    func refresh(refreshToken: String) async throws -> FINDRAuthTokens {
        try await post("/auth/refresh", body: RefreshBody(refreshToken: refreshToken))
    }

    func logout(accessToken: String) async throws {
        guard let url = URL(string: "/api/v1/auth/logout", relativeTo: baseURL)?.absoluteURL else {
            throw FINDRAuthClientError.missingBaseURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        try await perform(request)
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw FINDRAuthClientError.invalidResponse }
        return (data, response)
    }

    func makeRequest(path: String, method: String, body: Data? = nil) throws -> URLRequest {
        guard let url = URL(string: "/api/v1\(path)", relativeTo: baseURL)?.absoluteURL else {
            throw FINDRAuthClientError.missingBaseURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }
        return request
    }

    private func post<Response: Decodable, Body: Encodable>(_ path: String, body: Body) async throws -> Response {
        let request = try makeRequest(path: path, body: body)
        let (data, response) = try await send(request)
        guard (200..<300).contains(response.statusCode) else {
            throw serverError(statusCode: response.statusCode, data: data)
        }
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw FINDRAuthClientError.invalidResponse
        }
    }

    private func perform(_ request: URLRequest) async throws {
        let (data, response) = try await send(request)
        guard (200..<300).contains(response.statusCode) else {
            throw serverError(statusCode: response.statusCode, data: data)
        }
    }

    private func makeRequest<Body: Encodable>(path: String, body: Body) throws -> URLRequest {
        try makeRequest(path: path, method: "POST", body: JSONEncoder().encode(body))
    }

    private func serverError(statusCode: Int, data: Data) -> FINDRAuthClientError {
        let message = (try? JSONDecoder().decode(ServerErrorBody.self, from: data))?.message
        return .server(statusCode: statusCode, message: message)
    }
}

private struct EmailPasswordBody: Encodable { let email: String; let password: String }
private struct EmailBody: Encodable { let email: String }
private struct OAuthBody: Encodable { let idToken: String }
private struct EmailVerificationBody: Encodable { let email: String; let code: String }
private struct PasswordResetBody: Encodable { let token: String; let newPassword: String }
private struct RefreshBody: Encodable { let refreshToken: String }
private struct ServerErrorBody: Decodable { let message: String? }
