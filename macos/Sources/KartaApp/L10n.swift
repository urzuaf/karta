import Foundation

enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case es
    case en

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .es: "Español"
        case .en: "English"
        }
    }

    static var systemDefault: AppLanguage {
        Locale.preferredLanguages.first?.hasPrefix("en") == true ? .en : .es
    }
}

enum L10nKey: Hashable, Sendable {
    // Navigation & Sidebar
    case allNotes
    case pendingTasks
    case folders
    case newFolder
    case newSubfolder
    case newSubfolderIn
    case newNoteHere
    case changeIcon
    case deleteFolder
    case openNotebook
    case openNotebookEllipsis

    // Toolbar & Menus
    case back
    case forward
    case previousNoteTooltip
    case nextNoteTooltip
    case newNote
    case saveNote
    case renameNoteEllipsis
    case renameNoteTitle
    case renameAction
    case noteFileNamePlaceholder
    case deleteNoteEllipsis
    case searchInNotebook
    case editMode
    case previewMode
    case switchToEditTooltip
    case switchToPreviewTooltip
    case refreshIndex
    case unsavedChangesTooltip

    // Middle list & filters
    case searchPlaceholder
    case tags
    case entities
    case filterByTagTooltip
    case filterByEntityTooltip
    case clearFilterTooltip
    case filterPlaceholderPrefix
    case moveTo
    case copyPath
    case revealInFinder
    case backlinks

    // Empty states
    case openNotebookTitle
    case selectNoteTitle
    case openNotebookDesc
    case selectNoteDesc

    // Dialogs & Sheets
    case cancel
    case create
    case delete
    case save
    case folderNamePlaceholder
    case typeLabel
    case freeformNoTemplate
    case folderLabel
    case notebookRoot
    case defaultForType
    case titleLabel
    case titleOptionalToday
    case deleteNoteConfirmTitle
    case deleteFolderConfirmTitle
    case createLinkedNotePrefix

    // Settings
    case generalTab
    case typesAndTemplatesTab
    case notesFolder
    case notSelected
    case changeEllipsis
    case autoSaveOnSwitch
    case languageLabel
    case openNotebookFirst
    case noTypesHint
    case nameLabel
    case namePlaceholder
    case folderPlaceholder
    case fileLabel
    case tagsPlaceholder
    case inheritLastToggle
    case inheritLastHelp
    case templateLabel
    case saveType
    case typeSaved
    case newTypeTooltip
    case deleteTypeTooltip
    case rootFolderLabel

    // Folder icons
    case folderIconTitle
    case restoreDefault

    // Errors
    case noteNotFound
    case couldNotRead
    case couldNotSave
}

enum L10n {
    private static let tables: [AppLanguage: [L10nKey: String]] = [
        .es: [
            .allNotes: "Todas las notas",
            .pendingTasks: "Tareas pendientes",
            .folders: "Carpetas",
            .newFolder: "Nueva carpeta",
            .newSubfolder: "Nueva subcarpeta…",
            .newSubfolderIn: "Nueva subcarpeta en",
            .newNoteHere: "Nueva nota aquí",
            .changeIcon: "Cambiar ícono…",
            .deleteFolder: "Eliminar carpeta…",
            .openNotebook: "Abrir notebook",
            .openNotebookEllipsis: "Abrir notebook…",

            .back: "Atrás",
            .forward: "Adelante",
            .previousNoteTooltip: "Nota anterior (⌘[)",
            .nextNoteTooltip: "Nota siguiente (⌘])",
            .newNote: "Nueva nota",
            .saveNote: "Guardar nota",
            .renameNoteEllipsis: "Renombrar…",
            .renameNoteTitle: "Renombrar nota",
            .renameAction: "Renombrar",
            .noteFileNamePlaceholder: "Nuevo nombre de archivo",
            .deleteNoteEllipsis: "Eliminar nota…",
            .searchInNotebook: "Buscar en el notebook",
            .editMode: "Modo edición",
            .previewMode: "Vista previa",
            .switchToEditTooltip: "Cambiar a modo edición (⌘E)",
            .switchToPreviewTooltip: "Cambiar a vista previa (⌘E)",
            .refreshIndex: "Refrescar índice",
            .unsavedChangesTooltip: "Cambios sin guardar (⌘S)",

            .searchPlaceholder: "Buscar por nombre o contenido (⇧⌘F)",
            .tags: "Tags",
            .entities: "Entidades",
            .filterByTagTooltip: "Filtrar por #tag",
            .filterByEntityTooltip: "Filtrar por @entidad",
            .clearFilterTooltip: "Quitar filtro",
            .filterPlaceholderPrefix: "Filtrar",
            .moveTo: "Mover a…",
            .copyPath: "Copiar ruta",
            .revealInFinder: "Mostrar en Finder",
            .backlinks: "Backlinks:",

            .openNotebookTitle: "Abre un notebook",
            .selectNoteTitle: "Selecciona una nota",
            .openNotebookDesc: "Elige una carpeta de archivos Markdown (⌘O) para comenzar.",
            .selectNoteDesc: "Elige una nota de la lista o crea una nueva con ⌘N.",

            .cancel: "Cancelar",
            .create: "Crear",
            .delete: "Eliminar",
            .save: "Guardar",
            .folderNamePlaceholder: "Nombre de la carpeta",
            .typeLabel: "Tipo",
            .freeformNoTemplate: "Libre (sin plantilla)",
            .folderLabel: "Carpeta",
            .notebookRoot: "Raíz del notebook",
            .defaultForType: "Por defecto del tipo",
            .titleLabel: "Título",
            .titleOptionalToday: "Título (opcional, usa fecha de hoy)",
            .deleteNoteConfirmTitle: "¿Eliminar nota?",
            .deleteFolderConfirmTitle: "¿Eliminar carpeta?",
            .createLinkedNotePrefix: "Crear nota",

            .generalTab: "General",
            .typesAndTemplatesTab: "Tipos y Plantillas",
            .notesFolder: "Carpeta de notas",
            .notSelected: "Sin seleccionar",
            .changeEllipsis: "Cambiar…",
            .autoSaveOnSwitch: "Autoguardar al cambiar de nota",
            .languageLabel: "Idioma",
            .openNotebookFirst: "Abre un notebook primero",
            .noTypesHint: "Aún no tienes tipos de nota. Completa el formulario y pulsa Guardar tipo (o usa +) para crear el primero.",
            .nameLabel: "Nombre",
            .namePlaceholder: "ej. libro, diaria, snippet",
            .folderPlaceholder: "ej. libros, diarias, notas",
            .fileLabel: "Archivo",
            .tagsPlaceholder: "separados por coma (opcional)",
            .inheritLastToggle: "Heredar contenido de la última nota",
            .inheritLastHelp: "Si defines una plantilla, se usa solo cuando la carpeta está vacía.",
            .templateLabel: "Plantilla Markdown (opcional — variables: {{.Title}}, {{.Date}}, {{.Slug}})",
            .saveType: "Guardar tipo",
            .typeSaved: "Tipo guardado",
            .newTypeTooltip: "Nuevo tipo",
            .deleteTypeTooltip: "Eliminar tipo",
            .rootFolderLabel: "raíz",

            .folderIconTitle: "Ícono de carpeta",
            .restoreDefault: "Restaurar predeterminado",

            .noteNotFound: "Nota no encontrada",
            .couldNotRead: "No se pudo leer",
            .couldNotSave: "No se pudo guardar",
        ],
        .en: [
            .allNotes: "All Notes",
            .pendingTasks: "Pending Tasks",
            .folders: "Folders",
            .newFolder: "New Folder",
            .newSubfolder: "New Subfolder…",
            .newSubfolderIn: "New subfolder in",
            .newNoteHere: "New Note Here",
            .changeIcon: "Change Icon…",
            .deleteFolder: "Delete Folder…",
            .openNotebook: "Open Notebook",
            .openNotebookEllipsis: "Open Notebook…",

            .back: "Back",
            .forward: "Forward",
            .previousNoteTooltip: "Previous note (⌘[)",
            .nextNoteTooltip: "Next note (⌘])",
            .newNote: "New Note",
            .saveNote: "Save Note",
            .renameNoteEllipsis: "Rename…",
            .renameNoteTitle: "Rename Note",
            .renameAction: "Rename",
            .noteFileNamePlaceholder: "New filename",
            .deleteNoteEllipsis: "Delete Note…",
            .searchInNotebook: "Search Notebook",
            .editMode: "Edit Mode",
            .previewMode: "Preview",
            .switchToEditTooltip: "Switch to edit mode (⌘E)",
            .switchToPreviewTooltip: "Switch to preview mode (⌘E)",
            .refreshIndex: "Refresh Index",
            .unsavedChangesTooltip: "Unsaved changes (⌘S)",

            .searchPlaceholder: "Search by name or content (⇧⌘F)",
            .tags: "Tags",
            .entities: "Entities",
            .filterByTagTooltip: "Filter by #tag",
            .filterByEntityTooltip: "Filter by @entity",
            .clearFilterTooltip: "Clear filter",
            .filterPlaceholderPrefix: "Filter",
            .moveTo: "Move to…",
            .copyPath: "Copy Path",
            .revealInFinder: "Reveal in Finder",
            .backlinks: "Backlinks:",

            .openNotebookTitle: "Open a Notebook",
            .selectNoteTitle: "Select a Note",
            .openNotebookDesc: "Choose a folder of Markdown files (⌘O) to get started.",
            .selectNoteDesc: "Pick a note from the list or create a new one with ⌘N.",

            .cancel: "Cancel",
            .create: "Create",
            .delete: "Delete",
            .save: "Save",
            .folderNamePlaceholder: "Folder name",
            .typeLabel: "Type",
            .freeformNoTemplate: "Freeform (no template)",
            .folderLabel: "Folder",
            .notebookRoot: "Notebook root",
            .defaultForType: "Default for type",
            .titleLabel: "Title",
            .titleOptionalToday: "Title (optional, uses today's date)",
            .deleteNoteConfirmTitle: "Delete note?",
            .deleteFolderConfirmTitle: "Delete folder?",
            .createLinkedNotePrefix: "Create note",

            .generalTab: "General",
            .typesAndTemplatesTab: "Types & Templates",
            .notesFolder: "Notes Folder",
            .notSelected: "Not selected",
            .changeEllipsis: "Change…",
            .autoSaveOnSwitch: "Auto-save when switching notes",
            .languageLabel: "Language",
            .openNotebookFirst: "Open a notebook first",
            .noTypesHint: "You don't have any note types yet. Fill out the form and click Save Type (or +) to create your first one.",
            .nameLabel: "Name",
            .namePlaceholder: "e.g. book, daily, snippet",
            .folderPlaceholder: "e.g. books, daily, notes",
            .fileLabel: "Filename",
            .tagsPlaceholder: "comma-separated (optional)",
            .inheritLastToggle: "Inherit content from last note",
            .inheritLastHelp: "If a template is set, it is only used when the folder is empty.",
            .templateLabel: "Markdown Template (optional — variables: {{.Title}}, {{.Date}}, {{.Slug}})",
            .saveType: "Save Type",
            .typeSaved: "Type saved",
            .newTypeTooltip: "New type",
            .deleteTypeTooltip: "Delete type",
            .rootFolderLabel: "root",

            .folderIconTitle: "Folder Icon",
            .restoreDefault: "Restore Default",

            .noteNotFound: "Note not found",
            .couldNotRead: "Could not read",
            .couldNotSave: "Could not save",
        ],
    ]

    static func t(_ key: L10nKey, lang: AppLanguage) -> String {
        tables[lang]?[key] ?? tables[.en]?[key] ?? ""
    }

    static func deleteNoteMessage(title: String, path: String, lang: AppLanguage) -> String {
        switch lang {
        case .es: "Se eliminará permanentemente \"\(title)\" (\(path))."
        case .en: "\"\(title)\" (\(path)) will be permanently deleted."
        }
    }

    static func deleteFolderMessage(folder: String, noteCount: Int, lang: AppLanguage) -> String {
        switch lang {
        case .es:
            if noteCount > 0 {
                return "Se eliminará permanentemente la carpeta \"\(folder)\" y sus \(noteCount) nota\(noteCount == 1 ? "" : "s")."
            }
            return "Se eliminará la carpeta \"\(folder)\"."
        case .en:
            if noteCount > 0 {
                return "Folder \"\(folder)\" and its \(noteCount) note\(noteCount == 1 ? "" : "s") will be permanently deleted."
            }
            return "Folder \"\(folder)\" will be deleted."
        }
    }
}
