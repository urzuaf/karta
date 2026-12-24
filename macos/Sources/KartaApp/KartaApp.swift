import AppKit
import SwiftUI

@main
struct KartaApp: App {
    @State private var store = NotebookStore()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(store: store)
                .frame(minWidth: 820, minHeight: 520)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Abrir notebook…") { store.chooseFolder() }
                    .keyboardShortcut("o", modifiers: .command)

                Divider()

                Button("Nueva nota") { store.openNewNoteSheet() }
                    .keyboardShortcut("n", modifiers: .command)
                    .disabled(store.notebookDir.isEmpty)

                Button("Abrir Daily de hoy") {
                    Task { await store.openDaily() }
                }
                .keyboardShortcut("d", modifiers: .command)
                .disabled(store.notebookDir.isEmpty || !store.hasDailyType)
            }
            CommandGroup(replacing: .saveItem) {
                Button("Guardar nota") {
                    Task { await store.saveCurrentNote() }
                }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(!store.isDirty)

                Divider()

                Button("Eliminar nota…") {
                    store.pendingDeleteNote = store.selectedNote
                }
                .keyboardShortcut(.delete, modifiers: [.command, .shift])
                .disabled(store.selectedNote == nil)
            }
            CommandGroup(after: .toolbar) {
                Button("Buscar en el notebook") {
                    store.isSearchPresented = true
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
                .disabled(store.notebookDir.isEmpty)

                Divider()

                Button("Atrás") { store.goBack() }
                    .keyboardShortcut("[", modifiers: .command)
                    .disabled(!store.canGoBack)

                Button("Adelante") { store.goForward() }
                    .keyboardShortcut("]", modifiers: .command)
                    .disabled(!store.canGoForward)

                Divider()

                Button(store.isPreviewMode ? "Modo edición" : "Vista previa") {
                    Task { await store.togglePreview() }
                }
                .keyboardShortcut("e", modifiers: .command)
                .disabled(store.selectedPath == nil)

                Button("Refrescar índice") {
                    Task { await store.refresh() }
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(store.notebookDir.isEmpty)
            }
        }

        Settings {
            SettingsView(store: store)
        }
    }
}
