package notes

import (
	"slices"
	"strings"
	"testing"
)

func TestParse_H1(t *testing.T) {
	t.Run("01_empty_file_uses_origin_for_path_slug_and_title", func(t *testing.T) {
		got, err := Parse("daily/2026-12-13.md", []byte(""))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		if got.Path != "daily/2026-12-13.md" {
			t.Errorf("Path = %q, want %q", got.Path, "daily/2026-12-13.md")
		}
		if got.Slug != "2026-12-13" {
			t.Errorf("Slug = %q, want %q", got.Slug, "2026-12-13")
		}
		if got.Title != "2026-12-13" {
			t.Errorf("Title = %q, want %q", got.Title, "2026-12-13")
		}
		if got.RawFrontmatter != "" {
			t.Errorf("RawFrontmatter = %q, want empty", got.RawFrontmatter)
		}
		if got.Body != "" {
			t.Errorf("Body = %q, want empty", got.Body)
		}
	})

	t.Run("02_plain_note_without_frontmatter_uses_first_h1_as_title", func(t *testing.T) {
		content := "# Mi nota de prueba\n\nTexto libre sin frontmatter.\n# Segundo H1 ignorado\n"

		got, err := Parse("notes/mi-nota.md", []byte(content))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		if got.Title != "Mi nota de prueba" {
			t.Errorf("Title = %q, want %q", got.Title, "Mi nota de prueba")
		}
		if got.RawFrontmatter != "" {
			t.Errorf("RawFrontmatter = %q, want empty", got.RawFrontmatter)
		}
		if strings.TrimSpace(got.Body) != strings.TrimSpace(content) {
			t.Errorf("Body = %q, want %q", got.Body, content)
		}
		if len(got.Tags) != 0 {
			t.Errorf("Tags = %v, want empty", got.Tags)
		}
	})

	t.Run("03_plain_note_without_h1_falls_back_to_slug", func(t *testing.T) {
		content := "Solo un párrafo suelto.\n\n## Esto es un H2, no un H1\n"

		got, err := Parse("notes/apuntes-rapidos.md", []byte(content))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		if got.Title != "apuntes-rapidos" {
			t.Errorf("Title = %q, want %q", got.Title, "apuntes-rapidos")
		}
		if got.Slug != "apuntes-rapidos" {
			t.Errorf("Slug = %q, want %q", got.Slug, "apuntes-rapidos")
		}
	})

	t.Run("04_full_frontmatter_extracts_metadata_and_strips_it_from_body", func(t *testing.T) {
		content := strings.Join([]string{
			"---",
			"title: Arquitectura de Karta",
			"date: 2026-12-13",
			"tags: [go, proyecto, notas]",
			"---",
			"",
			"# Título en el cuerpo",
			"",
			"Contenido principal de la nota.",
		}, "\n")

		got, err := Parse("notes/karta-arch.md", []byte(content))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		if got.Title != "Arquitectura de Karta" {
			t.Errorf("Title = %q, want %q", got.Title, "Arquitectura de Karta")
		}
		if got.Date != "2026-12-13" {
			t.Errorf("Date = %q, want %q", got.Date, "2026-12-13")
		}
		wantTags := []string{"go", "proyecto", "notas"}
		if !slices.Equal(got.Tags, wantTags) {
			t.Errorf("Tags = %v, want %v", got.Tags, wantTags)
		}
		if strings.TrimSpace(got.RawFrontmatter) == "" {
			t.Errorf("RawFrontmatter should not be empty")
		}
		wantBody := "# Título en el cuerpo\n\nContenido principal de la nota."
		if strings.TrimSpace(got.Body) != wantBody {
			t.Errorf("Body = %q, want %q", strings.TrimSpace(got.Body), wantBody)
		}
	})

	t.Run("05_frontmatter_without_title_falls_back_to_h1", func(t *testing.T) {
		content := strings.Join([]string{
			"---",
			"tags:",
			"  - libro",
			"  - arquitectura",
			"---",
			"",
			"# Clean Code",
			"",
			"Notas del capítulo 1.",
		}, "\n")

		got, err := Parse("books/clean-code.md", []byte(content))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		if got.Title != "Clean Code" {
			t.Errorf("Title = %q, want %q", got.Title, "Clean Code")
		}
		wantTags := []string{"libro", "arquitectura"}
		if !slices.Equal(got.Tags, wantTags) {
			t.Errorf("Tags = %v, want %v", got.Tags, wantTags)
		}
	})

	t.Run("06_empty_frontmatter_does_not_fail", func(t *testing.T) {
		content := "---\n---\n\nTexto después de frontmatter vacío.\n"

		got, err := Parse("notes/vacio.md", []byte(content))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		if got.Title != "vacio" {
			t.Errorf("Title = %q, want %q", got.Title, "vacio")
		}
		if strings.TrimSpace(got.RawFrontmatter) != "" {
			t.Errorf("RawFrontmatter = %q, want empty", got.RawFrontmatter)
		}
		wantBody := "Texto después de frontmatter vacío."
		if strings.TrimSpace(got.Body) != wantBody {
			t.Errorf("Body = %q, want %q", strings.TrimSpace(got.Body), wantBody)
		}
	})

	t.Run("07_horizontal_rule_in_body_is_not_treated_as_frontmatter", func(t *testing.T) {
		content := strings.Join([]string{
			"# Nota con separador",
			"",
			"Párrafo 1",
			"",
			"---",
			"",
			"Párrafo 2",
		}, "\n")

		got, err := Parse("notes/separador.md", []byte(content))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		if got.RawFrontmatter != "" {
			t.Errorf("RawFrontmatter = %q, want empty", got.RawFrontmatter)
		}
		if got.Title != "Nota con separador" {
			t.Errorf("Title = %q, want %q", got.Title, "Nota con separador")
		}
		if strings.TrimSpace(got.Body) != strings.TrimSpace(content) {
			t.Errorf("Body = %q, want %q", got.Body, content)
		}
	})

	t.Run("08_invalid_yaml_frontmatter_returns_error", func(t *testing.T) {
		content := "---\ntags: [sin cerrar\n---\n\nContenido.\n"

		_, err := Parse("notes/rota.md", []byte(content))
		if err == nil {
			t.Fatalf("expected error for invalid YAML frontmatter, got nil")
		}
	})
}

func TestParse_H2(t *testing.T) {
	t.Run("01_extracts_entities_and_ignores_emails", func(t *testing.T) {
		content := strings.Join([]string{
			"Hablé con @juan sobre @proyecto-x y @equipo_core.",
			"También avisar a @maria, y luego a @pedro.",
			"Correo de soporte: contacto@empresa.com (no es entidad).",
			"Volver a coordinar con @juan mañana.",
		}, "\n")

		got, err := Parse("notes/reunion.md", []byte(content))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		want := []string{"juan", "proyecto-x", "equipo_core", "maria", "pedro"}
		if !slices.Equal(got.Entities, want) {
			t.Errorf("Entities = %v, want %v", got.Entities, want)
		}
	})

	t.Run("02_extracts_wikilinks_with_aliases_and_punctuation", func(t *testing.T) {
		content := strings.Join([]string{
			"Ver [[arquitectura]] y [[daily/2026-12-13]].",
			"Libro recomendado: [[clean-code|Clean Code]].",
			"Revisar [[reunion-lunes]], y volver a [[arquitectura]].",
		}, "\n")

		got, err := Parse("notes/indice.md", []byte(content))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		want := []string{"arquitectura", "daily/2026-12-13", "clean-code", "reunion-lunes"}
		if !slices.Equal(got.Links, want) {
			t.Errorf("Links = %v, want %v", got.Links, want)
		}
	})

	t.Run("03_extracts_tasks_with_real_line_numbers_including_frontmatter", func(t *testing.T) {
		content := strings.Join([]string{
			"---",                       // línea 1
			"title: Daily",              // línea 2
			"tags: [work]",              // línea 3
			"---",                       // línea 4
			"",                          // línea 5
			"# Daily",                   // línea 6
			"- [ ] Revisar PR",          // línea 7
			"- [x] Deploy a staging",    // línea 8
			"  - [ ] Subtarea indentada", // línea 9
		}, "\n")

		got, err := Parse("daily/2026-12-13.md", []byte(content))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		want := []Task{
			{Text: "Revisar PR", Done: false, Line: 7},
			{Text: "Deploy a staging", Done: true, Line: 8},
			{Text: "Subtarea indentada", Done: false, Line: 9},
		}
		if !slices.Equal(got.Tasks, want) {
			t.Errorf("Tasks = %+v, want %+v", got.Tasks, want)
		}
	})

	t.Run("04_extracts_code_blocks_with_language_and_content", func(t *testing.T) {
		content := strings.Join([]string{
			"# Snippets útiles",
			"",
			"```go",
			`fmt.Println("hola")`,
			"```",
			"",
			"Sin lenguaje:",
			"```",
			"ls -la",
			"```",
		}, "\n")

		got, err := Parse("snippets/comandos.md", []byte(content))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		want := []CodeBlock{
			{Language: "go", Content: `fmt.Println("hola")`},
			{Language: "", Content: "ls -la"},
		}
		if len(got.CodeBlocks) != len(want) {
			t.Fatalf("len(CodeBlocks) = %d, want %d (%+v)", len(got.CodeBlocks), len(want), got.CodeBlocks)
		}
		for i := range want {
			if got.CodeBlocks[i].Language != want[i].Language {
				t.Errorf("CodeBlocks[%d].Language = %q, want %q", i, got.CodeBlocks[i].Language, want[i].Language)
			}
			if strings.TrimSpace(got.CodeBlocks[i].Content) != want[i].Content {
				t.Errorf("CodeBlocks[%d].Content = %q, want %q", i, got.CodeBlocks[i].Content, want[i].Content)
			}
		}
	})

	t.Run("05_ignores_entities_links_and_tasks_inside_fenced_code_blocks", func(t *testing.T) {
		content := strings.Join([]string{
			"Revisar con @ana el doc [[real-link]].",
			"- [ ] Tarea real",
			"",
			"```python",
			`@app.get("/users")`,
			"# [[fake-link]]",
			"- [ ] Tarea falsa dentro de código",
			"```",
		}, "\n")

		got, err := Parse("snippets/fastapi.md", []byte(content))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		if !slices.Equal(got.Entities, []string{"ana"}) {
			t.Errorf("Entities = %v, want [ana]", got.Entities)
		}
		if !slices.Equal(got.Links, []string{"real-link"}) {
			t.Errorf("Links = %v, want [real-link]", got.Links)
		}
		wantTasks := []Task{{Text: "Tarea real", Done: false, Line: 2}}
		if !slices.Equal(got.Tasks, wantTasks) {
			t.Errorf("Tasks = %+v, want %+v", got.Tasks, wantTasks)
		}
		if len(got.CodeBlocks) != 1 || got.CodeBlocks[0].Language != "python" {
			t.Errorf("CodeBlocks = %+v, want 1 python block", got.CodeBlocks)
		}
	})

	t.Run("06_ignores_entities_links_and_tasks_inside_inline_code", func(t *testing.T) {
		content := "Usa `@decorator` y `[[ejemplo]]` en markdown, pero habla con @carlos sobre [[roadmap]]."

		got, err := Parse("notes/inline.md", []byte(content))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		if !slices.Equal(got.Entities, []string{"carlos"}) {
			t.Errorf("Entities = %v, want [carlos]", got.Entities)
		}
		if !slices.Equal(got.Links, []string{"roadmap"}) {
			t.Errorf("Links = %v, want [roadmap]", got.Links)
		}
		if len(got.Tasks) != 0 {
			t.Errorf("Tasks = %+v, want empty", got.Tasks)
		}
	})

	t.Run("07_ignores_frontmatter_content_for_entities_links_and_tasks", func(t *testing.T) {
		content := strings.Join([]string{
			"---",
			`title: "Reunión con @jefe sobre [[plan]]"`,
			"# - [ ] esto es un comentario yaml",
			"---",
			"",
			"Coordinado con @luis.",
		}, "\n")

		got, err := Parse("notes/fm-ignorado.md", []byte(content))
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		if !slices.Equal(got.Entities, []string{"luis"}) {
			t.Errorf("Entities = %v, want [luis]", got.Entities)
		}
		if len(got.Links) != 0 {
			t.Errorf("Links = %v, want empty", got.Links)
		}
		if len(got.Tasks) != 0 {
			t.Errorf("Tasks = %+v, want empty", got.Tasks)
		}
	})

	t.Run("08_extracts_excerpt_skipping_h1_and_code_blocks_with_25_word_limit", func(t *testing.T) {
		empty, _ := Parse("notes/empty.md", []byte(""))
		if empty.Excerpt != "" {
			t.Errorf("empty note Excerpt = %q, want empty", empty.Excerpt)
		}

		words := strings.Repeat("palabra ", 30)
		content := "# Mi Título\n\n```go\ncodigo ignorado\n```\n\n- [ ] " + words
		got, err := Parse("notes/larga.md", []byte(content))
		if err != nil {
			t.Fatalf("Parse: %v", err)
		}
		if strings.Contains(got.Excerpt, "Mi Título") || strings.Contains(got.Excerpt, "codigo") {
			t.Errorf("Excerpt should skip H1 and code blocks, got %q", got.Excerpt)
		}
		if !strings.HasSuffix(got.Excerpt, "…") {
			t.Errorf("Excerpt should end with ellipsis, got %q", got.Excerpt)
		}
		if count := len(strings.Fields(strings.TrimSuffix(got.Excerpt, "…"))); count != 25 {
			t.Errorf("Excerpt word count = %d, want 25 (%q)", count, got.Excerpt)
		}
	})
}
