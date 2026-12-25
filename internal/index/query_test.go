package index

import (
	"slices"
	"testing"
)

func buildFixtureIndex(t *testing.T) *Index {
	t.Helper()
	root := t.TempDir()

	writeNote(t, root, "daily/2026-12-23.md", `---
title: Daily 23
tags: [work, go]
---

Hablé con @juan y @maria.
- [ ] Revisar PR
- [x] Enviar reporte
`)
	writeNote(t, root, "notes/arch.md", `---
title: Arquitectura
tags: [go, architecture]
---

Diseño revisado con @juan.
- [ ] Documentar ADR

`+"```go\nfmt.Println(\"hi\")\n```"+`
`)
	writeNote(t, root, "snippets/sql.md", `---
title: Queries útiles
tags: [sql, work]
---

`+"```sql\nSELECT 1;\n```"+`
`)

	idx, err := Build(root)
	if err != nil {
		t.Fatalf("Build fixture: %v", err)
	}
	return idx
}

func TestQueries(t *testing.T) {
	idx := buildFixtureIndex(t)

	t.Run("by_tags_all_single_multi_and_case_insensitive", func(t *testing.T) {
		if got := idx.ByTags(); len(got) != 3 {
			t.Errorf("ByTags() = %d notes, want 3", len(got))
		}

		gotGo := idx.ByTags("GO")
		if len(gotGo) != 2 {
			t.Errorf("ByTags(GO) = %d notes, want 2", len(gotGo))
		}

		gotBoth := idx.ByTags("go", "work")
		if len(gotBoth) != 1 || gotBoth[0].Path != "daily/2026-12-23.md" {
			t.Errorf("ByTags(go, work) = %+v, want daily/2026-12-23.md", gotBoth)
		}

		if got := idx.ByTags("inexistente"); len(got) != 0 {
			t.Errorf("ByTags(inexistente) = %d, want 0", len(got))
		}
	})

	t.Run("by_entity_with_or_without_at_prefix", func(t *testing.T) {
		for _, q := range []string{"juan", "@juan", "@JUAN"} {
			got := idx.ByEntity(q)
			if len(got) != 2 {
				t.Errorf("ByEntity(%q) = %d notes, want 2", q, len(got))
			}
		}

		gotMaria := idx.ByEntity("@maria")
		if len(gotMaria) != 1 || gotMaria[0].Path != "daily/2026-12-23.md" {
			t.Errorf("ByEntity(@maria) = %+v, want daily/2026-12-23.md", gotMaria)
		}

		if got := idx.ByEntity("nadie"); len(got) != 0 {
			t.Errorf("ByEntity(nadie) = %d, want 0", len(got))
		}
	})

	t.Run("pending_tasks_excludes_done_and_keeps_line", func(t *testing.T) {
		got := idx.PendingTasks()
		want := []TaskItem{
			{NotePath: "daily/2026-12-23.md", NoteTitle: "Daily 23", Text: "Revisar PR", Done: false, Line: 7},
			{NotePath: "notes/arch.md", NoteTitle: "Arquitectura", Text: "Documentar ADR", Done: false, Line: 7},
		}
		slices.SortFunc(got, func(a, b TaskItem) int {
			if a.NotePath < b.NotePath {
				return -1
			}
			if a.NotePath > b.NotePath {
				return 1
			}
			return 0
		})
		if !slices.Equal(got, want) {
			t.Errorf("PendingTasks() = %+v, want %+v", got, want)
		}
	})

	t.Run("snippets_all_and_filtered_by_language", func(t *testing.T) {
		if got := idx.Snippets(""); len(got) != 2 {
			t.Fatalf("Snippets(\"\") = %d, want 2", len(got))
		}

		gotSQL := idx.Snippets("SQL")
		wantSQL := []SnippetItem{
			{NotePath: "snippets/sql.md", NoteTitle: "Queries útiles", Language: "sql", Content: "SELECT 1;"},
		}
		if !slices.Equal(gotSQL, wantSQL) {
			t.Errorf("Snippets(SQL) = %+v, want %+v", gotSQL, wantSQL)
		}
	})

	t.Run("tags_and_entities_catalogs_are_unique_and_sorted", func(t *testing.T) {
		wantTags := []string{"architecture", "go", "sql", "work"}
		if got := idx.Tags(); !slices.Equal(got, wantTags) {
			t.Errorf("Tags() = %v, want %v", got, wantTags)
		}

		wantEntities := []string{"juan", "maria"}
		if got := idx.Entities(); !slices.Equal(got, wantEntities) {
			t.Errorf("Entities() = %v, want %v", got, wantEntities)
		}
	})

	t.Run("pending_tasks_latest_only_dirs_avoids_duplicates_and_closed_history", func(t *testing.T) {
		root := t.TempDir()
		writeNote(t, root, "daily/2026-12-01.md", "- [ ] Arrastrada\n- [ ] Cerrada despues\n")
		writeNote(t, root, "daily/2026-12-15.md", "- [ ] Arrastrada\n- [x] Cerrada despues\n")
		writeNote(t, root, "notes/proj.md", "- [ ] Tarea en nota\n")

		idx, err := Build(root)
		if err != nil {
			t.Fatalf("Build: %v", err)
		}

		gotLatest := idx.PendingTasks("daily")
		wantLatest := []TaskItem{
			{NotePath: "daily/2026-12-15.md", NoteTitle: "2026-12-15", Text: "Arrastrada", Done: false, Line: 1},
			{NotePath: "notes/proj.md", NoteTitle: "proj", Text: "Tarea en nota", Done: false, Line: 1},
		}
		slices.SortFunc(gotLatest, func(a, b TaskItem) int {
			if a.NotePath < b.NotePath {
				return -1
			}
			if a.NotePath > b.NotePath {
				return 1
			}
			return 0
		})
		if !slices.Equal(gotLatest, wantLatest) {
			t.Errorf("PendingTasks(daily) = %+v, want %+v", gotLatest, wantLatest)
		}

		if gotAll := idx.PendingTasks(); len(gotAll) != 4 {
			t.Errorf("PendingTasks() = %d tasks, want 4", len(gotAll))
		}
	})

	t.Run("search_by_path_title_and_body_with_real_line_numbers", func(t *testing.T) {
		if got := idx.Search("   "); len(got) != 0 {
			t.Errorf("Search(blank) = %+v, want empty", got)
		}

		// Match by title + path (case-insensitive)
		gotArch := idx.Search("arquitectura")
		wantArch := []SearchMatch{
			{NotePath: "notes/arch.md", NoteTitle: "Arquitectura", Line: 0, Text: "Arquitectura"},
		}
		if !slices.Equal(gotArch, wantArch) {
			t.Errorf("Search(arquitectura) = %+v, want %+v", gotArch, wantArch)
		}

		// Match by filename/path only
		gotPath := idx.Search("snippets/sql")
		if len(gotPath) != 1 || gotPath[0].Line != 0 || gotPath[0].NotePath != "snippets/sql.md" {
			t.Errorf("Search(snippets/sql) = %+v", gotPath)
		}

		// Match in body with real 1-based line number (frontmatter is lines 1..4, blank line 5, body starts at 6)
		gotBody := idx.Search("DOCUMENTAR adr")
		wantBody := []SearchMatch{
			{NotePath: "notes/arch.md", NoteTitle: "Arquitectura", Line: 7, Text: "- [ ] Documentar ADR"},
		}
		if !slices.Equal(gotBody, wantBody) {
			t.Errorf("Search(DOCUMENTAR adr) = %+v, want %+v", gotBody, wantBody)
		}
	})
}
