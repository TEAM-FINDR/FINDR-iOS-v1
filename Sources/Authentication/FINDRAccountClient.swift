import Foundation

enum FINDRAccountClientError: Error, LocalizedError {
    case reauthenticatedAccountMismatch

    var errorDescription: String? {
        "현재 로그인된 계정과 재인증 계정이 다릅니다."
    }
}

struct FINDRAccountSnapshot: Decodable, Sendable {
    let id: String
    let email: String?
    let emailVerifiedAt: String?
    let profileCompleted: Bool
    let createdAt: String
}

struct FINDRAccountClient {
    let session: FINDRSessionController

    func getCurrentAccount() async throws -> FINDRAccountSnapshot {
        let (data, response) = try await session.sendAuthorized(path: "/users/me", method: "GET")
        guard (200..<300).contains(response.statusCode) else {
            throw FINDRAuthClientError.server(statusCode: response.statusCode, message: nil)
        }
        return try JSONDecoder().decode(FINDRAccountSnapshot.self, from: data)
    }

    func deleteCurrentAccount() async throws {
        let (_, response) = try await session.sendAuthorized(path: "/users/me", method: "DELETE")
        guard response.statusCode == 204 else {
            throw FINDRAuthClientError.server(statusCode: response.statusCode, message: nil)
        }
        await session.clearAfterAccountDeletion()
    }
}
