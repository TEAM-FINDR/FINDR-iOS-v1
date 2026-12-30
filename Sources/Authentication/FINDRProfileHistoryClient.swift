import Foundation

enum FINDRProfileHistoryKind: String, CaseIterable, Identifiable, Equatable {
    case certifications
    case educations
    case experiences
    case skills

    var id: String { rawValue }

    var title: String {
        switch self {
        case .certifications: "자격증"
        case .educations: "학력·교육"
        case .experiences: "경험"
        case .skills: "역량·스킬"
        }
    }
}

struct FINDRProfileHistoryRecord: Decodable, Identifiable, Sendable {
    let id: String
    let name: String
    let acquiredAt: String?
    let createdAt: String
    let metadata: [String: FINDRJSONValue]?
}

struct FINDRProfileHistoryPage: Decodable, Sendable {
    let items: [FINDRProfileHistoryRecord]
    let nextCursor: String?
    let total: Int
}

struct FINDRJSONValue: Codable, Sendable {
    private let value: Value

    init(_ value: Value) { self.value = value }

    enum Value: Sendable {
        case string(String)
        case number(Double)
        case boolean(Bool)
        case object([String: FINDRJSONValue])
        case array([FINDRJSONValue])
        case null
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { value = .null }
        else if let boolean = try? container.decode(Bool.self) { value = .boolean(boolean) }
        else if let number = try? container.decode(Double.self) { value = .number(number) }
        else if let string = try? container.decode(String.self) { value = .string(string) }
        else if let object = try? container.decode([String: FINDRJSONValue].self) { value = .object(object) }
        else if let array = try? container.decode([FINDRJSONValue].self) { value = .array(array) }
        else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON metadata value") }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .boolean(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }
}

struct FINDRProfileHistoryClient {
    let session: FINDRSessionController

    func list(kind: FINDRProfileHistoryKind, cursor: String? = nil, limit: Int = 20) async throws -> FINDRProfileHistoryPage {
        var components = URLComponents()
        components.path = "/profile/\(kind.rawValue)"
        components.queryItems = [URLQueryItem(name: "limit", value: String(limit))]
        if let cursor { components.queryItems?.append(URLQueryItem(name: "cursor", value: cursor)) }
        let query = components.percentEncodedQuery.map { "?\($0)" } ?? ""
        let (data, response) = try await session.sendAuthorized(
            path: "\(components.path)\(query)",
            method: "GET"
        )
        guard (200..<300).contains(response.statusCode) else {
            throw FINDRAuthClientError.server(statusCode: response.statusCode, message: nil)
        }
        return try JSONDecoder().decode(FINDRProfileHistoryPage.self, from: data)
    }

    func create(kind: FINDRProfileHistoryKind, name: String, acquiredAt: String?, metadata: [String: FINDRJSONValue] = [:]) async throws {
        try await sendItem(kind: kind, method: "POST", id: nil, name: name, acquiredAt: acquiredAt, metadata: metadata)
    }

    func updateExperience(id: String, name: String, acquiredAt: String?, metadata: [String: FINDRJSONValue]) async throws {
        try await sendItem(kind: .experiences, method: "PATCH", id: id, name: name, acquiredAt: acquiredAt, metadata: metadata)
    }

    func delete(kind: FINDRProfileHistoryKind, id: String) async throws {
        let (data, response) = try await session.sendAuthorized(
            path: "/profile/\(kind.rawValue)/\(id)",
            method: "DELETE"
        )
        guard (200..<300).contains(response.statusCode) else {
            throw FINDRAuthClientError.server(statusCode: response.statusCode, message: nil)
        }
    }

    private func sendItem(kind: FINDRProfileHistoryKind, method: String, id: String?, name: String, acquiredAt: String?, metadata: [String: FINDRJSONValue]) async throws {
        let body = ItemBody(name: name, acquiredAt: acquiredAt, metadata: metadata)
        let path = "/profile/\(kind.rawValue)" + (id.map { "/\($0)" } ?? "")
        let (data, response) = try await session.sendAuthorized(
            path: path,
            method: method,
            body: try JSONEncoder().encode(body)
        )
        guard (200..<300).contains(response.statusCode) else {
            throw FINDRAuthClientError.server(statusCode: response.statusCode, message: nil)
        }
    }
}

private struct ItemBody: Encodable {
    let name: String
    let acquiredAt: String?
    let metadata: [String: FINDRJSONValue]
}
