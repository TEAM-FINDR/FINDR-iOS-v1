import Foundation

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
}
