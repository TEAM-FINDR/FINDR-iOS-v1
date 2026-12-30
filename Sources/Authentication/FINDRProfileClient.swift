import Foundation

struct FINDRProfileSnapshot: Decodable, Sendable {
    let birthYear: Int?
    let region: String?
    let status: String?
    let interests: [String]
    let updatedAt: String?

    func applying(to profile: FINDROnboardingProfile) -> FINDROnboardingProfile {
        var updated = profile
        if let birthYear { updated.birthYear = String(birthYear) }
        if let region { updated.region = region }
        if let status { updated.status = status }
        updated.interests = Set(interests)
        return updated
    }
}

struct FINDRProfileClient {
    let session: FINDRSessionController

    func get() async throws -> FINDRProfileSnapshot {
        let (data, response) = try await session.sendAuthorized(path: "/profile", method: "GET")
        guard (200..<300).contains(response.statusCode) else {
            throw FINDRAuthClientError.server(statusCode: response.statusCode, message: nil)
        }
        return try JSONDecoder().decode(FINDRProfileSnapshot.self, from: data)
    }

    func update(from profile: FINDROnboardingProfile) async throws {
        let birthYear = Int(profile.birthYear)
        let payload = UpdateBody(
            birthYear: birthYear,
            region: profile.region,
            status: profile.status,
            interests: profile.orderedInterests
        )
        let (data, response) = try await session.sendAuthorized(
            path: "/profile",
            method: "PATCH",
            body: try JSONEncoder().encode(payload)
        )
        guard (200..<300).contains(response.statusCode) else {
            throw FINDRAuthClientError.server(statusCode: response.statusCode, message: nil)
        }
    }
}

private struct UpdateBody: Encodable {
    let birthYear: Int?
    let region: String
    let status: String
    let interests: [String]
}
