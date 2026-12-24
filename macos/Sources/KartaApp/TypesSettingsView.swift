import SwiftUI

struct SettingsView: View {
    @Bindable var store: NotebookStore

    var body: some View {
        TabView {
            generalTab
                .tabItem { Label("General", systemImage: "gearshape") }

            TypesSettingsView(store: store)
                .tabItem { Label("Tipos y Plantillas", systemImage: "doc.badge.gearshape") }
        }
        .frame(width: 640, height: 420)
    }

    private var generalTab: some View {
        Form {
            LabeledContent("Carpeta de notas") {
                HStack {
                    Text(store.notebookDir.isEmpty ? "Sin seleccionar" : store.notebookDir)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Button("Cambiar…") { store.chooseFolder() }
                }
            }

            Toggle("Autoguardar al cambiar de nota", isOn: $store.autoSaveOnSwitch)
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
    @State private var statusMessage: String?

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                List(store.typeDefinitions, selection: $selectedName) { def in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(def.name).font(.headline)
                        Text(def.dir.isEmpty ? "raíz" : def.dir)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .tag(def.name)
                }

                Divider()
                HStack(spacing: 8) {
                    Button { startNewType() } label: { Image(systemName: "plus") }
                        .help("Nuevo tipo")
                    Button {
                        guard let selectedName else { return }
                        Task {
                            await store.deleteType(name: selectedName)
                            self.selectedName = store.typeDefinitions.first?.name
                            syncForm()
                        }
                    } label: { Image(systemName: "minus") }
                    .disabled(selectedName == nil)
                    .help("Eliminar tipo")
                    Spacer()
                }
                .buttonStyle(.borderless)
                .padding(8)
            }
            .frame(width: 170)

            Divider()

            if store.notebookDir.isEmpty {
                ContentUnavailableView("Abre un notebook primero", systemImage: "folder")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    if store.typeDefinitions.isEmpty && name.isEmpty {
                        HStack {
                            Text("Sin .karta/config.yaml todavía.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Inicializar base (note + daily)") {
                                Task {
                                    await store.initStarterConfig()
                                    selectedName = store.typeDefinitions.first?.name
                                    syncForm()
                                }
                            }
                            .controlSize(.small)
                        }
                        .padding(8)
                        .background(Color.primary.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }

                    Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                        GridRow {
                            Text("Nombre").foregroundStyle(.secondary)
                            TextField("ej. libro, daily, snippet", text: $name)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("Carpeta").foregroundStyle(.secondary)
                            TextField("ej. books, daily, notes", text: $dir)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("Archivo").foregroundStyle(.secondary)
                            TextField("{{.Date}}-{{.Slug}}.md", text: $filename)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("Tags").foregroundStyle(.secondary)
                            TextField("separados por coma (opcional)", text: $tagsText)
                                .textFieldStyle(.roundedBorder)
                        }
                    }

                    Toggle("Heredar última nota (inherit_last)", isOn: $inheritLast)
                    Text("Si defines plantilla junto a inherit_last, se usa solo cuando la carpeta está vacía.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    Text("Plantilla Markdown (opcional — variables: {{.Title}}, {{.Date}}, {{.Slug}})")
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
                        if let statusMessage {
                            Text(statusMessage)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Guardar tipo") { saveCurrent() }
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
        statusMessage = nil
    }

    private func syncForm() {
        statusMessage = nil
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
            statusMessage = "Guardado en .karta/config.yaml"
        }
    }
}
