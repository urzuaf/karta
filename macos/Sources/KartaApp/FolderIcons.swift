import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class FolderIconStore {
    static let symbols: [String] = [
        "folder", "book", "books.vertical", "calendar",
        "doc.text", "chevron.left.forwardslash.chevron.right", "terminal", "hammer",
        "lightbulb", "star", "briefcase", "archivebox",
        "tray", "bookmark", "person", "person.2",
        "globe", "brain", "checklist", "sparkles",
        "tag", "wrench", "cpu", "music.note",
        "film", "cart", "heart", "flag",
    ]

    private static let defaultsKey = "karta.folderIcons"
    private var mapping: [String: String]

    init() {
        self.mapping = UserDefaults.standard.dictionary(forKey: Self.defaultsKey) as? [String: String] ?? [:]
    }

    func icon(for relPath: String, in notebookDir: String) -> String {
        explicitIcon(for: relPath, in: notebookDir) ?? inheritedIcon(for: relPath, in: notebookDir)
    }

    func setIcon(_ symbol: String?, for relPath: String, in notebookDir: String) {
        let key = stableKey(for: relPath, in: notebookDir)
        if let symbol {
            if symbol == "folder" && inheritedIcon(for: relPath, in: notebookDir) == "folder" {
                mapping.removeValue(forKey: key)
                mapping.removeValue(forKey: relPath)
            } else {
                mapping[key] = symbol
            }
        } else {
            mapping.removeValue(forKey: key)
            mapping.removeValue(forKey: relPath)
        }
        UserDefaults.standard.set(mapping, forKey: Self.defaultsKey)
    }

    private func explicitIcon(for relPath: String, in notebookDir: String) -> String? {
        let key = stableKey(for: relPath, in: notebookDir)
        return mapping[key] ?? mapping[relPath]
    }

    private func inheritedIcon(for relPath: String, in notebookDir: String) -> String {
        var parent = (relPath as NSString).deletingLastPathComponent
        while !parent.isEmpty && parent != "." {
            if let icon = explicitIcon(for: parent, in: notebookDir) {
                return icon
            }
            parent = (parent as NSString).deletingLastPathComponent
        }
        return "folder"
    }

    private func stableKey(for relPath: String, in notebookDir: String) -> String {
        guard !notebookDir.isEmpty else { return relPath }
        let url = URL(fileURLWithPath: notebookDir).appendingPathComponent(relPath)
        if let values = try? url.resourceValues(forKeys: [.fileResourceIdentifierKey]),
           let id = values.fileResourceIdentifier,
           let data = try? NSKeyedArchiver.archivedData(withRootObject: id, requiringSecureCoding: false) {
            return "id:" + data.base64EncodedString()
        }
        return relPath
    }
}

struct FolderIconPicker: View {
    let current: String
    let language: AppLanguage
    let onSelect: (String?) -> Void

    private let columns = Array(repeating: GridItem(.fixed(32), spacing: 6), count: 7)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t(.folderIconTitle, lang: language)).font(.headline)

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(FolderIconStore.symbols, id: \.self) { symbol in
                    let isActive = symbol == current
                    Button {
                        onSelect(symbol)
                    } label: {
                        Image(systemName: symbol)
                            .frame(width: 28, height: 28)
                            .background(isActive ? KartaBrand.accent.opacity(0.2) : Color.clear)
                            .foregroundStyle(isActive ? KartaBrand.accent : .primary)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            if current != "folder" {
                Divider()
                Button(L10n.t(.restoreDefault, lang: language)) { onSelect(nil) }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
    }
}
