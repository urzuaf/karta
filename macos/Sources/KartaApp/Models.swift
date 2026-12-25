import Foundation

struct Snapshot: Codable, Sendable {
    var notes: [Note]
    var dirs: [String]
    var tags: [String]
    var entities: [String]
    var tasks: [TaskItem]
    var backlinks: [String: [String]]
    var types: [String]
    var inheritTypes: [String]

    enum CodingKeys: String, CodingKey {
        case notes, dirs, tags, entities, tasks, backlinks, types
        case inheritTypes = "inherit_types"
    }

    init(
        notes: [Note],
        dirs: [String],
        tags: [String],
        entities: [String],
        tasks: [TaskItem],
        backlinks: [String: [String]],
        types: [String],
        inheritTypes: [String] = []
    ) {
        self.notes = notes
        self.dirs = dirs
        self.tags = tags
        self.entities = entities
        self.tasks = tasks
        self.backlinks = backlinks
        self.types = types
        self.inheritTypes = inheritTypes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        notes = try c.decode([Note].self, forKey: .notes)
        dirs = try c.decodeIfPresent([String].self, forKey: .dirs) ?? []
        tags = try c.decode([String].self, forKey: .tags)
        entities = try c.decode([String].self, forKey: .entities)
        tasks = try c.decode([TaskItem].self, forKey: .tasks)
        backlinks = try c.decode([String: [String]].self, forKey: .backlinks)
        types = try c.decode([String].self, forKey: .types)
        inheritTypes = try c.decodeIfPresent([String].self, forKey: .inheritTypes) ?? []
    }

    static let empty = Snapshot(
        notes: [],
        dirs: [],
        tags: [],
        entities: [],
        tasks: [],
        backlinks: [:],
        types: [],
        inheritTypes: []
    )
}

struct FolderNode: Identifiable, Hashable, Sendable {
    var id: String { path }
    let name: String
    let path: String
    var children: [FolderNode]?

    static func buildTree(from dirs: [String]) -> [FolderNode] {
        var childMap: [String: [String]] = [:]
        var roots: [String] = []
        let sorted = dirs.sorted()

        for dir in sorted {
            let parent = (dir as NSString).deletingLastPathComponent
            if parent.isEmpty || parent == "." {
                roots.append(dir)
            } else {
                childMap[parent, default: []].append(dir)
            }
        }

        func makeNode(_ path: String) -> FolderNode {
            let name = (path as NSString).lastPathComponent
            let kids = (childMap[path] ?? []).map(makeNode)
            return FolderNode(name: name, path: path, children: kids.isEmpty ? nil : kids)
        }

        return roots.map(makeNode)
    }
}

struct Note: Codable, Identifiable, Hashable, Sendable {
    var id: String { path }
    let path: String
    let slug: String
    let title: String
    let date: String?
    let tags: [String]?
    let excerpt: String?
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

struct MoveResult: Codable, Sendable {
    let oldPath: String
    let newPath: String
    let fullPath: String

    enum CodingKeys: String, CodingKey {
        case oldPath = "old_path"
        case newPath = "new_path"
        case fullPath = "full_path"
    }
}

struct RenameResult: Codable, Sendable {
    let oldPath: String
    let newPath: String
    let fullPath: String
    let updatedLinks: Int

    enum CodingKeys: String, CodingKey {
        case oldPath = "old_path"
        case newPath = "new_path"
        case fullPath = "full_path"
        case updatedLinks = "updated_links"
    }
}

struct TypeDefinition: Codable, Identifiable, Hashable, Sendable {
    var id: String { name }
    var name: String
    var dir: String
    var filename: String
    var template: String?
    var templateContent: String?
    var inheritLast: Bool
    var tags: [String]

    enum CodingKeys: String, CodingKey {
        case name, dir, filename, template
        case templateContent = "template_content"
        case inheritLast = "inherit_last"
        case tags
    }
}
