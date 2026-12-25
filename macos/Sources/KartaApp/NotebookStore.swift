import AppKit
import Foundation
import Observation
import SwiftUI

enum SidebarFilter: Hashable {
    case all
    case tasks
    case folder(String)
    case tag(String)
    case entity(String)
}

@MainActor
@Observable
final class NotebookStore {
    private static let dirKey = "karta.notebookDir"
    private static let autoSaveKey = "karta.autoSaveOnSwitch"
    private static let previewModeKey = "karta.isPreviewMode"
    private static let languageKey = "karta.language"
    private let cli = KartaCLI()
    private let watcher = FolderWatcher()
    private var debounceTask: Task<Void, Never>?
    let folderIcons = FolderIconStore()

    var notebookDir: String
    var autoSaveOnSwitch: Bool {
        didSet { UserDefaults.standard.set(autoSaveOnSwitch, forKey: Self.autoSaveKey) }
    }
    var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: Self.languageKey) }
    }

    func t(_ key: L10nKey) -> String {
        L10n.t(key, lang: language)
    }
    var snapshot: Snapshot = .empty
    var folderTree: [FolderNode] = []
    var filter: SidebarFilter = .all
    var expandedFolders: Set<String> = []
    var searchQuery: String = ""
    var searchResults: [SearchMatch] = []
    var isSearchPresented = false
    var selectedPath: String?
    var selectedTaskID: String?
    var pendingScrollLine: Int?
    var highlightTaskText: String?
    var highlightToken: Int = 0
    var editorText: String = ""
    var savedText: String = ""
    var errorMessage: String?
    var isLoading = false
    var showNewNoteSheet = false
    var newNoteFolder = ""
    var showNewFolderSheet = false
    var newFolderParent = ""
    var pendingRenameNote: Note?
    var pendingDeleteNote: Note?
    var pendingDeleteFolder: String?
    var typeDefinitions: [TypeDefinition] = []
    var isPreviewMode: Bool {
        didSet { UserDefaults.standard.set(isPreviewMode, forKey: Self.previewModeKey) }
    }
    var previewHTML = ""
    var backStack: [String] = []
    var forwardStack: [String] = []

    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }

    func isInheritType(_ type: String) -> Bool {
        snapshot.inheritTypes.contains(type)
    }

    var isDirty: Bool { selectedPath != nil && editorText != savedText }

    var selectedNote: Note? {
        guard let selectedPath else { return nil }
        return snapshot.notes.first { $0.path == selectedPath }
    }

    var navigationTitle: String {
        switch filter {
        case .all:
            return notebookDir.isEmpty ? "" : URL(fileURLWithPath: notebookDir).lastPathComponent
        case .tasks:
            return t(.pendingTasks)
        case .folder(let dir):
            return (dir as NSString).lastPathComponent
        case .tag(let tag):
            return "#\(tag)"
        case .entity(let entity):
            return "@\(entity)"
        }
    }

    var selectedNoteDirURL: URL? {
        guard let selectedPath, !notebookDir.isEmpty else { return nil }
        return URL(fileURLWithPath: notebookDir)
            .appendingPathComponent(selectedPath)
            .deletingLastPathComponent()
    }

    var filteredNotes: [Note] {
        switch filter {
        case .all, .tasks:
            return snapshot.notes
        case .folder(let dir):
            return snapshot.notes.filter {
                let parent = ($0.path as NSString).deletingLastPathComponent
                return parent == dir || parent.hasPrefix(dir + "/")
            }
        case .tag(let tag):
            return snapshot.notes.filter { ($0.tags ?? []).contains { $0.caseInsensitiveCompare(tag) == .orderedSame } }
        case .entity(let entity):
            return snapshot.notes.filter { ($0.entities ?? []).contains { $0.caseInsensitiveCompare(entity) == .orderedSame } }
        }
    }

    var currentBacklinks: [Note] {
        guard let selectedPath, let paths = snapshot.backlinks[selectedPath] else { return [] }
        let byPath = Dictionary(uniqueKeysWithValues: snapshot.notes.map { ($0.path, $0) })
        return paths.compactMap { byPath[$0] }
    }

    init() {
        let defaults = UserDefaults.standard
        let stored = defaults.string(forKey: Self.dirKey) ?? ""
        let envDir = ProcessInfo.processInfo.environment["KARTA_DIR"] ?? ""
        self.notebookDir = stored.isEmpty ? envDir : stored
        self.autoSaveOnSwitch = defaults.object(forKey: Self.autoSaveKey) as? Bool ?? true
        self.isPreviewMode = defaults.object(forKey: Self.previewModeKey) as? Bool ?? false
        if let rawLang = defaults.string(forKey: Self.languageKey),
           let savedLang = AppLanguage(rawValue: rawLang) {
            self.language = savedLang
        } else {
            self.language = .systemDefault
        }
        startWatching()
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = t(.openNotebook)
        guard panel.runModal() == .OK, let url = panel.url else { return }

        notebookDir = url.path
        UserDefaults.standard.set(notebookDir, forKey: Self.dirKey)
        selectedPath = nil
        editorText = ""
        savedText = ""
        backStack = []
        forwardStack = []
        startWatching()
        Task { await refresh() }
    }

    private func startWatching() {
        guard !notebookDir.isEmpty else {
            watcher.stop()
            return
        }
        watcher.start(path: notebookDir) { [weak self] in
            Task { @MainActor [weak self] in
                self?.scheduleExternalRefresh()
            }
        }
    }

    private func scheduleExternalRefresh() {
        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled, let self else { return }
            await self.refresh()
            self.reloadSelectedIfClean()
        }
    }

    private func reloadSelectedIfClean() {
        guard !isDirty, let selectedPath, !notebookDir.isEmpty else { return }
        let url = URL(fileURLWithPath: notebookDir).appendingPathComponent(selectedPath)
        guard let diskText = try? String(contentsOf: url, encoding: .utf8), diskText != savedText else { return }
        editorText = diskText
        savedText = diskText
        if isPreviewMode {
            Task { await updatePreview() }
        }
    }

    func refresh() async {
        guard !notebookDir.isEmpty else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let next = try await cli.snapshot(dir: notebookDir)
            if next.dirs != snapshot.dirs {
                folderTree = FolderNode.buildTree(from: next.dirs)
            }
            snapshot = next
            if selectedPath == nil, let first = snapshot.notes.first {
                selectNote(path: first.path, syncFolder: false)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func runSearch() async {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !notebookDir.isEmpty, !q.isEmpty else {
            searchResults = []
            return
        }
        do {
            searchResults = try await cli.search(dir: notebookDir, query: q)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func selectNote(path: String, recordHistory: Bool = true, syncFolder: Bool = true) {
        pendingScrollLine = nil
        highlightTaskText = nil
        if syncFolder {
            syncSidebar(toNotePath: path)
        }
        if recordHistory, let current = selectedPath, current != path {
            backStack.append(current)
            forwardStack.removeAll()
        }

        if autoSaveOnSwitch, isDirty, let current = selectedPath, current != path {
            let currentURL = URL(fileURLWithPath: notebookDir).appendingPathComponent(current)
            if (try? editorText.write(to: currentURL, atomically: true, encoding: .utf8)) != nil {
                savedText = editorText
                Task { await refresh() }
            }
        }

        selectedPath = path
        let url = URL(fileURLWithPath: notebookDir).appendingPathComponent(path)
        do {
            let content = try String(contentsOf: url, encoding: .utf8)
            editorText = content
            savedText = content
            errorMessage = nil
            if isPreviewMode {
                Task { await updatePreview() }
            }
        } catch {
            errorMessage = "\(t(.couldNotRead)) \(path): \(error.localizedDescription)"
        }
    }

    func expandAncestors(of folderPath: String) {
        var current = folderPath
        while !current.isEmpty && current != "." {
            expandedFolders.insert(current)
            current = (current as NSString).deletingLastPathComponent
        }
    }

    private func syncSidebar(toNotePath path: String) {
        let folder = (path as NSString).deletingLastPathComponent
        if folder.isEmpty || folder == "." {
            filter = .all
        } else {
            filter = .folder(folder)
            expandAncestors(of: folder)
        }
    }

    func openTask(_ task: TaskItem) {
        selectedTaskID = task.id
        if selectedPath != task.notePath {
            selectNote(path: task.notePath, syncFolder: filter != .tasks)
        }
        highlightTaskText = task.text
        highlightToken += 1
        pendingScrollLine = task.line
    }

    func goBack() {
        guard let prev = backStack.popLast() else { return }
        if let current = selectedPath {
            forwardStack.append(current)
        }
        selectNote(path: prev, recordHistory: false)
    }

    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        if let current = selectedPath {
            backStack.append(current)
        }
        selectNote(path: next, recordHistory: false)
    }

    func togglePreview() async {
        isPreviewMode.toggle()
        if isPreviewMode {
            await updatePreview()
        }
    }

    func updatePreview() async {
        guard selectedPath != nil else {
            previewHTML = ""
            return
        }
        do {
            previewHTML = try await cli.render(markdown: editorText)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func openWikilink(_ target: String) {
        var trimmed = target.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasPrefix("./") { trimmed = String(trimmed.dropFirst(2)) }
        while trimmed.hasPrefix("/") { trimmed = String(trimmed.dropFirst()) }
        let clean = trimmed.hasSuffix(".md") ? String(trimmed.dropLast(3)) : trimmed
        let targetPath = clean + ".md"

        if let match = snapshot.notes.first(where: { $0.path.caseInsensitiveCompare(targetPath) == .orderedSame }) {
            selectNote(path: match.path)
            return
        }
        if let match = snapshot.notes.first(where: { $0.slug.caseInsensitiveCompare(clean) == .orderedSame }) {
            selectNote(path: match.path)
            return
        }
        if let match = snapshot.notes.first(where: { $0.title.caseInsensitiveCompare(clean) == .orderedSame }) {
            selectNote(path: match.path)
            return
        }
        if let match = snapshot.notes.first(where: { $0.path.lowercased().hasSuffix("/" + targetPath.lowercased()) }) {
            selectNote(path: match.path)
            return
        }
        errorMessage = "\(t(.noteNotFound)): \(target)"
    }

    func saveCurrentNote() async {
        guard let selectedPath, !notebookDir.isEmpty else { return }
        let url = URL(fileURLWithPath: notebookDir).appendingPathComponent(selectedPath)
        do {
            try editorText.write(to: url, atomically: true, encoding: .utf8)
            savedText = editorText
            await refresh()
        } catch {
            errorMessage = "\(t(.couldNotSave)) \(selectedPath): \(error.localizedDescription)"
        }
    }

    func openNewNoteSheet(inFolder folder: String? = nil) {
        if let folder {
            newNoteFolder = folder
        } else if case .folder(let activeDir) = filter {
            newNoteFolder = activeDir
        } else {
            newNoteFolder = ""
        }
        showNewNoteSheet = true
    }

    func createNote(type: String, title: String, folder: String = "") async {
        guard !notebookDir.isEmpty else { return }
        do {
            let res = try await cli.create(dir: notebookDir, type: type, title: title, folder: folder)
            await refresh()
            selectNote(path: res.path)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func createLinkedNote(title: String) async -> String? {
        guard !notebookDir.isEmpty else { return nil }
        do {
            let res = try await cli.create(dir: notebookDir, type: "", title: title)
            await refresh()
            return res.slug
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func moveNote(path: String, toFolder destDir: String) async {
        guard !notebookDir.isEmpty else { return }
        if isDirty, selectedPath == path {
            await saveCurrentNote()
        }
        do {
            let res = try await cli.move(dir: notebookDir, src: path, destDir: destDir)
            let wasSelected = (selectedPath == path)
            await refresh()
            if wasSelected {
                selectNote(path: res.newPath)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func renameNote(path: String, newName: String) async {
        guard !notebookDir.isEmpty else { return }
        if isDirty, selectedPath == path {
            await saveCurrentNote()
        }
        pendingRenameNote = nil
        do {
            let res = try await cli.rename(dir: notebookDir, src: path, newName: newName)
            backStack = backStack.map { $0 == res.oldPath ? res.newPath : $0 }
            forwardStack = forwardStack.map { $0 == res.oldPath ? res.newPath : $0 }
            let wasSelected = (selectedPath == res.oldPath)
            await refresh()
            if wasSelected {
                selectNote(path: res.newPath, recordHistory: false)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func copyFullPath(relativePath: String) {
        guard !notebookDir.isEmpty else { return }
        let fullPath = URL(fileURLWithPath: notebookDir)
            .appendingPathComponent(relativePath)
            .standardizedFileURL
            .path
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(fullPath, forType: .string)
    }

    func revealInFinder(relativePath: String) {
        guard !notebookDir.isEmpty else { return }
        let url = URL(fileURLWithPath: notebookDir)
            .appendingPathComponent(relativePath)
            .standardizedFileURL
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func deleteNote(_ note: Note) async {
        guard !notebookDir.isEmpty else { return }
        pendingDeleteNote = nil
        do {
            try await cli.delete(dir: notebookDir, path: note.path)
            backStack.removeAll { $0 == note.path }
            forwardStack.removeAll { $0 == note.path }

            let visible = filteredNotes
            var nextPath: String?
            if selectedPath == note.path, let idx = visible.firstIndex(where: { $0.path == note.path }) {
                if idx + 1 < visible.count {
                    nextPath = visible[idx + 1].path
                } else if idx > 0 {
                    nextPath = visible[idx - 1].path
                }
            }

            withAnimation(.easeInOut(duration: 0.22)) {
                snapshot.notes.removeAll { $0.path == note.path }
                if selectedPath == note.path {
                    if let nextPath {
                        selectNote(path: nextPath, recordHistory: false)
                    } else {
                        selectedPath = nil
                        editorText = ""
                        savedText = ""
                        previewHTML = ""
                    }
                }
            }
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func openNewFolderSheet(parent: String = "") {
        newFolderParent = parent
        showNewFolderSheet = true
    }

    func noteCount(inFolder dir: String) -> Int {
        snapshot.notes.filter {
            let parent = ($0.path as NSString).deletingLastPathComponent
            return parent == dir || parent.hasPrefix(dir + "/")
        }.count
    }

    func createFolder(name: String, parent: String) async {
        guard !notebookDir.isEmpty else { return }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { return }
        let rel = parent.isEmpty ? cleanName : "\(parent)/\(cleanName)"
        do {
            try await cli.createFolder(dir: notebookDir, path: rel)
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteFolder(_ relPath: String) async {
        guard !notebookDir.isEmpty else { return }
        pendingDeleteFolder = nil
        do {
            try await cli.deleteFolder(dir: notebookDir, path: relPath, force: true)
            let prefix = relPath + "/"
            backStack.removeAll { $0.hasPrefix(prefix) }
            forwardStack.removeAll { $0.hasPrefix(prefix) }
            if let current = selectedPath, current.hasPrefix(prefix) {
                selectedPath = nil
                editorText = ""
                savedText = ""
                previewHTML = ""
            }
            if case .folder(let active) = filter, active == relPath || active.hasPrefix(prefix) {
                filter = .all
            }
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadTypes() async {
        guard !notebookDir.isEmpty else {
            typeDefinitions = []
            return
        }
        do {
            typeDefinitions = try await cli.listTypes(dir: notebookDir)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func initStarterConfig() async {
        guard !notebookDir.isEmpty else { return }
        do {
            try await cli.initConfig(dir: notebookDir)
            await loadTypes()
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveType(_ def: TypeDefinition) async {
        guard !notebookDir.isEmpty else { return }
        do {
            _ = try await cli.saveType(dir: notebookDir, type: def)
            await loadTypes()
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteType(name: String) async {
        guard !notebookDir.isEmpty else { return }
        do {
            try await cli.deleteType(dir: notebookDir, name: name)
            await loadTypes()
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
