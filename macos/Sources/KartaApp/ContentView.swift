import SwiftUI

struct ContentView: View {
    @Bindable var store: NotebookStore
    @Namespace private var selectionNS
    @State private var showTagsPopover = false
    @State private var showEntitiesPopover = false
    @State private var wikilinkContext: WikilinkContext?
    @State private var wikilinkIndex = 0
    @State private var editorBridge = EditorBridge()

    var body: some View {
        NavigationSplitView {
            sidebar
        } content: {
            middleList
        } detail: {
            editorPane
        }
        .navigationTitle(store.navigationTitle)
        .toolbar {
            ToolbarItemGroup {
                Button {
                    store.goBack()
                } label: {
                    Label(store.t(.back), systemImage: "chevron.left")
                }
                .help(store.t(.previousNoteTooltip))
                .disabled(!store.canGoBack)

                Button {
                    store.goForward()
                } label: {
                    Label(store.t(.forward), systemImage: "chevron.right")
                }
                .help(store.t(.nextNoteTooltip))
                .disabled(!store.canGoForward)

                Button {
                    store.openNewNoteSheet()
                } label: {
                    Label(store.t(.newNote), systemImage: "square.and.pencil")
                }
                .help("\(store.t(.newNote)) (⌘N)")
                .disabled(store.notebookDir.isEmpty)

                Button {
                    Task { await store.togglePreview() }
                } label: {
                    Image(systemName: store.isPreviewMode ? "pencil" : "eye")
                        .frame(width: 18, height: 18)
                }
                .help(store.isPreviewMode ? store.t(.switchToEditTooltip) : store.t(.switchToPreviewTooltip))
                .disabled(store.selectedPath == nil)
            }
        }
        .sheet(isPresented: $store.showNewNoteSheet) {
            NewNoteSheet(store: store)
        }
        .sheet(isPresented: $store.showNewFolderSheet) {
            NewFolderSheet(store: store)
        }
        .sheet(item: $store.pendingRenameNote) { note in
            RenameNoteSheet(store: store, note: note)
        }
        .alert(
            store.t(.deleteFolderConfirmTitle),
            isPresented: Binding(
                get: { store.pendingDeleteFolder != nil },
                set: { if !$0 { store.pendingDeleteFolder = nil } }
            ),
            presenting: store.pendingDeleteFolder
        ) { folder in
            Button(store.t(.cancel), role: .cancel) { store.pendingDeleteFolder = nil }
            Button(store.t(.delete), role: .destructive) {
                Task { await store.deleteFolder(folder) }
            }
        } message: { folder in
            Text(L10n.deleteFolderMessage(folder: folder, noteCount: store.noteCount(inFolder: folder), lang: store.language))
        }
        .alert(
            store.t(.deleteNoteConfirmTitle),
            isPresented: Binding(
                get: { store.pendingDeleteNote != nil },
                set: { if !$0 { store.pendingDeleteNote = nil } }
            ),
            presenting: store.pendingDeleteNote
        ) { note in
            Button(store.t(.cancel), role: .cancel) { store.pendingDeleteNote = nil }
            Button(store.t(.delete), role: .destructive) {
                Task { await store.deleteNote(note) }
            }
        } message: { note in
            Text(L10n.deleteNoteMessage(title: note.title, path: note.path, lang: store.language))
        }
        .task {
            await store.refresh()
        }
    }

    private var sidebar: some View {
        List {
            Section {
                sidebarItem(
                    title: store.t(.allNotes),
                    systemImage: "doc.text",
                    badge: store.snapshot.notes.count,
                    isSelected: store.filter == .all
                ) { store.filter = .all }

                sidebarItem(
                    title: store.t(.pendingTasks),
                    systemImage: "checklist",
                    badge: store.snapshot.tasks.count,
                    isSelected: store.filter == .tasks
                ) { store.filter = .tasks }
            }

            if !store.notebookDir.isEmpty {
                Section {
                    ForEach(store.folderTree) { node in
                        FolderTreeRow(
                            node: node,
                            store: store
                        )
                    }
                } header: {
                    HStack {
                        Text(store.t(.folders))
                        Spacer()
                        Button {
                            store.openNewFolderSheet()
                        } label: {
                            Image(systemName: "folder.badge.plus")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .padding(.trailing, 8)
                        .help(store.t(.newFolder))
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(SidebarVibrancy().ignoresSafeArea())
        .navigationSplitViewColumnWidth(min: 180, ideal: 220)
    }

    private func sidebarItem(
        title: String,
        systemImage: String,
        badge: Int,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Label {
            Text(title).fontWeight(isSelected ? .medium : .regular)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(isSelected ? KartaBrand.accent : .secondary)
        }
        .badge(badge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
        .listRowBackground(sidebarRowHighlight(isSelected))
    }

    private var middleList: some View {
        VStack(spacing: 0) {
            if !store.snapshot.tags.isEmpty || !store.snapshot.entities.isEmpty {
                filterBar
                Divider()
            }

            if let error = store.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.red.opacity(0.08))
            }

            if !store.searchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                List(store.searchResults) { match in
                    Button {
                        store.selectNote(path: match.notePath)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(match.noteTitle).font(.headline)
                            Text(match.line > 0 ? "L\(match.line): \(match.text)" : match.notePath)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                    .buttonStyle(.plain)
                }
            } else if store.filter == .tasks {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(store.snapshot.tasks) { task in
                            let isSelected = store.selectedTaskID == task.id
                            VStack(spacing: 0) {
                                TaskRowView(task: task, isSelected: isSelected)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation(.easeInOut(duration: 0.16)) {
                                            store.openTask(task)
                                        }
                                    }
                                Divider().opacity(0.35).padding(.leading, 12)
                            }
                        }
                    }
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(store.filteredNotes) { note in
                            let isSelected = store.selectedPath == note.path
                            VStack(spacing: 0) {
                                NoteRowView(note: note, isSelected: isSelected, selectionNS: selectionNS)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                                            store.selectNote(path: note.path, syncFolder: false)
                                        }
                                    }
                                    .draggable(note.path)
                                    .contextMenu {
                                        Button(store.t(.renameNoteEllipsis)) {
                                            store.pendingRenameNote = note
                                        }
                                        if !store.snapshot.dirs.isEmpty {
                                            Menu(store.t(.moveTo)) {
                                                ForEach(store.snapshot.dirs, id: \.self) { dir in
                                                    Button(dir) {
                                                        Task { await store.moveNote(path: note.path, toFolder: dir) }
                                                    }
                                                }
                                            }
                                        }
                                        Divider()
                                        Button(store.t(.copyPath)) {
                                            store.copyFullPath(relativePath: note.path)
                                        }
                                        Button(store.t(.revealInFinder)) {
                                            store.revealInFinder(relativePath: note.path)
                                        }
                                        Divider()
                                        Button(store.t(.deleteNoteEllipsis), role: .destructive) {
                                            store.pendingDeleteNote = note
                                        }
                                    }
                                Divider().opacity(0.35).padding(.leading, 12)
                            }
                            .transition(.asymmetric(
                                insertion: .opacity,
                                removal: .scale(scale: 0.85).combined(with: .opacity)
                            ))
                        }
                    }
                }
            }
        }
        .searchable(
            text: $store.searchQuery,
            isPresented: $store.isSearchPresented,
            prompt: store.t(.searchPlaceholder)
        )
        .onChange(of: store.searchQuery) { _, _ in
            Task { await store.runSearch() }
        }
        .onChange(of: store.pendingScrollLine) { _, line in
            guard let line else { return }
            store.pendingScrollLine = nil
            guard !store.isPreviewMode else { return }
            DispatchQueue.main.async {
                editorBridge.scrollToLine(line)
            }
        }
        .navigationSplitViewColumnWidth(min: 220, ideal: 260)
    }

    private var filterBar: some View {
        HStack(spacing: 6) {
            if !store.snapshot.tags.isEmpty {
                Button {
                    showTagsPopover = true
                } label: {
                    Label("\(store.snapshot.tags.count)", systemImage: "number")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(store.t(.filterByTagTooltip))
                .popover(isPresented: $showTagsPopover, arrowEdge: .bottom) {
                    FilterPopover(title: store.t(.tags), prefix: "#", filterPrefix: store.t(.filterPlaceholderPrefix), items: store.snapshot.tags) { tag in
                        store.filter = .tag(tag)
                        showTagsPopover = false
                    }
                }
            }

            if !store.snapshot.entities.isEmpty {
                Button {
                    showEntitiesPopover = true
                } label: {
                    Label("\(store.snapshot.entities.count)", systemImage: "at")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(store.t(.filterByEntityTooltip))
                .popover(isPresented: $showEntitiesPopover, arrowEdge: .bottom) {
                    FilterPopover(title: store.t(.entities), prefix: "@", filterPrefix: store.t(.filterPlaceholderPrefix), items: store.snapshot.entities) { entity in
                        store.filter = .entity(entity)
                        showEntitiesPopover = false
                    }
                }
            }

            if case .tag(let tag) = store.filter {
                activeFilterChip("#\(tag)")
            } else if case .entity(let entity) = store.filter {
                activeFilterChip("@\(entity)")
            }

            Spacer()
        }
        .tint(.primary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }

    private func activeFilterChip(_ label: String) -> some View {
        Button {
            store.filter = .all
        } label: {
            HStack(spacing: 4) {
                Text(label).lineLimit(1)
                Image(systemName: "xmark.circle.fill")
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.primary.opacity(0.10))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(store.t(.clearFilterTooltip))
    }

    @ViewBuilder
    private var editorPane: some View {
        if let note = store.selectedNote {
            VStack(spacing: 0) {
                if store.isPreviewMode {
                    if let tags = note.tags, !tags.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(tags, id: \.self) { tag in
                                Button("#\(tag)") {
                                    store.filter = .tag(tag)
                                }
                                .buttonStyle(.plain)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(KartaBrand.accent)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(KartaBrand.accent.opacity(0.12))
                                .clipShape(Capsule())
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 28)
                        .padding(.top, 14)
                        .padding(.bottom, 4)
                    }

                    MarkdownPreview(
                        bodyHTML: store.previewHTML,
                        baseURL: store.selectedNoteDirURL,
                        highlightTaskText: store.highlightTaskText,
                        highlightToken: store.highlightToken,
                        onOpenWikilink: { store.openWikilink($0) },
                        onSelectEntity: { store.filter = .entity($0) }
                    )
                } else {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(note.title).font(.title3.bold())
                                if store.isDirty {
                                    Circle()
                                        .fill(.orange)
                                        .frame(width: 8, height: 8)
                                        .help(store.t(.unsavedChangesTooltip))
                                }
                            }
                            Text(note.path).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)

                    Divider()

                    let suggestions = wikilinkSuggestions
                    ZStack(alignment: .bottomLeading) {
                        MarkdownEditor(
                            text: $store.editorText,
                            wikilink: $wikilinkContext,
                            highlightedIndex: $wikilinkIndex,
                            bridge: editorBridge,
                            suggestionsCount: suggestions.count,
                            onConfirmSuggestion: { confirmWikilinkSuggestion(suggestions) }
                        )

                        if wikilinkContext != nil, !suggestions.isEmpty {
                            WikilinkPopup(
                                suggestions: suggestions,
                                highlightedIndex: wikilinkIndex,
                                createPrefix: store.t(.createLinkedNotePrefix),
                                onSelect: { applyWikilinkSuggestion($0) }
                            )
                            .padding(12)
                        }
                    }
                }

                if !store.currentBacklinks.isEmpty {
                    Divider()
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Text(store.t(.backlinks))
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            ForEach(store.currentBacklinks) { bl in
                                Button(bl.title) {
                                    withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                                        store.selectNote(path: bl.path)
                                    }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                        .tint(.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                    }
                }
            }
        } else {
            VStack(spacing: 14) {
                RavenLogo(color: KartaBrand.accent.opacity(0.32))
                    .frame(width: 84, height: 84)

                VStack(spacing: 4) {
                    Text(store.notebookDir.isEmpty ? store.t(.openNotebookTitle) : store.t(.selectNoteTitle))
                        .font(.title3.weight(.semibold))
                    Text(store.notebookDir.isEmpty ? store.t(.openNotebookDesc) : store.t(.selectNoteDesc))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                if store.notebookDir.isEmpty {
                    Button(store.t(.openNotebookEllipsis)) { store.chooseFolder() }
                        .buttonStyle(.borderedProminent)
                        .padding(.top, 4)
                } else {
                    HStack(spacing: 8) {
                        shortcutBadge("⌘N", help: store.t(.newNote))
                        Text("·").foregroundStyle(.quaternary)
                        shortcutBadge("⇧⌘F", help: store.t(.searchInNotebook))
                        Text("·").foregroundStyle(.quaternary)
                        shortcutBadge("⌘E", help: store.t(.previewMode))
                    }
                    .padding(.top, 6)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func shortcutBadge(_ keys: String, help: String) -> some View {
        Text(keys)
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color.primary.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            .help(help)
    }

    private var wikilinkSuggestions: [WikilinkSuggestion] {
        guard let ctx = wikilinkContext else { return [] }
        let q = ctx.query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches: [Note]
        if q.isEmpty {
            matches = Array(store.snapshot.notes.prefix(8))
        } else {
            matches = Array(store.snapshot.notes.filter {
                $0.title.localizedCaseInsensitiveContains(q) ||
                $0.slug.localizedCaseInsensitiveContains(q) ||
                $0.path.localizedCaseInsensitiveContains(q)
            }.prefix(8))
        }

        var items = matches.map { WikilinkSuggestion.existing($0) }
        let hasExact = matches.contains {
            $0.slug.caseInsensitiveCompare(q) == .orderedSame ||
            $0.title.caseInsensitiveCompare(q) == .orderedSame
        }
        if !q.isEmpty && !hasExact {
            items.append(.createNew(q))
        }
        return items
    }

    private func confirmWikilinkSuggestion(_ suggestions: [WikilinkSuggestion]) {
        guard !suggestions.isEmpty else { return }
        let idx = min(max(wikilinkIndex, 0), suggestions.count - 1)
        applyWikilinkSuggestion(suggestions[idx])
    }

    private func applyWikilinkSuggestion(_ suggestion: WikilinkSuggestion) {
        guard let ctx = wikilinkContext else { return }
        wikilinkContext = nil
        wikilinkIndex = 0

        switch suggestion {
        case .existing(let note):
            editorBridge.insertWikilink(range: ctx.range, slug: note.slug)
        case .createNew(let title):
            Task {
                if let slug = await store.createLinkedNote(title: title) {
                    editorBridge.insertWikilink(range: ctx.range, slug: slug)
                }
            }
        }
    }
}

private struct NewFolderSheet: View {
    @Bindable var store: NotebookStore
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(store.newFolderParent.isEmpty ? store.t(.newFolder) : "\(store.t(.newSubfolderIn)) \(store.newFolderParent)")
                .font(.headline)

            TextField(store.t(.folderNamePlaceholder), text: $name)
                .textFieldStyle(.roundedBorder)
                .onSubmit { submit() }

            HStack {
                Spacer()
                Button(store.t(.cancel)) { store.showNewFolderSheet = false }
                    .keyboardShortcut(.cancelAction)
                Button(store.t(.create)) { submit() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 340)
    }

    private func submit() {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let parent = store.newFolderParent
        store.showNewFolderSheet = false
        Task { await store.createFolder(name: clean, parent: parent) }
    }
}

private struct RenameNoteSheet: View {
    @Bindable var store: NotebookStore
    let note: Note
    @State private var name: String

    init(store: NotebookStore, note: Note) {
        self.store = store
        self.note = note
        let base = URL(fileURLWithPath: note.path).deletingPathExtension().lastPathComponent
        self._name = State(initialValue: base)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(store.t(.renameNoteTitle))
                .font(.headline)

            TextField(store.t(.noteFileNamePlaceholder), text: $name)
                .textFieldStyle(.roundedBorder)
                .onSubmit { submit() }

            HStack {
                Spacer()
                Button(store.t(.cancel)) { store.pendingRenameNote = nil }
                    .keyboardShortcut(.cancelAction)
                Button(store.t(.renameAction)) { submit() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 340)
    }

    private func submit() {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        Task { await store.renameNote(path: note.path, newName: clean) }
    }
}

private struct NewNoteSheet: View {
    @Bindable var store: NotebookStore
    @State private var selectedType: String = ""
    @State private var selectedFolder: String = ""
    @State private var title: String = ""

    private var allowsEmptyTitle: Bool {
        store.isInheritType(selectedType)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(store.t(.newNote)).font(.headline)

            Picker(store.t(.typeLabel), selection: $selectedType) {
                Text(store.t(.freeformNoTemplate)).tag("")
                ForEach(store.snapshot.types, id: \.self) { type in
                    Text(type).tag(type)
                }
            }

            if !store.snapshot.dirs.isEmpty {
                Picker(store.t(.folderLabel), selection: $selectedFolder) {
                    Text(selectedType.isEmpty ? store.t(.notebookRoot) : store.t(.defaultForType)).tag("")
                    ForEach(store.snapshot.dirs, id: \.self) { dir in
                        Text(dir).tag(dir)
                    }
                }
            }

            TextField(
                allowsEmptyTitle ? store.t(.titleOptionalToday) : store.t(.titleLabel),
                text: $title
            )
            .textFieldStyle(.roundedBorder)
            .onSubmit { submit() }

            HStack {
                Spacer()
                Button(store.t(.cancel)) { store.showNewNoteSheet = false }
                    .keyboardShortcut(.cancelAction)
                Button(store.t(.create)) { submit() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty && !allowsEmptyTitle)
            }
        }
        .padding(20)
        .frame(width: 380)
        .onAppear {
            selectedFolder = store.newNoteFolder
            if !selectedType.isEmpty && !store.snapshot.types.contains(selectedType) {
                selectedType = ""
            }
        }
    }

    private func submit() {
        let chosenType = selectedType
        let chosenFolder = selectedFolder
        let chosenTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !chosenTitle.isEmpty || allowsEmptyTitle else { return }
        store.showNewNoteSheet = false
        Task { await store.createNote(type: chosenType, title: chosenTitle, folder: chosenFolder) }
    }
}

private struct TaskRowView: View {
    let task: TaskItem
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(task.text)
                .font(.body)
                .lineLimit(2)
            Text("\(task.noteTitle) · L\(task.line)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if isSelected {
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(KartaBrand.accent)
                        .frame(width: 4)
                    Rectangle()
                        .fill(Color.primary.opacity(0.07))
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
    }
}

private struct NoteRowView: View {
    let note: Note
    let isSelected: Bool
    let selectionNS: Namespace.ID

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(note.title)
                .font(.headline)
                .lineLimit(1)

            if let excerpt = note.excerpt, !excerpt.isEmpty {
                Text(excerpt)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Text(note.date ?? note.path)
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if isSelected {
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(KartaBrand.accent)
                        .frame(width: 4)
                    Rectangle()
                        .fill(Color.primary.opacity(0.07))
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .matchedGeometryEffect(id: "selectedNoteCard", in: selectionNS)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
    }
}

@ViewBuilder
private func sidebarRowHighlight(_ isSelected: Bool) -> some View {
    if isSelected {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(KartaBrand.accent.opacity(0.16))
            .padding(.horizontal, 6)
    } else {
        Color.clear
    }
}

private struct SidebarVibrancy: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

private struct FolderTreeRow: View {
    let node: FolderNode
    @Bindable var store: NotebookStore
    var level: Int = 0
    @State private var showIconPicker = false

    private var hasChildren: Bool { !(node.children ?? []).isEmpty }
    private var isSelected: Bool { store.filter == .folder(node.path) }
    private var iconName: String { store.folderIcons.icon(for: node.path, in: store.notebookDir) }

    private var isExpanded: Bool {
        store.expandedFolders.contains(node.path)
    }

    private var hasSelectedDescendant: Bool {
        guard case .folder(let active) = store.filter else { return false }
        return active.hasPrefix(node.path + "/")
    }

    var body: some View {
        rowLabel
            .id(node.path)
            .listRowBackground(sidebarRowHighlight(isSelected))

        if hasChildren && isExpanded {
            ForEach(node.children ?? []) { child in
                FolderTreeRow(
                    node: child,
                    store: store,
                    level: level + 1
                )
            }
        }
    }

    private var rowLabel: some View {
        HStack(spacing: 6) {
            Image(systemName: iconName)
                .foregroundStyle(isSelected ? KartaBrand.accent : .secondary)
                .frame(width: 16, alignment: .center)

            Text(node.name)
                .fontWeight(isSelected ? .medium : .regular)
                .lineLimit(1)

            Spacer(minLength: 4)

            if hasChildren {
                Button {
                    toggleExpanded()
                } label: {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.leading, CGFloat(level) * 14)
        .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { handleTap() }
            .contextMenu {
                Button(store.t(.newNoteHere)) {
                    store.openNewNoteSheet(inFolder: node.path)
                }
                Button(store.t(.newSubfolder)) {
                    store.openNewFolderSheet(parent: node.path)
                }
                Button(store.t(.changeIcon)) {
                    showIconPicker = true
                }
                Divider()
                Button(store.t(.copyPath)) {
                    store.copyFullPath(relativePath: node.path)
                }
                Button(store.t(.revealInFinder)) {
                    store.revealInFinder(relativePath: node.path)
                }
                Divider()
                Button(store.t(.deleteFolder), role: .destructive) {
                    store.pendingDeleteFolder = node.path
                }
            }
            .popover(isPresented: $showIconPicker, arrowEdge: .trailing) {
                FolderIconPicker(current: iconName, language: store.language) { chosen in
                    store.folderIcons.setIcon(chosen, for: node.path, in: store.notebookDir)
                    showIconPicker = false
                }
            }
            .dropDestination(for: String.self) { paths, _ in
                guard let notePath = paths.first else { return false }
                Task { await store.moveNote(path: notePath, toFolder: node.path) }
                return true
            }
    }

    private func toggleExpanded() {
        if store.expandedFolders.contains(node.path) {
            if !hasSelectedDescendant {
                store.expandedFolders.remove(node.path)
            }
        } else {
            store.expandedFolders.insert(node.path)
        }
    }

    private func handleTap() {
        let wasSelected = store.filter == .folder(node.path)
        store.filter = .folder(node.path)
        let parent = (node.path as NSString).deletingLastPathComponent
        store.expandAncestors(of: parent)
        if hasChildren {
            if !store.expandedFolders.contains(node.path) {
                store.expandedFolders.insert(node.path)
            } else if wasSelected && !hasSelectedDescendant {
                store.expandedFolders.remove(node.path)
            }
        }
    }
}

private struct WikilinkPopup: View {
    let suggestions: [WikilinkSuggestion]
    let highlightedIndex: Int
    let createPrefix: String
    let onSelect: (WikilinkSuggestion) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(suggestions.enumerated()), id: \.element.id) { idx, item in
                let isActive = idx == highlightedIndex
                Button {
                    onSelect(item)
                } label: {
                    HStack(spacing: 8) {
                        switch item {
                        case .existing(let note):
                            Image(systemName: "doc.text")
                                .foregroundStyle(.secondary)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(note.title).font(.subheadline).lineLimit(1)
                                Text(note.path).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            }
                        case .createNew(let title):
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(KartaBrand.accent)
                            Text("\(createPrefix) \"\(title)\"")
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(isActive ? KartaBrand.accent.opacity(0.16) : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .frame(width: 320)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
    }
}

private struct FilterPopover: View {
    let title: String
    let prefix: String
    let filterPrefix: String
    let items: [String]
    let onSelect: (String) -> Void
    @State private var query = ""

    private var filtered: [String] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return items }
        return items.filter { $0.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            TextField("\(filterPrefix) \(title.lowercased())…", text: $query)
                .textFieldStyle(.roundedBorder)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(filtered, id: \.self) { item in
                        Button {
                            onSelect(item)
                        } label: {
                            Text("\(prefix)\(item)")
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 220)
        }
        .padding(12)
        .frame(width: 240)
    }
}
