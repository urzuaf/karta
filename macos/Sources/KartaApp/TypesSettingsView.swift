import SwiftUI

struct SettingsView: View {
    @Bindable var store: NotebookStore

    var body: some View {
        TabView {
            generalTab
                .tabItem { Label(store.t(.generalTab), systemImage: "gearshape") }

            TypesSettingsView(store: store)
                .tabItem { Label(store.t(.typesAndTemplatesTab), systemImage: "doc.badge.gearshape") }
        }
        .frame(width: 640, height: 420)
    }

    private var generalTab: some View {
        Form {
            LabeledContent(store.t(.notesFolder)) {
                HStack {
                    Text(store.notebookDir.isEmpty ? store.t(.notSelected) : store.notebookDir)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Button(store.t(.changeEllipsis)) { store.chooseFolder() }
                }
            }

            Toggle(store.t(.autoSaveOnSwitch), isOn: $store.autoSaveOnSwitch)

            Picker(store.t(.languageLabel), selection: $store.language) {
                ForEach(AppLanguage.allCases) { lang in
                    Text(lang.displayName).tag(lang)
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct TypesSettingsView: View {
    @Bindable var store: NotebookStore
    @State private var selectedName: String?
    @State private var name = ""
    @State private var dir = ""
    @State private var filename = "{{.Date}}-{{.Slug}}.md"
    @State private var tagsText = ""
    @State private var inheritLast = false
    @State private var templateContent = ""
    @State private var savedToast = false

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                List(store.typeDefinitions, selection: $selectedName) { def in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(def.name).font(.headline)
                        Text(def.dir.isEmpty ? store.t(.rootFolderLabel) : def.dir)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .tag(def.name)
                }

                Divider()
                HStack(spacing: 8) {
                    Button { startNewType() } label: { Image(systemName: "plus") }
                        .help(store.t(.newTypeTooltip))
                    Button {
                        guard let selectedName else { return }
                        Task {
                            await store.deleteType(name: selectedName)
                            self.selectedName = store.typeDefinitions.first?.name
                            syncForm()
                        }
                    } label: { Image(systemName: "minus") }
                    .disabled(selectedName == nil)
                    .help(store.t(.deleteTypeTooltip))
                    Spacer()
                }
                .buttonStyle(.borderless)
                .padding(8)
            }
            .frame(width: 170)

            Divider()

            if store.notebookDir.isEmpty {
                ContentUnavailableView(store.t(.openNotebookFirst), systemImage: "folder")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    if store.typeDefinitions.isEmpty && name.isEmpty {
                        Text(store.t(.noTypesHint))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.05))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }

                    Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                        GridRow {
                            Text(store.t(.nameLabel)).foregroundStyle(.secondary)
                            TextField(store.t(.namePlaceholder), text: $name)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(store.t(.folderLabel)).foregroundStyle(.secondary)
                            TextField(store.t(.folderPlaceholder), text: $dir)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(store.t(.fileLabel)).foregroundStyle(.secondary)
                            TextField("{{.Date}}-{{.Slug}}.md", text: $filename)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(store.t(.tags)).foregroundStyle(.secondary)
                            TextField(store.t(.tagsPlaceholder), text: $tagsText)
                                .textFieldStyle(.roundedBorder)
                        }
                    }

                    Toggle(store.t(.inheritLastToggle), isOn: $inheritLast)
                    if inheritLast {
                        Text(store.t(.inheritLastHelp))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Text(store.t(.templateLabel))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    TextEditor(text: $templateContent)
                        .font(.system(size: 12, design: .monospaced))
                        .frame(minHeight: 110)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                        )

                    HStack {
                        if savedToast {
                            Text(store.t(.typeSaved))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(store.t(.saveType)) { saveCurrent() }
                            .buttonStyle(.borderedProminent)
                            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .task {
            await store.loadTypes()
            if selectedName == nil {
                selectedName = store.typeDefinitions.first?.name
            }
            syncForm()
        }
        .onChange(of: selectedName) { _, _ in
            syncForm()
        }
    }

    private func startNewType() {
        selectedName = nil
        name = ""
        dir = ""
        filename = "{{.Date}}-{{.Slug}}.md"
        tagsText = ""
        inheritLast = false
        templateContent = ""
        savedToast = false
    }

    private func syncForm() {
        savedToast = false
        guard let selectedName,
              let def = store.typeDefinitions.first(where: { $0.name == selectedName }) else {
            return
        }
        name = def.name
        dir = def.dir
        filename = def.filename
        tagsText = def.tags.joined(separator: ", ")
        inheritLast = def.inheritLast
        templateContent = def.templateContent ?? ""
    }

    private func saveCurrent() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let tags = tagsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let def = TypeDefinition(
            name: cleanName,
            dir: dir.trimmingCharacters(in: .whitespacesAndNewlines),
            filename: filename.trimmingCharacters(in: .whitespacesAndNewlines),
            template: nil,
            templateContent: templateContent,
            inheritLast: inheritLast,
            tags: tags
        )
        Task {
            await store.saveType(def)
            selectedName = cleanName
            savedToast = true
        }
    }
}
