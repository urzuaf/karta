import Foundation

struct Snapshot: Codable, Sendable {
    var notes: [Note]
    var tags: [String]
    var entities: [String]
    var tasks: [TaskItem]
    var backlinks: [String: [String]]
    var types: [String]

    static let empty = Snapshot(
        notes: [],
        tags: [],
        entities: [],
        tasks: [],
        backlinks: [:],
        types: ["daily", "note"]
    )
}

struct Note: Codable, Identifiable, Hashable, Sendable {
    var id: String { path }
    let path: String
    let slug: String
    let title: String
    let date: String?
    let tags: [String]?
    let entities: [String]?
    let links: [String]?
}

struct TaskItem: Codable, Identifiable, Hashable, Sendable {
    var id: String { "\(notePath):\(line):\(text)" }
    let notePath: String
    let noteTitle: String
    let text: String
    let done: Bool
    let line: Int

    enum CodingKeys: String, CodingKey {
        case notePath = "note_path"
        case noteTitle = "note_title"
        case text, done, line
    }
}

struct SearchMatch: Codable, Identifiable, Hashable, Sendable {
    var id: String { "\(notePath):\(line):\(text)" }
    let notePath: String
    let noteTitle: String
    let line: Int
    let text: String

    enum CodingKeys: String, CodingKey {
        case notePath = "note_path"
        case noteTitle = "note_title"
        case line, text
    }
}

struct CreateResult: Codable, Sendable {
    let path: String
    let fullPath: String
    let slug: String
    let title: String
    let created: Bool

    enum CodingKeys: String, CodingKey {
        case path
        case fullPath = "full_path"
        case slug, title, created
    }
}
