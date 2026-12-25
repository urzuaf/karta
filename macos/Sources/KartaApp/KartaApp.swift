import AppKit
import SwiftUI

@main
struct KartaApp: App {
    @State private var store = NotebookStore()

    init() {
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "--export-icon"), idx + 1 < args.count {
            _ = NSApplication.shared
            do {
                try KartaBrand.exportAppIconPNG(to: args[idx + 1])
                exit(0)
            } catch {
                fputs("Failed to export icon: \(error)\n", stderr)
                exit(1)
            }
        }

        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.applicationIconImage = KartaBrand.makeAppIcon()
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(store: store)
                .frame(minWidth: 820, minHeight: 520)
                .tint(KartaBrand.accent)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(store.t(.openNotebookEllipsis)) { store.chooseFolder() }
                    .keyboardShortcut("o", modifiers: .command)

                Divider()

                Button(store.t(.newNote)) { store.openNewNoteSheet() }
                    .keyboardShortcut("n", modifiers: .command)
                    .disabled(store.notebookDir.isEmpty)
            }
            CommandGroup(replacing: .saveItem) {
                Button(store.t(.saveNote)) {
                    Task { await store.saveCurrentNote() }
                }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(!store.isDirty)

                Divider()

                Button(store.t(.deleteNoteEllipsis)) {
                    store.pendingDeleteNote = store.selectedNote
                }
                .keyboardShortcut(.delete, modifiers: [.command, .shift])
                .disabled(store.selectedNote == nil)
            }
            CommandGroup(after: .toolbar) {
                Button(store.t(.searchInNotebook)) {
                    store.isSearchPresented = true
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
                .disabled(store.notebookDir.isEmpty)

                Divider()

                Button(store.t(.back)) { store.goBack() }
                    .keyboardShortcut("[", modifiers: .command)
                    .disabled(!store.canGoBack)

                Button(store.t(.forward)) { store.goForward() }
                    .keyboardShortcut("]", modifiers: .command)
                    .disabled(!store.canGoForward)

                Divider()

                Button(store.isPreviewMode ? store.t(.editMode) : store.t(.previewMode)) {
                    Task { await store.togglePreview() }
                }
                .keyboardShortcut("e", modifiers: .command)
                .disabled(store.selectedPath == nil)

                Button(store.t(.refreshIndex)) {
                    Task { await store.refresh() }
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(store.notebookDir.isEmpty)
            }
        }

        Settings {
            SettingsView(store: store)
                .tint(KartaBrand.accent)
        }
    }
}
